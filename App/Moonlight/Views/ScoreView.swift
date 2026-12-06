import SwiftUI
import WebKit
import MoonlightCore

/// The engraved movement (LilyPond SVG, ADR-006) in a web view.
///  - the practice phrase sits on a soft band, so you see it in context with what comes next
///  - the notes to play now are enlarged and coloured by hand (blue R / orange L), with a playhead bar
///  - notes still missing in 따라치기 pulse
///  - the page follows the playhead: the current system is kept near the top, so the next line is
///    always visible and the music never runs off the bottom of the screen
struct ScoreWebView: UIViewRepresentable {
    let movement: String
    var focus: ClosedRange<Int>? = nil
    /// note IDs to highlight now, with the hand that plays them
    var cursor: [(id: String, hand: Hand?)] = []
    var waiting: [String] = []
    var follow = true

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loaded: String?
        var ready = false
        var idmap: [String: [String]] = [:]       // noteID -> svg element ids
        var lastFocus: String?
        var lastCursor: String?
        var pending: [String] = []
        weak var web: WKWebView?

        func run(_ js: String) {
            if ready { web?.evaluateJavaScript(js, completionHandler: nil) } else { pending.append(js) }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            webView.evaluateJavaScript("init()", completionHandler: nil)
            for js in pending { webView.evaluateJavaScript(js, completionHandler: nil) }
            pending = []
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .nonPersistent()
        let v = WKWebView(frame: .zero, configuration: cfg)
        v.isOpaque = false; v.backgroundColor = .clear; v.scrollView.backgroundColor = .clear
        v.scrollView.isScrollEnabled = true
        v.navigationDelegate = context.coordinator
        v.accessibilityIdentifier = "score"
        context.coordinator.web = v
        return v
    }

    func updateUIView(_ v: WKWebView, context: Context) {
        let c = context.coordinator
        if c.loaded != movement {
            c.loaded = movement; c.ready = false; c.lastFocus = nil; c.lastCursor = nil; c.pending = []; c.idmap = [:]
            guard let dir = Bundle.main.url(forResource: movement, withExtension: nil, subdirectory: "Notation"),
                  let svg = try? String(contentsOf: dir.appendingPathComponent("score.svg")) else {
                v.loadHTMLString("<p style='font:17px -apple-system;padding:16px'>악보 이미지를 찾지 못했습니다.</p>", baseURL: nil); return
            }
            if let d = try? Data(contentsOf: dir.appendingPathComponent("idmap.json")),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               let m = obj["elementToNoteIDs"] as? [String: [String]] {
                for (eid, ids) in m { for id in ids { c.idmap[id, default: []].append(eid) } }
            }
            v.loadHTMLString(Self.html(svg), baseURL: nil)
        }
        let fKey = focus.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "-"
        if fKey != c.lastFocus {
            c.lastFocus = fKey
            if let f = focus { c.run("setFocus(\(f.lowerBound),\(f.upperBound))") }
        }
        var items: [String] = []
        for (id, hand) in cursor {
            let color = hand == .R ? "#1D4ED8" : hand == .L ? "#C2410C" : "#365B55"
            for e in c.idmap[id] ?? [] { items.append("[\"\(e)\",\"\(color)\"]") }
        }
        let wait = waiting.flatMap { c.idmap[$0] ?? [] }.map { "\"\($0)\"" }
        let cKey = items.joined(separator: ",") + "|" + wait.joined(separator: ",") + "|\(follow)"
        if cKey != c.lastCursor {
            c.lastCursor = cKey
            c.run("setCursor([\(items.joined(separator: ","))],[\(wait.joined(separator: ","))],\(follow))")
        }
    }

