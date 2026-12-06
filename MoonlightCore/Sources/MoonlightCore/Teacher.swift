import Foundation

/// A teacher's notes for one passage: how it should feel, technical tips, what to focus on,
/// and what the printed markings ask for.
public struct TeacherTip: Hashable {
    public let section: String          // e.g. "도입부 (1–4마디)"
    public let feel: String
    public let technique: [String]
    public let focus: [String]
    public let markings: [String]       // "pp — 매우 여리게" …
}

/// What a teacher would say after one play-through, from the measured performance.
public struct TeacherFeedback: Hashable {
    public let praise: String
    public let improve: [String]        // what to fix and how
    public let practiceNext: [String]   // concrete practice for the next minutes
    public let direction: String        // where the practice goes from here
}

public extension Phrase {
    /// "1–4마디" — friendlier than the edition-style "m.1–4".
    var barsKo: String {
        let a = measures[0], b = measures.count > 1 ? measures[1] : measures[0]
        let start = a == 0 ? "처음" : "\(a)"
        return a == b ? "\(start)마디" : "\(start)–\(b)마디"
    }
}

public enum TeacherCoach {
    struct Section { let movement: String; let bars: ClosedRange<Int>; let name: String; let feel: String; let technique: [String]; let focus: [String] }

    // Moonlight Sonata, standard formal outline (sections by bar). Texts are general teaching advice.
    static let sections: [Section] = [
        Section(movement: "I", bars: 1...4, name: "도입부", feel: "고요한 밤의 첫 숨이에요. 셋잇단은 잔잔한 물결 같은 배경이고, 아직 노래는 시작되지 않았어요.",
                technique: ["셋잇단 세 음을 한 덩어리로 느끼고, 손목을 작은 원을 그리듯 부드럽게 움직여요.", "왼손 옥타브는 팔 무게로 건반 바닥까지 천천히 눌러요.", "베이스가 바뀔 때마다 페달을 갈아요 (건반 누른 직후에 밟기)."],
                focus: ["셋잇단이 시계처럼 고르게", "처음부터 끝까지 pp"]),
        Section(movement: "I", bars: 5...9, name: "선율의 시작", feel: "멀리서 부르는 노래가 들려와요. 오른손 맨 위 음(새끼손가락)이 셋잇단 위로 떠올라야 해요.",
                technique: ["선율 음은 5번 손가락에 무게를 싣고, 셋잇단은 1·2·3번으로 가볍게.", "부점 리듬의 16분음표는 셋잇단의 셋째 음 뒤에 와요. 같이 치지 않도록 천천히 맞춰 보세요."],
                focus: ["선율과 반주의 음량 차이", "부점 리듬의 위치"]),
        Section(movement: "I", bars: 10...22, name: "조성의 여행", feel: "빛이 바뀌듯 화성이 계속 움직여요. 새 화음이 올 때마다 색깔이 바뀌는 것을 느껴 보세요.",
                technique: ["새 화음의 첫 음 앞에서 아주 조금 여유를 줘요 (티 나지 않게).", "임시표가 많아요. 손 모양을 화음별로 먼저 잡아 보고 치면 쉬워요."],
                focus: ["임시표 정확히", "화음마다 페달 갈기"]),
        Section(movement: "I", bars: 23...27, name: "어둠 속의 대화", feel: "선율이 낮은 곳과 높은 곳에서 대답하듯 이어져요. 조용하지만 간절하게.",
                technique: ["선율 음 사이를 셋잇단이 끊지 않게, 손가락을 건반에 붙여 레가토로."], focus: ["선율의 흐름", "pp 유지"]),
        Section(movement: "I", bars: 28...41, name: "긴장이 쌓이는 중간부", feel: "왼손의 G♯가 계속 울리며 무언가를 기다려요. 셋잇단이 넓게 오르내리며 긴장이 커져요.",
                technique: ["넓은 아르페지오는 엄지를 무리하게 넣지 말고 팔을 옆으로 옮기며 이어요.", "cresc.는 한 번에 키우지 말고 끝까지 조금씩."], focus: ["서두르지 않기", "오르내림이 고르게"]),
        Section(movement: "I", bars: 42...59, name: "처음 노래의 귀환", feel: "처음 선율이 돌아와요. 같은 노래지만 이야기를 다 들은 뒤라 더 깊고 무겁게.",
                technique: ["처음과 같은 손 모양이지만 선율을 조금 더 노래하듯 길게."], focus: ["선율과 반주의 균형", "pp 유지"]),
        Section(movement: "I", bars: 60...69, name: "코다", feel: "선율이 왼손 낮은 곳으로 내려가 어둠 속으로 가라앉아요.",
                technique: ["왼손 선율을 노래하듯 또렷하게, 오른손 셋잇단은 더 작게.", "마지막 화음은 pp로 충분히 길게, 페달과 함께 사라지게."], focus: ["끝까지 서두르지 않기", "마지막 화음의 길이"]),
        Section(movement: "II", bars: 1...36, name: "미뉴에트(알레그레토)", feel: "두 심연 사이에 핀 꽃(리스트의 비유로 알려져 있어요). 가볍고 우아한 3박자 춤이에요.",
                technique: ["두 음 슬러는 첫 음에 무게, 둘째 음은 가볍게 떼요.", "스타카토 화음은 손가락이 아니라 손목으로 가볍게 튕겨요.", "sf는 그 화음만 강하게, 다음 음은 바로 원래 크기로."],
                focus: ["슬러와 스타카토의 대비", "1박의 가벼운 무게"]),
        Section(movement: "II", bars: 37...60, name: "트리오", feel: "조금 더 고집스럽고 묵직한 부분. 당김음에 붙은 sf가 춤을 비틀어요.",
                technique: ["sf/fp가 약박에 와요. 왼손 1박을 마음속으로 세면서 오른손 강세를 정확히.", "fp는 세게 친 뒤 곧바로 여리게 떨어뜨려요."], focus: ["sf 위치", "박이 흔들리지 않게"]),
        Section(movement: "III", bars: 1...14, name: "폭풍의 첫 주제", feel: "아래에서 솟구치는 아르페지오, 끝의 sf 두 화음이 문을 쾅 닫아요.",
                technique: ["손목을 살짝 돌리며(로테이션) 아르페지오를 올려요. 엄지는 가볍게.", "느린 빠르기에서 리듬 변형(긴-짧, 짧-긴)으로 연습하면 고르게 돼요.", "sf 화음 전에 손을 미리 펴서 준비해요."],
                focus: ["16분음표가 고르게", "sf 화음은 짧고 강하게", "페달은 표시된 곳에만"]),
        Section(movement: "III", bars: 15...20, name: "다리 부분", feel: "숨 가쁘게 다음 주제로 넘어가요.", technique: ["왼손이 박을 이끌어요. 왼손만 따로 정확히 연습하세요."], focus: ["템포 유지"]),
        Section(movement: "III", bars: 21...42, name: "불안 속의 노래 (제2주제)", feel: "격동 속에서도 노래하는 선율이에요. 반주는 낮게 깔리고 선율이 떠올라요.",
                technique: ["오른손 선율은 레가토로 노래하듯, 왼손 반주는 작고 고르게.", "꾸밈음과 트릴은 박 안에서 가볍게."], focus: ["선율과 반주의 균형"]),
        Section(movement: "III", bars: 43...65, name: "몰아치는 마무리 주제", feel: "확신에 찬 행진처럼 같은 음이 반복되며 몰아쳐요.",
                technique: ["반복 음은 손가락을 바꾸거나(3·2·1) 손목으로 가볍게 튕겨요.", "sf는 팔 무게로, 사이 음들은 가볍게."], focus: ["sf 위치 정확히", "끝까지 템포 유지"]),
        Section(movement: "III", bars: 66...101, name: "발전부", feel: "주제들이 여러 조로 쫓기듯 바뀌어요. 긴장을 늦추지 않아요.",
                technique: ["왼손 선율이 나오는 곳은 왼손을 노래하게, 오른손은 작게."], focus: ["양손 역할 바꾸기"]),
        Section(movement: "III", bars: 102...157, name: "재현부", feel: "처음의 폭풍이 다시 몰아쳐요. 이제 끝을 향해 달려가요.",
                technique: ["제시부와 같은 연습법이 그대로 통해요. 어려운 곳만 골라 덩어리로."], focus: ["고르게, 정확하게"]),
        Section(movement: "III", bars: 158...201, name: "코다", feel: "마지막 폭풍. 짧은 Adagio 숨 고르기 뒤 세찬 아르페지오로 끝맺어요.",
                technique: ["Adagio는 확실히 느리게, 다시 Tempo I은 곧바로 빠르게.", "마지막 화음들은 몸 전체 무게로."], focus: ["빠르기 대비", "마지막까지 힘 빼기"]),
    ]

