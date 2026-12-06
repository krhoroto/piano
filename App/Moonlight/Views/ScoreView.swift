import SwiftUI
import WebKit
import MoonlightCore

/// The engraved movement (LilyPond SVG, ADR-006) in a web view.
///  - the practice phrase sits on a soft band, so you see it in context with what comes next
///  - the notes to play now are enlarged and coloured by hand (blue R / orange L), with a playhead bar
///  - notes still missing in 따라치기 pulse
///  - the page follows the playhead: the current system is kept near the top, so the next line is
///    always visible and the music never runs off the bottom of the screen
///  - tapping a printed marking (dynamics, tempo words, articulation, pedal, fingering …) reports its
///    key ("kind:value", tools/engrave/hooks.scm) so the app can explain it (MarkingGlossary)
struct ScoreWebView: UIViewRepresentable {
    /// Notation/<id> (Moonlight movements, with idmap.json) or Library/<id> (SVG ids are the note IDs)
    let movement: String
    var focus: ClosedRange<Int>? = nil
    /// note IDs to highlight now, with the hand that plays them
    var cursor: [(id: String, hand: Hand?)] = []
    var waiting: [String] = []
    var follow = true
    var onTapMarking: ((String) -> Void)? = nil
    /// the tapped marking stays outlined until this changes to nil
    var tappedMarking: String? = nil
    /// false when a new score starts loading, true once it is on screen (a long score takes a moment)
    var onLoading: ((Bool) -> Void)? = nil

    /// WKUserContentController retains its handlers: a weak hop avoids a cycle.
    final class WeakHandler: NSObject, WKScriptMessageHandler {
        weak var target: Coordinator?
        init(_ t: Coordinator) { target = t }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { target?.received(m) }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var onTap: ((String) -> Void)?
        var onLoading: ((Bool) -> Void)?
        var lastTapped: String?
        func received(_ m: WKScriptMessage) {
            if let k = m.body as? String { DispatchQueue.main.async { self.onTap?(k) } }
        }
        var loaded: String?
        var ready = false
        var idmap: [String: [String]] = [:]       // noteID -> svg element ids
        var identity = false                      // library scores: the note ID is the element ID
        func elements(_ id: String) -> [String] { identity ? [id] : idmap[id] ?? [] }
        var lastFocus: String?
        var lastCursor: String?
        var pending: [String] = []
        weak var web: WKWebView?

