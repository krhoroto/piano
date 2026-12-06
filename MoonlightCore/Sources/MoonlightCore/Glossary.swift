import Foundation

/// What a printed marking means and how to play it — shown when you tap a marking on the score.
/// Keys come from the engraving (SVG data-k = "kind:value", tools/engrave/hooks.scm).
/// Only standard, textbook meanings are given; words we do not know are shown as printed, untranslated.
public struct MarkingExplanation: Hashable {
    public let title: String        // the marking as printed (or its glyph name in Korean)
    public let name: String         // Korean name / reading
    public let meaning: String
    public let howTo: String?
}

public enum MarkingGlossary {
    // MARK: dynamics
    static let dynamics: [String: (String, String, String)] = [
        "ppp": ("피아니시시모", "아주아주 여리게", "건반 바닥까지 천천히, 손가락 끝의 무게만으로 소리가 겨우 나게 쳐요."),
        "pp": ("피아니시모", "매우 여리게", "손목을 낮추고 건반을 천천히 눌러요. 작아도 음이 빠지지 않게 끝까지 눌러 주세요."),
        "p": ("피아노", "여리게", "팔 무게를 덜고 손가락으로 건반을 '쓰다듬듯' 눌러요."),
        "mp": ("메조 피아노", "조금 여리게", "편안한 보통 소리보다 한 단계 작게."),
        "mf": ("메조 포르테", "조금 세게", "편안하게 노래하는 보통 크기의 소리."),
        "f": ("포르테", "세게", "어깨에서 팔 무게를 실어 깊게 눌러요. 때리지 말고 무게로 내려가세요."),
        "ff": ("포르티시모", "매우 세게", "몸 전체의 무게를 실어요. 손목이 굳지 않게 해야 소리가 깨지지 않아요."),
        "fff": ("포르티시시모", "아주아주 세게", "가장 큰 소리. 무게를 싣되 건반을 내리치지 않아요."),
        "sf": ("스포르찬도", "그 음(화음)만 갑자기 세게", "그 음에만 순간적으로 무게를 싣고, 바로 원래 셈여림으로 돌아와요."),
        "sfz": ("스포르찬도", "그 음(화음)만 갑자기 세게", "그 음에만 순간적으로 무게를 싣고, 바로 원래 셈여림으로 돌아와요."),
        "fz": ("포르찬도", "그 음만 강하게", "스포르찬도와 같아요. 앞뒤 음보다 확실히 튀어나오게."),
        "sffz": ("스포르찬디시모", "그 음만 아주 강하게", "가장 강한 악센트. 무게를 실어 한 번에."),
        "ffz": ("포르찬도", "그 음만 매우 강하게", "그 음에 몸무게를 싣고 바로 힘을 빼요."),
        "fp": ("포르테피아노", "세게 친 뒤 곧바로 여리게", "첫 음만 세게, 다음 음부터 갑자기 여리게. 대비가 핵심이에요."),
        "sfp": ("스포르찬도 피아노", "갑자기 세게 친 뒤 곧바로 여리게", "악센트 다음 바로 여리게 떨어뜨려요."),
        "rf": ("린포르찬도", "갑자기 힘을 더해", "그 음(구간)을 강조해요. sf보다 조금 더 길게 이어지는 강조."),
        "rfz": ("린포르찬도", "갑자기 힘을 더해", "그 음(구간)을 강조해요."),
    ]