    static let skillTips: [String: String] = [
        "voicing": "멜로디 음에만 무게를 싣고, 나머지 음은 손가락 끝만 살짝 — 한 손 안에서 강약을 나눠요.",
        "pedal": "페달은 건반을 누른 '직후'에 밟고, 화음이 바뀌는 순간 떼었다 다시 밟아요.",
        "chord_octave": "화음·옥타브는 손 모양을 미리 만들어 두고 팔 무게로 한 번에 내려가요.",
        "hand_sync": "두 손이 함께 시작하는 음은 '하나, 둘' 세고 동시에 떨어지게.",
        "timing": "메트로놈을 켜고 박마다 소리 내어 세어 보세요.",
        "phrasing": "4마디를 한 문장으로: 가운데로 갈수록 조금 커지고, 끝에서 숨을 쉬어요.",
        "staccato": "스타카토는 손목으로 가볍게 튕기고, 건반 위에 손을 오래 두지 않아요.",
        "legato": "다음 음을 누른 뒤에 앞 음을 떼면 소리가 이어져요.",
        "fast_notes": "빠른 음표는 느린 빠르기에서 리듬 변형으로 연습한 뒤 조금씩 올려요.",
        "arpeggio": "아르페지오는 손목을 살짝 돌리며 팔이 손을 옮겨 주게 해요.",
        "repeated_notes": "반복 음은 손가락을 바꿔 가며(3·2·1) 치면 덜 지쳐요.",
        "leap": "도약은 눈이 먼저 가고 손이 미리 출발해요. 착지할 손 모양을 먼저 만들어요.",
        "transition": "엄지 넘기기는 손목을 낮추지 말고 팔을 옆으로 미끄러지듯.",
    ]