        func run(_ js: String) {
            if ready { web?.evaluateJavaScript(js, completionHandler: nil) } else { pending.append(js) }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            let cb = onLoading
            webView.evaluateJavaScript("init()") { _, _ in DispatchQueue.main.async { cb?(true) } }
            for js in pending { webView.evaluateJavaScript(js, completionHandler: nil) }
            pending = []
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .nonPersistent()
        cfg.userContentController.add(WeakHandler(context.coordinator), name: "mk")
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
        c.onTap = onTapMarking
        c.onLoading = onLoading
        if c.loaded != movement {
            let cb = onLoading
            DispatchQueue.main.async { cb?(false) }
            c.loaded = movement; c.ready = false; c.lastFocus = nil; c.lastCursor = nil; c.pending = []; c.idmap = [:]; c.lastTapped = nil
            let dir = Bundle.main.url(forResource: movement, withExtension: nil, subdirectory: "Notation")
                ?? Bundle.main.url(forResource: movement, withExtension: nil, subdirectory: "Library")
            guard let dir, let svg = try? String(contentsOf: dir.appendingPathComponent("score.svg"), encoding: .utf8) else {
                v.loadHTMLString("<p style='font:17px -apple-system;padding:16px'>악보 이미지를 찾지 못했습니다.</p>", baseURL: nil); return
            }
            c.identity = !FileManager.default.fileExists(atPath: dir.appendingPathComponent("idmap.json").path)
            if let d = try? Data(contentsOf: dir.appendingPathComponent("idmap.json")),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               let m = obj["elementToNoteIDs"] as? [String: [String]] {
                for (eid, ids) in m { for id in ids { c.idmap[id, default: []].append(eid) } }
            }
            v.loadHTMLString(Self.html(svg), baseURL: nil)
        }
        if tappedMarking == nil, c.lastTapped != nil { c.lastTapped = nil; c.run("clearTap()") }
        if let t = tappedMarking { c.lastTapped = t }
        let fKey = focus.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "-"
        if fKey != c.lastFocus {
            c.lastFocus = fKey
            if let f = focus { c.run("setFocus(\(f.lowerBound),\(f.upperBound))") }
        }
        var items: [String] = []
        for (id, hand) in cursor {
            let color = hand == .R ? "#1D4ED8" : hand == .L ? "#C2410C" : "#365B55"
            for e in c.elements(id) { items.append("[\"\(e)\",\"\(color)\"]") }
        }
        let wait = waiting.flatMap { c.elements($0) }.map { "\"\($0)\"" }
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
        g.mk.tapped{color:#B45309}
        #tap{position:absolute;z-index:0;border-radius:8px;background:rgba(180,83,9,.12);box-shadow:inset 0 0 0 2px rgba(180,83,9,.55);display:none;pointer-events:none}
        </style></head>
        <body><div id='wrap'>\(svg)<div id='ph' class='ph' style='display:none'></div><div id='tap'></div></div>
        <script>
        const S={sys:[],bands:[]};
        function abs(e){const r=e.getBoundingClientRect();return {l:r.left+scrollX,t:r.top+scrollY,r:r.right+scrollX,b:r.bottom+scrollY}}
        function measure(){
          // a staff can be drawn in several segments (clef or key change mid-line): merge them per line first
          const seg=[...document.querySelectorAll('g.st')].map(abs).sort((a,b)=>a.t-b.t||a.l-b.l);
          const st=[];for(const s of seg){const p=st[st.length-1];if(p&&Math.abs(p.t-s.t)<3){p.l=Math.min(p.l,s.l);p.r=Math.max(p.r,s.r);p.b=Math.max(p.b,s.b)}else st.push({...s})}
          // systems: the staves under each line-start brace/bracket (a system can have 3–4 staves, e.g.
          // Rachmaninoff's climaxes); older engravings without those tags: staves in pairs
          const sb=[...document.querySelectorAll('g.sb')].map(abs).sort((a,b)=>a.t-b.t);
          const grp=[];for(const x of sb){const p=grp[grp.length-1];if(p&&x.t<p.b-2){p.b=Math.max(p.b,x.b)}else grp.push({t:x.t,b:x.b})}
          S.staffH=st.length?st.reduce((a,s)=>a+(s.b-s.t),0)/st.length:20;
          S.sys=[];
          if(grp.length){for(const g of grp){const in_=st.filter(s=>s.t>=g.t-6&&s.b<=g.b+6);if(!in_.length)continue;
              S.sys.push({t:Math.min(...in_.map(s=>s.t)),b:Math.max(...in_.map(s=>s.b)),l:Math.min(...in_.map(s=>s.l)),r:Math.max(...in_.map(s=>s.r))})}}
          else{for(let i=0;i+1<st.length;i+=2){const a=st[i],b=st[i+1];S.sys.push({t:a.t,b:b.b,l:Math.min(a.l,b.l),r:Math.max(a.r,b.r)})}}
          // which system each score time is printed on, from note heads that sit inside a system's staves
          S.tSys=new Map();
          for(const e of document.querySelectorAll('g.nh')){const r=abs(e);
            if(r.r-r.l<0.5&&r.b-r.t<0.5||e.dataset.t==null)continue;const y=(r.t+r.b)/2;
            const s=S.sys.find(s=>y>=s.t&&y<=s.b);if(!s)continue;
            const set=S.tSys.get(e.dataset.t)||new Set();set.add(s);S.tSys.set(e.dataset.t,set)}
        }
        // a note head outside every system's staves sits in the gap between two systems; far out (many
        // ledger lines) a high note belongs to the system below it and a low note to the one above it
        function sysFor(e,y){const set=e&&e.dataset.t!=null?S.tSys.get(e.dataset.t):null;
          if(set&&set.size==1)return [...set][0];
          const inside=S.sys.find(s=>y>=s.t&&y<=s.b);if(inside)return inside;
          const below=S.sys.find(s=>s.t>y),above=[...S.sys].reverse().find(s=>s.b<y);
          if(!below)return above||null;if(!above)return below;
          const da=y-above.b,db=below.t-y,near=da<db?above:below;
          // within about half a staff of one of them: that one; farther out it is ambiguous, so the pitch decides
          const p=e&&e.dataset.p!=null?+e.dataset.p:NaN,staff=S.staffH||20;
          if(Math.min(da,db)<staff*0.6||isNaN(p))return near;
          return p>=60?below:above}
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
          for(const e of hs){const r=abs(e);if(r.r-r.l<0.5&&r.b-r.t<0.5)continue;const s=sysFor(e,(r.t+r.b)/2);if(!s)continue;
            const o=per.get(s)||{l:1e9,r:-1e9};o.l=Math.min(o.l,r.l);o.r=Math.max(o.r,r.r);per.set(s,o)}
          let first=null;
          for(const [s,o] of per){const d=document.createElement('div');d.className='band';
            const l=Math.max(s.l-6,o.l-16),r=Math.min(s.r+6,o.r+16);
            d.style.left=l+'px';d.style.width=(r-l)+'px';d.style.top=(s.t-26)+'px';d.style.height=(s.b-s.t+52)+'px';
            document.getElementById('wrap').appendChild(d);S.bands.push(d);if(!first||s.t<first.t)first=s}
          if(first)window.scrollTo({top:Math.max(0,first.t-48),behavior:'smooth'});
        }
        // tap a marking: the nearest tagged marking within reach of the finger; small marks win over long slurs
        function clearTap(){document.querySelectorAll('g.mk.tapped').forEach(e=>e.classList.remove('tapped'));document.getElementById('tap').style.display='none'}
        document.addEventListener('click',ev=>{
          const x=ev.pageX,y=ev.pageY;let best=null,bs=1e9;
          for(const e of document.querySelectorAll('g.mk')){const k=e.dataset.k||'';if(!k||k=='text:'||k.startsWith('key:'))continue;
            const b=abs(e);const dx=Math.max(b.l-x,0,x-b.r),dy=Math.max(b.t-y,0,y-b.b);const d=Math.hypot(dx,dy);
            if(d>26)continue;const area=(b.r-b.l)*(b.b-b.t);const s=d+(area>2500?14:0)+(k.startsWith('slur:')?8:0);
            if(s<bs){bs=s;best=e}}
          if(!best){return}
          clearTap();best.classList.add('tapped');const b=abs(best);const t=document.getElementById('tap');
          t.style.display='block';t.style.left=(b.l-6)+'px';t.style.top=(b.t-6)+'px';t.style.width=(b.r-b.l+12)+'px';t.style.height=(b.b-b.t+12)+'px';
          window.webkit.messageHandlers.mk.postMessage(best.dataset.k);
        });
        function setCursor(items,wait,follow){S.cur=[items,wait,follow];
          document.querySelectorAll('g.nh.cur').forEach(e=>{e.classList.remove('cur');e.style.removeProperty('--c')});
          document.querySelectorAll('g.nh.wait').forEach(e=>e.classList.remove('wait'));
          const ph=document.getElementById('ph');
          if(!items.length){ph.style.display='none';return}
          let l=1e9,r=-1e9,y=null,ye=null,colors=new Set();
          for(const [id,c] of items){const e=document.getElementById(id);if(!e)continue;
            e.classList.add('cur');e.style.setProperty('--c',c);colors.add(c);
            // notes LilyPond did not print (a unison merged into another head) have an empty box at
            // the top of the page: they must not pull the marker and the scroll back to the first line
            const b=abs(e);if(b.r-b.l<0.5&&b.b-b.t<0.5)continue;
            l=Math.min(l,b.l);r=Math.max(r,b.r);y=(b.t+b.b)/2;ye=e}
          for(const id of wait){const e=document.getElementById(id);if(e)e.classList.add('wait')}
          if(y===null)return;
          const s=sysFor(ye,y);if(!s)return;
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