    // MARK: articulations and ornaments
    static let articulations: [String: (String, String, String?)] = [
        "staccato": ("스타카토 (점)", "음을 짧게 끊어서", "건반에서 손가락을 가볍게 튕기듯 떼요. 음 길이의 절반쯤만 소리 나게."),
        "staccatissimo": ("스타카티시모 (쐐기)", "아주 짧고 날카롭게", "스타카토보다 더 짧게, 또렷하게 끊어요."),
        "accent": ("악센트 (>)", "그 음을 강하게", "그 음에 무게를 더 실어 앞뒤보다 도드라지게."),
        "marcato": ("마르카토 (^)", "매우 강하게, 힘주어", "악센트보다 더 강하고 단호하게."),
        "tenuto": ("테누토 (–)", "음 길이를 충분히 지켜서", "음을 끝까지 눌러 길이를 다 채우고, 살짝 무게를 실어요."),
        "portato": ("포르타토 (점 + 줄)", "살짝 떨어지게, 무게 있게", "레가토와 스타카토의 중간. 음마다 살짝 숨을 쉬듯."),
        "fermata": ("페르마타 (늘임표)", "음(쉼표)을 충분히 늘여서", "박을 잠시 멈추고 소리가 퍼지는 것을 들은 뒤 다음으로 가요. 보통 2배 정도."),
        "trill": ("트릴 (tr)", "위의 음과 빠르게 번갈아", "적힌 음과 바로 위 음(조표를 따름)을 고르게 빠르게 번갈아 쳐요. 손목은 편하게."),
        "prall": ("프랄트릴러", "위의 음을 짧게 한 번 다녀오기", "적힌 음 → 위 음 → 적힌 음을 재빨리. 짧은 트릴이에요."),
        "upprall": ("프랄트릴러 (아래에서)", "아래에서 올라와 짧게 트릴", "꾸밈음 모양대로 재빨리 치고 원래 음에 머물러요."),
        "downprall": ("프랄트릴러 (위에서)", "위에서 내려와 짧게 트릴", "꾸밈음 모양대로 재빨리 치고 원래 음에 머물러요."),
        "prallup": ("프랄트릴러 (끝을 올림)", "짧은 트릴 뒤 위로 올라가며 마무리", "트릴 끝에 다음 음으로 이어지게 올려요."),
        "mordent": ("모르덴트", "아래 음을 짧게 한 번 다녀오기", "적힌 음 → 아래 음 → 적힌 음을 재빨리."),
        "turn": ("턴 (돈꾸밈음)", "위-제자리-아래-제자리로 감싸기", "위 음, 적힌 음, 아래 음, 적힌 음 순서로 매끄럽게 돌아요."),
        "arpeggio": ("아르페지오 (물결선)", "화음을 아래에서 위로 펼쳐서", "화음을 한꺼번에 누르지 않고 아래 음부터 빠르게 차례로, 하프처럼."),
        "upbow": ("업 보우", "현악기 활 방향 표시", nil),
        "downbow": ("다운 보우", "현악기 활 방향 표시", nil),
        "segno": ("세뇨", "돌아갈 위치 표시", "D.S.가 나오면 이 표시로 돌아와요."),
        "coda": ("코다", "끝맺음 부분 표시", "To Coda에서 이 표시로 건너뛰어요."),
        "espressivo": ("에스프레시보", "표정을 담아", "그 음을 노래하듯 살짝 부풀렸다 가라앉혀요."),
    ]