    static func html(_ svg: String) -> String {
        """
        <html><head><meta name='viewport' content='width=device-width, initial-scale=1, maximum-scale=1'>
        <style>
        html,body{margin:0;background:transparent;color:#172321;-webkit-user-select:none}
        #wrap{position:relative;padding:4px 0 60vh 0}
        svg{width:100%;height:auto;display:block;position:relative;z-index:1}
        .band{position:absolute;z-index:0;border-radius:12px;background:rgba(54,91,85,.07);border:1.5px solid rgba(54,91,85,.22)}
        .ph{position:absolute;z-index:0;border-radius:9px}
        g.nh.cur{color:var(--c);transform-box:fill-box;transform-origin:center;transform:scale(1.5)}
        g.nh.wait{animation:pulse .9s ease-in-out infinite}
        @keyframes pulse{50%{opacity:.35}}
        </style></head>
        <body><div id='wrap'>\(svg)<div id='ph' class='ph' style='display:none'></div></div>
        <script>
        const S={sys:[],bands:[]};
        function abs(e){const r=e.getBoundingClientRect();return {l:r.left+scrollX,t:r.top+scrollY,r:r.right+scrollX,b:r.bottom+scrollY}}
        function measure(){
          const st=[...document.querySelectorAll('g.st')].map(abs).sort((a,b)=>a.t-b.t);
          S.sys=[];for(let i=0;i+1<st.length;i+=2){const a=st[i],b=st[i+1];S.sys.push({t:a.t,b:b.b,l:Math.min(a.l,b.l),r:Math.max(a.r,b.r)})}
        }
        // Keep a whole system (plus ledger-line room) inside the view, so short landscape views
        // shrink the page instead of showing half a system.
        function init(){
          const svg=document.querySelector('svg');svg.style.width='100%';svg.style.margin='0 auto';measure();
          const h=Math.max(1,...S.sys.map(s=>s.b-s.t+90));const room=innerHeight*0.92;
          if(h>room){svg.style.width=Math.max(40,100*room/h)+'%';measure()}
        }
        let rz=null;addEventListener('resize',()=>{clearTimeout(rz);rz=setTimeout(()=>{init();
          if(S.focus)setFocus(...S.focus);if(S.cur)setCursor(...S.cur)},150)});
        function sysOf(y){let best=null,d=1e9;for(const s of S.sys){const dd=y<s.t?s.t-y:(y>s.b?y-s.b:0);if(dd<d){d=dd;best=s}}return best}
        function setFocus(a,b){S.focus=[a,b];
          S.bands.forEach(x=>x.remove());S.bands=[];
          const hs=[...document.querySelectorAll('g.nh')].filter(e=>{const m=+e.dataset.m;return m>=a&&m<=b});
          const per=new Map();
          for(const e of hs){const r=abs(e);const s=sysOf((r.t+r.b)/2);if(!s)continue;
            const o=per.get(s)||{l:1e9,r:-1e9};o.l=Math.min(o.l,r.l);o.r=Math.max(o.r,r.r);per.set(s,o)}
          let first=null;
          for(const [s,o] of per){const d=document.createElement('div');d.className='band';
            const l=Math.max(s.l-6,o.l-16),r=Math.min(s.r+6,o.r+16);
            d.style.left=l+'px';d.style.width=(r-l)+'px';d.style.top=(s.t-26)+'px';d.style.height=(s.b-s.t+52)+'px';
            document.getElementById('wrap').appendChild(d);S.bands.push(d);if(!first||s.t<first.t)first=s}
          if(first)window.scrollTo({top:Math.max(0,first.t-48),behavior:'smooth'});
        }
        function setCursor(items,wait,follow){S.cur=[items,wait,follow];
          document.querySelectorAll('g.nh.cur').forEach(e=>{e.classList.remove('cur');e.style.removeProperty('--c')});
          document.querySelectorAll('g.nh.wait').forEach(e=>e.classList.remove('wait'));
          const ph=document.getElementById('ph');
          if(!items.length){ph.style.display='none';return}
          let l=1e9,r=-1e9,y=0,colors=new Set();
          for(const [id,c] of items){const e=document.getElementById(id);if(!e)continue;
            e.classList.add('cur');e.style.setProperty('--c',c);colors.add(c);
            const b=abs(e);l=Math.min(l,b.l);r=Math.max(r,b.r);y=(b.t+b.b)/2}
          for(const id of wait){const e=document.getElementById(id);if(e)e.classList.add('wait')}
          const s=sysOf(y);if(!s)return;
          const c=colors.size==1?[...colors][0]:'#365B55';
          const x=(l+r)/2;ph.style.display='block';ph.style.left=(x-15)+'px';ph.style.width='30px';
          ph.style.top=(s.t-20)+'px';ph.style.height=(s.b-s.t+40)+'px';
          ph.style.background=c+'26';ph.style.boxShadow='inset 0 0 0 2px '+c+'59';
          if(follow){const vh=innerHeight;const top=s.t-20;
            if(top<scrollY+8||s.b+20>scrollY+vh*0.72){window.scrollTo({top:Math.max(0,top-vh*0.08),behavior:'smooth'})}}
        }
        </script></body></html>
        """
    }
}