    /// Tips for one phrase of a Moonlight movement.
    public static func tip(for phrase: Phrase, in score: ScoreAsset, markings: [String] = []) -> TeacherTip {
        let a = phrase.measures.first ?? 1, b = phrase.measures.last ?? a
        let sec = sections.first { $0.movement == score.movement && $0.bars.contains(a) }
            ?? sections.first { $0.movement == score.movement && $0.bars.overlaps(a...b) }
        var tech = sec?.technique ?? []
        var focus = sec?.focus ?? []
        // from the notes of this phrase
        let notes = score.notes(for: phrase)
        let staccato = notes.filter { $0.articulations.contains("staccato") }.count
        let sf = notes.flatMap(\.dynamics).filter { ["sf", "sfz", "fz", "fp"].contains($0) }.count
        if staccato > 4, !tech.contains(where: { $0.contains("스타카토") }) { tech.append(skillTips["staccato"]!) }
        if sf > 0, !focus.contains(where: { $0.contains("sf") }) { focus.append("sf \(sf)곳: 그 음만 강하게, 바로 원래 크기로") }
        let rh = notes.filter { $0.hand == .R && $0.isScorableOnset }.sorted { $0.onset < $1.onset }
        var leaps = 0
        for (x, y) in zip(rh, rh.dropFirst()) where abs(y.pitch - x.pitch) >= 12 && y.onset > x.onset { leaps += 1 }
        if leaps >= 3 { tech.append(skillTips["leap"]!) }
        for s in phrase.skillIDs where tech.count < 4 {
            if let t = skillTips[s], !tech.contains(t), !["timing", "hand_sync", "phrasing"].contains(s) { tech.append(t) }
        }
        if tech.isEmpty { tech.append(skillTips["phrasing"]!) }
        if focus.isEmpty { focus.append("고른 박과 정확한 음") }
        let name = sec.map { "\($0.name) · \(phrase.barsKo)" } ?? phrase.barsKo
        return TeacherTip(section: name, feel: sec?.feel ?? "이 구간을 하나의 문장처럼, 처음과 끝을 생각하며 쳐요.",
                          technique: Array(tech.prefix(4)), focus: Array(focus.prefix(3)), markings: markings)
    }