    // MARK: Italian words (longest phrases first)
    static let phrases: [(String, String)] = [
        ("si deve suonare tutto questo pezzo delicatissimamente e senza sordini", "이 곡 전체를 아주 섬세하게, 약음기(댐퍼)를 들어 올린 채(페달을 밟고) 연주해야 한다 — 베토벤 자필 지시"),
        ("appassionato il più forte possibile", "열정적으로, 낼 수 있는 가장 큰 소리로"),
        ("senza tempo e legatissimo", "박에 얽매이지 말고, 아주 매끄럽게"),
        ("poco a poco accelerando e cresc. al tempo i", "조금씩 빨라지고 커지면서 처음 빠르기로"),
        ("ben marcato il tema", "주제를 또렷하게 강조해서"),
        ("sempre pianissimo e senza sordini", "계속 매우 여리게, 그리고 페달을 밟은 채로"),
        ("senza sordini", "약음기 없이 = 댐퍼 페달을 밟은 채로"),
        ("con sordino", "약음기를 쓰고 (소프트 페달)"),
        ("poco a poco", "조금씩"), ("a tempo", "원래 빠르기로"), ("tempo i", "처음 빠르기로"), ("tempo primo", "처음 빠르기로"),
        ("mezza voce", "절반의 목소리로, 부드럽게 반쯤 줄인 소리로"), ("sotto voce", "목소리를 낮추어, 아주 조용히"),
        ("con forza", "힘차게"), ("con moto", "움직임을 가지고, 조금 앞으로 나아가듯"), ("con fuoco", "불같이, 격렬하게"),
        ("più mosso", "더 빠르게"), ("meno mosso", "덜 빠르게, 조금 느리게"), ("un poco", "조금"), ("alla marcia", "행진곡풍으로"),
        ("ma non troppo", "하지만 지나치지 않게"), ("con anima", "생기와 혼을 담아"), ("m.d.", "오른손으로 (mano destra)"), ("m.s.", "왼손으로 (mano sinistra)"),
        ("d. c.", "처음으로 돌아가 (Da Capo)"), ("d.c.", "처음으로 돌아가 (Da Capo)"), ("una corda", "소프트 페달을 밟고"), ("tre corde", "소프트 페달을 떼고"),
        ("il seguente", "다음 곡(악장)을"), ("attacca subito", "쉬지 말고 바로 이어서"),
    ]
    static let words: [String: String] = [
        "largo": "아주 느리고 폭넓게", "lento": "느리게", "adagio": "느리게, 편안하게", "larghetto": "조금 느리게",
        "andante": "걷는 빠르기로", "andantino": "조금 걷는 빠르기로", "moderato": "보통 빠르기로", "allegretto": "조금 빠르게",
        "allegro": "빠르게", "vivace": "생기 있게 빠르게", "presto": "매우 빠르게", "prestissimo": "가장 빠르게", "grave": "무겁고 느리게",
        "sostenuto": "음을 충분히 끌며, 무게 있게", "agitato": "격하게, 불안하게", "animato": "생기 있게, 활기를 띠고",
        "cresc": "점점 세게", "crescendo": "점점 세게", "dim": "점점 여리게", "dimin": "점점 여리게", "diminuendo": "점점 여리게",
        "decresc": "점점 여리게", "descresc": "점점 여리게", "decrescendo": "점점 여리게",
        "smorz": "사라지듯 점점 여리고 느리게", "smorzando": "사라지듯 점점 여리고 느리게", "calando": "점점 여리고 느리게",
        "morendo": "꺼져 가듯이", "perdendosi": "사라지듯이",
        "rit": "점점 느리게", "ritard": "점점 느리게", "ritardando": "점점 느리게", "riten": "곧바로 느리게",
        "ritenuto": "곧바로 느리게", "rall": "점점 느리게", "rallent": "점점 느리게", "rallentando": "점점 느리게",
        "accel": "점점 빠르게", "accelerando": "점점 빠르게", "stretto": "몰아가듯 빠르게", "stringendo": "점점 죄어 빠르게",
        "dolce": "부드럽고 달콤하게", "dolciss": "아주 부드럽게", "dolcissimo": "아주 부드럽게",
        "espress": "표정을 담아", "espressivo": "표정을 담아", "expressivo": "표정을 담아", "cantabile": "노래하듯이",
        "legato": "음과 음을 끊김 없이 이어서", "legatissimo": "아주 매끄럽게 이어서", "leggiero": "가볍게", "leggiermente": "가볍게",
        "leggierissimo": "아주 가볍게", "staccato": "짧게 끊어서", "marcato": "또렷하게 강조해서", "tenuto": "음 길이를 충분히",
        "ten": "음 길이를 충분히 (tenuto)", "pesante": "무겁게", "risoluto": "단호하게", "scherzando": "장난스럽게", "scherz": "장난스럽게",
        "rinforzando": "갑자기 힘을 더해", "aspiratamente": "숨을 쉬듯이", "rubato": "박을 자유롭게 밀고 당기며",
        "appassionato": "열정적으로", "tranquillo": "고요하게", "semplice": "단순하게", "delicato": "섬세하게",
        "sempre": "계속", "poco": "조금", "molto": "매우", "più": "더", "piu": "더", "meno": "덜", "ma": "", "e": "", "ed": "",
        "il": "", "al": "", "simile": "앞과 같이", "subito": "갑자기", "forte": "세게", "piano": "여리게",
        "coda": "코다: 곡을 끝맺는 부분", "a": "", "trio": "트리오: 미뉴에트(스케르초)의 가운데 부분", "possibile": "가능한 한", "forza": "힘",
    ]

    // MARK: lookup
    public static func explain(_ key: String) -> MarkingExplanation? {
        let parts = key.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        let kind = String(parts.first ?? "")
        let val = parts.count > 1 ? String(parts[1]).trimmingCharacters(in: .whitespaces) : ""
        switch kind {
        case "dyn":
            return dynamic(val)
        case "hairpin":
            let c = val.hasPrefix("cresc")
            return MarkingExplanation(title: c ? "<" : ">", name: c ? "크레셴도 (헤어핀)" : "디미누엔도 (헤어핀)",
                                      meaning: c ? "점점 세게" : "점점 여리게",
                                      howTo: c ? "열린 쪽으로 갈수록 소리를 조금씩 키워요. 처음부터 크게 시작하지 않는 것이 요령이에요."
                                               : "닫히는 쪽으로 갈수록 조금씩 줄여요. 마지막 음까지 소리가 빠지지 않게.")
        case "art":
            if let a = articulations[val] { return MarkingExplanation(title: val, name: a.0, meaning: a.1, howTo: a.2) }
            return MarkingExplanation(title: val, name: "아티큘레이션 기호", meaning: "음을 치는 방법을 나타내는 기호예요.", howTo: nil)
        case "pedal":
            return val == "release"
                ? MarkingExplanation(title: "*", name: "페달 떼기", meaning: "댐퍼 페달에서 발을 떼요.", howTo: "표시된 곳에서 발을 들어 소리를 정리해요. 다음 'Ped.'에서 다시 밟아요.")
                : MarkingExplanation(title: "Ped.", name: "댐퍼 페달 밟기", meaning: "오른쪽 페달을 밟아 소리를 이어 울려요.",
                                     howTo: "건반을 누른 직후에 밟는 '후 페달'이 기본이에요. 화음이 바뀌면 떼었다가 다시 밟아 소리가 섞이지 않게 해요.")
        case "slur":
            return val == "phrasing"
                ? MarkingExplanation(title: "⌒", name: "프레이즈 슬러", meaning: "하나의 악구(문장)로 묶어서", howTo: "한 숨에 부르는 노래처럼, 끝에서 살짝 힘을 빼며 마무리해요.")
                : MarkingExplanation(title: "⌒", name: "슬러", meaning: "음들을 끊지 말고 이어서 (레가토)",
                                     howTo: "다음 음을 누른 뒤에 앞 음을 떼요. 슬러의 마지막 음은 살짝 가볍게 떼어 숨을 쉬어요.")
        case "finger":
            return finger(val)
        case "time":
            return time(val)
        case "key":
            return MarkingExplanation(title: "♯ ♭", name: "조표", meaning: "곡 전체에서 계속 올리거나(♯) 내리는(♭) 음들이에요.", howTo: "이 줄의 모든 같은 이름의 음에 적용돼요. 임시표가 나오면 그 마디 안에서만 바뀌어요.")
        case "ottava":
            let down = val.hasPrefix("-")
            return MarkingExplanation(title: down ? "8vb" : "8va", name: down ? "옥타브 아래로" : "옥타브 위로",
                                      meaning: down ? "적힌 음보다 한 옥타브 낮게" : "적힌 음보다 한 옥타브 높게",
                                      howTo: "점선이 끝날 때까지 적용돼요.")
        case "repeat":
            return MarkingExplanation(title: val.isEmpty ? "𝄇" : val, name: "도돌이표", meaning: "이 구간을 한 번 더 반복해요.", howTo: "여는 도돌이표(|:)가 없으면 처음으로 돌아가요.")
        case "volta":
            return MarkingExplanation(title: "1. 2.", name: "반복 괄호 (볼타)", meaning: "처음엔 1번 괄호, 반복할 때는 1번을 건너뛰고 2번 괄호를 연주해요.", howTo: nil)
        case "tempo":
            return val.isEmpty
                ? MarkingExplanation(title: "♩ =", name: "빠르기 표시", meaning: "이 부분의 빠르기예요.", howTo: nil)
                : words(val, kindName: "빠르기말")
        case "text":
            if val.isEmpty { return nil }
            if val.allSatisfy({ $0.isNumber || " ~-–".contains($0) }) { return finger(val) }
            return words(val, kindName: "나타냄말")
        default:
            return nil
        }
    }