    /// After one play-through: praise one thing, name at most two problems with the fix, give the next
    /// practice and the direction. `measureOfGroup` maps an onset group to its bar.
    public static func afterPlay(_ r: AttemptResult, exercise: Exercise, hand: HandSelection, qpm: Double,
                                 targetQPM: Double?, previous: [AttemptSummary], expectsSoft: Bool,
                                 touchInput: Bool = false,
                                 measureOfGroup: (Int) -> Int?) -> TeacherFeedback {
        let s = r.summary
        let a = r.analysis
        let f1 = s.f1 ?? 0
        var improve: [String] = []
        var practice: [String] = []
        func bars(_ groups: [Int]) -> String {
            let ms = Array(Set(groups.compactMap(measureOfGroup))).sorted()
            guard !ms.isEmpty else { return "" }
            return ms.prefix(3).map { "\($0)" }.joined(separator: "·") + "마디"
        }
        // Too little to judge only when the attempt stopped or the alignment is unreliable. Follow mode
        // (따라치기) has no timing to judge, but its notes are judged normally.
        if s.stopped || a == nil || (a?.confidenceLow ?? true) {
            return TeacherFeedback(praise: "끝까지 시도한 것만으로도 좋아요.", improve: ["이번 연주는 판단하기에 음이 너무 적었어요."],
                                   practiceNext: ["따라치기 모드로 처음부터 천천히 한 번 더 쳐 보세요."], direction: "먼저 음을 손에 익히는 것이 목표예요.")
        }
        let an = a!
        // pitches
        if let rec = an.pitch.recall, rec < 0.95 {
            let where_ = bars(an.missedGroups)
            improve.append("\(where_.isEmpty ? "몇 군데" : where_)에서 음을 놓쳤어요. 손 모양을 미리 준비하지 못해서일 때가 많아요.")
            practice.append("\(where_.isEmpty ? "틀린 곳" : where_)만 떼어 한 손씩 5번 → 앞뒤 한 마디를 붙여 3번 (덩어리 연습)")
        }
        if an.extraNoteCount >= 3 {
            improve.append("누르지 않아야 할 음이 \(an.extraNoteCount)개 섞였어요. 다음 화음 모양을 눈으로 먼저 보고 손을 옮겨요.")
        }
        // rhythm
        if let t = an.timing {
            if let tol = t.inToleranceRatio, tol < 0.75 {
                let w = t.worstGroup.flatMap(measureOfGroup).map { "\($0)마디 부근에서 " } ?? ""
                improve.append("\(w)박이 흔들려요. 어려운 곳에서 늦어지고 쉬운 곳에서 빨라지는 경우가 많아요.")
                practice.append("메트로놈 ♩=\(Int((qpm * 0.85).rounded()))로 낮추고, 박을 소리 내어 세며 2번")
            } else if let ioi = t.normalizedIOIError, ioi > 0.18 {
                improve.append("음 사이 간격이 고르지 않아요. 셋잇단·16분음표가 뭉치거나 벌어져요.")
                practice.append("리듬 변형 연습: 긴-짧, 짧-긴 리듬으로 각 2번 친 뒤 원래 리듬으로")
            }
        }
        if let hs = an.handSync?.medianAsyncMs, hs > 45, hand == .both {
            improve.append("두 손이 함께 눌러야 할 음이 평균 \(Int(hs))ms 어긋나요.")
            practice.append("양손이 같이 시작하는 화음만 뽑아서 '하나-둘'에 동시에 누르기")
        }
        // the on-screen keyboard has no touch velocity, so loudness is not judged there
        if !touchInput, let sd = an.velocitySD, sd > 16 {
            improve.append("소리 크기가 들쭉날쭉해요 (편차 \(Int(sd))). 손가락마다 무게가 다르기 때문이에요.")
            practice.append("아주 여리게(pp) 한 번, 보통 크기로 한 번 — 모든 음을 같은 크기로")
        }
        if !touchInput, expectsSoft, let mv = an.meanVelocity, mv > 72 {
            improve.append("악보는 여린 소리(p/pp)인데 조금 크게 쳤어요. 손목을 낮추고 건반을 천천히 눌러요.")
        }
        // praise: the best measured thing
        var praise = "끝까지 멈추지 않고 쳤어요."
        if f1 >= 0.97 { praise = "음이 거의 완벽해요!" }
        else if let tol = an.timing?.inToleranceRatio, tol >= 0.9 { praise = "박이 아주 안정적이에요." }
        else if f1 >= 0.9 { praise = "음은 거의 다 맞았어요." }
        if let prev = previous.last?.f1, f1 - prev >= 0.05 { praise += " 지난번보다 \(Int(((f1 - prev) * 100).rounded()))%p 좋아졌어요." }
        // direction
        let clean = f1 >= 0.97 && (an.timing?.inToleranceRatio ?? 1) >= 0.85
        var direction: String
        if clean, let target = targetQPM, qpm < target * 0.97 {
            direction = "깨끗하게 쳤으니 다음은 빠르기를 5% 올려 ♩=\(Int((qpm * 1.05).rounded()))에서 같은 정확도를 노려요."
        } else if clean && hand != .both {
            direction = "한 손은 충분해요. 이제 양손으로 천천히 합쳐 보세요."
        } else if clean {
            direction = "음과 박은 잡혔어요. 이제 셈여림과 프레이즈(커지고 작아지는 흐름)에 귀를 기울여 보세요."
        } else if f1 < 0.8 {
            direction = "지금은 정확도가 먼저예요. 빠르기를 낮추고(또는 따라치기로) 손이 음을 기억하게 해요."
        } else {
            direction = "틀린 곳만 짧게 고친 뒤 처음부터 한 번에 이어 쳐 보세요."
        }
        if improve.isEmpty { improve.append("크게 고칠 곳이 없어요. 소리의 아름다움에 집중해 보세요.") }
        if practice.isEmpty { practice.append(clean ? "같은 빠르기로 한 번 더 — 이번엔 셈여림을 과장해서" : "처음부터 한 번 더, 틀린 곳 앞에서 미리 손을 준비하며") }
        return TeacherFeedback(praise: praise, improve: Array(improve.prefix(2)), practiceNext: Array(practice.prefix(2)), direction: direction)
    }
}