    static func dynamic(_ v: String) -> MarkingExplanation {
        if let d = dynamics[v] { return MarkingExplanation(title: v, name: d.0, meaning: d.1, howTo: d.2) }
        return MarkingExplanation(title: v, name: "셈여림표", meaning: "소리의 크기를 나타내요.", howTo: nil)
    }

    static func finger(_ v: String) -> MarkingExplanation {
        let names = ["1": "엄지", "2": "검지", "3": "중지", "4": "약지", "5": "새끼손가락"]
        let digits = v.filter { $0.isNumber }.map(String.init)
        let list = digits.compactMap { d in names[d].map { "\(d) \($0)" } }.joined(separator: " → ")
        let change = v.contains("-") || v.contains("~")
        return MarkingExplanation(title: v, name: "손가락 번호", meaning: list.isEmpty ? "판본이 권하는 손가락이에요." : list,
                                  howTo: change ? "같은 건반을 누른 채 손가락을 바꿔요 (소리를 다시 내지 않고)."
                                       : digits.count > 1 ? "화음이나 이어지는 음에 위에서부터/차례로 쓰는 손가락이에요." : "판본(편집자)이 권하는 손가락이에요. 손에 맞지 않으면 바꿔도 돼요.")
    }

    static func time(_ v: String) -> MarkingExplanation {
        let p = v.split(separator: "/").compactMap { Int($0) }
        guard p.count == 2 else { return MarkingExplanation(title: v, name: "박자표", meaning: "한 마디의 박 수예요.", howTo: nil) }
        let unit = [1: "온음표", 2: "2분음표", 4: "4분음표", 8: "8분음표", 16: "16분음표"][p[1]] ?? "\(p[1])분음표"
        var how = "한 마디에 \(unit)가 \(p[0])개 들어가요."
        if p[1] == 8 && p[0] % 3 == 0 && p[0] > 3 { how += " 점4분음표 하나를 한 박으로, \(p[0] / 3)박으로 세요." }
        if v == "2/2" { how += " 2분음표를 한 박으로 두 박에 세요 (알라 브레베)." }
        return MarkingExplanation(title: v, name: "\(p[0])/\(p[1]) 박자", meaning: "한 마디에 \(unit) \(p[0])개", howTo: how)
    }

    /// Italian performance words: whole phrases first, then word by word. Glyph names from the
    /// engraving (scripts.*, accidentals.*) are translated too.
    static func words(_ raw: String, kindName: String) -> MarkingExplanation {
        if raw.contains("clefs.") {
            return MarkingExplanation(title: raw.contains("F") ? "𝄢" : "𝄞", name: "음자리표 바뀜", meaning: raw.contains("F") ? "여기부터 낮은음자리표로 읽어요." : "여기부터 높은음자리표로 읽어요.", howTo: nil)
        }
        var text = raw.replacingOccurrences(of: "scripts.sforzato", with: "")
            .replacingOccurrences(of: "scripts.ufermata", with: "").replacingOccurrences(of: "scripts.dfermata", with: "")
        var extra: [String] = []
        if raw.contains("fermata") { extra.append("페르마타: 음을 충분히 늘여서") }
        if raw.contains("scripts.trill") { extra.append("트릴: 위 음과 빠르게 번갈아"); text = text.replacingOccurrences(of: "scripts.trill", with: "") }
        if raw.contains("scripts.turn") { extra.append("턴: 위-제자리-아래-제자리로 감싸는 꾸밈음"); text = text.replacingOccurrences(of: "scripts.turn", with: "") }
        if raw.contains("scripts.prall") { extra.append("프랄트릴러: 위 음을 짧게 한 번 다녀오기"); text = text.replacingOccurrences(of: "scripts.prall", with: "") }
        if raw.contains("accidentals.sharp") { extra.append("♯: 꾸밈음을 반음 올려서"); text = text.replacingOccurrences(of: "accidentals.sharp", with: "") }
        if raw.contains("accidentals.flat") { extra.append("♭: 꾸밈음을 반음 내려서"); text = text.replacingOccurrences(of: "accidentals.flat", with: "") }
        if raw.contains("accidentals.natural") { extra.append("♮: 꾸밈음에 붙은 제자리표"); text = text.replacingOccurrences(of: "accidentals.natural", with: "") }
        var s = " " + text.lowercased().replacingOccurrences(of: "(", with: " ").replacingOccurrences(of: ")", with: " ")
            .replacingOccurrences(of: "*", with: " ").replacingOccurrences(of: "=", with: " ") + " "
        var parts: [String] = []
        for (p, ko) in phrases where s.contains(" " + p + " ") || s.contains(" " + p + ".") || s.contains(" " + p + ",") {
            parts.append("\(p) — \(ko)")
            s = s.replacingOccurrences(of: p, with: " ")
        }
        var unknown: [String] = []
        for w in s.split(whereSeparator: { " ,-–~".contains($0) }) {
            let t = w.trimmingCharacters(in: CharacterSet(charactersIn: ".:;!")).lowercased()
            if t.isEmpty || t.allSatisfy({ $0.isNumber }) { continue }
            if let d = dynamics[t] { parts.append("\(t) — \(d.1)"); continue }
            if let ko = words[t] { if !ko.isEmpty { parts.append("\(t) — \(ko)") }; continue }
            unknown.append(t)
        }
        parts += extra
        let title = raw.replacingOccurrences(of: "scripts.", with: "").replacingOccurrences(of: "accidentals.", with: "").trimmingCharacters(in: .whitespaces)
        var meaning = parts.joined(separator: "\n")
        if meaning.isEmpty { meaning = "악보에 적힌 지시어예요." }
        if !unknown.isEmpty && parts.isEmpty { meaning += " (사전에 없는 말이라 번역하지 않았어요)" }
        return MarkingExplanation(title: title.isEmpty ? raw : title, name: kindName, meaning: meaning, howTo: howTo(for: s + " " + raw.lowercased()))
    }

    static func howTo(for s: String) -> String? {
        if s.contains("cresc") { return "한 번에 키우지 말고 끝까지 조금씩. 시작은 오히려 작게 잡아요." }
        if s.contains("dim") || s.contains("decresc") { return "소리가 빠지지 않게 끝까지 음을 누르며 조금씩 줄여요." }
        if s.contains("smorz") || s.contains("calando") || s.contains("morendo") { return "작아지면서 조금씩 느려져요. 촛불이 꺼지듯이." }
        if s.contains("rit") || s.contains("rall") { return "갑자기 멈추지 말고, 박을 조금씩 넓혀 가요." }
        if s.contains("a tempo") || s.contains("tempo i") { return "늦춰졌던 빠르기를 원래대로 되돌려요." }
        if s.contains("accel") || s.contains("stretto") { return "조금씩 앞으로 몰아가요. 처음부터 빨라지지 않게." }
        if s.contains("dolc") { return "건반을 '쓰다듬듯' 눌러 둥근 소리를 내요." }
        if s.contains("legat") { return "다음 음을 누른 뒤 앞 음을 떼어, 소리를 끊김 없이 이어요." }
        if s.contains("sotto voce") || s.contains("mezza voce") { return "속삭이듯 작게, 그래도 노래는 이어지게." }
        if s.contains("senza sordini") { return "댐퍼 페달을 써요. 화음이 바뀔 때마다 갈아 밟아 소리가 탁해지지 않게 해요." }
        if s.contains("con forza") || s.contains("risoluto") || s.contains("marcato") { return "팔 무게를 실어 단호하게." }
        return nil
    }
}
