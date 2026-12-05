import SwiftUI
import MoonlightCore

struct HomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var minutes = 15
    @State private var runningPlan: LessonPlan?
    @State private var freePlay = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading) {
                            Text("Moonlight").font(Theme.title(34))
                            Text("오늘도 음악과 함께").foregroundStyle(.secondary)
                        }
                        Spacer()
                        ConnectionChip()
                        NavigationLink { SettingsView() } label: { Image(systemName: "gearshape").frame(width: 44, height: 44) }
                            .accessibilityLabel("설정")
                    }
                    StreakWeekView()
                    planCard
                    HStack(spacing: 12) {
                        if let plan = model.todayPlan, plan.resumePointer > 0, plan.resumePointer < plan.tasks.count {
                            Button { runningPlan = plan } label: { Label("이어하기", systemImage: "play.circle") }
                                .buttonStyle(.bordered).frame(minHeight: 56)
                        }
                        Button { freePlay = true } label: { Label("자유 연주", systemImage: "music.note") }
                            .buttonStyle(.bordered).frame(minHeight: 56)
                    }
                    MovementProgressRow()
                }
                .padding(24)
            }
            .background(Theme.ivory.opacity(0.35))
            .fullScreenCover(item: $runningPlan) { plan in LessonRunnerView(plan: plan) }
            .fullScreenCover(isPresented: $freePlay) { FreePlayView() }
            .onAppear { minutes = model.data.settings.dailyMinutes }
        }
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("월광 소나타").font(Theme.title(22))
            if let p = model.todayPlan {
                if p.restSuggested { Label(p.message, systemImage: "leaf").font(.callout) }
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(p.tasks.enumerated()), id: \.element.id) { i, t in TaskPlanRow(index: i + 1, task: t, place: place(t), practiced: t.phraseID.map { model.data.phraseStates[$0] != nil } ?? false) }
                }
                Text("복습은 간격을 두고, 과제는 섞어서 배치했습니다. 각 과제를 시작할 때 이유와 방법을 보여 드려요.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Picker("연습 시간", selection: $minutes) {
                Text("5분").tag(5); Text("15분 기본").tag(15); Text("30분").tag(30); Text("60분").tag(60)
            }
            .pickerStyle(.segmented)
            .onChange(of: minutes) { _, m in model.refreshPlan(minutes: m) }
            Button {
                model.refreshPlan(minutes: minutes); runningPlan = model.todayPlan
            } label: {
                Text("오늘의 연습 시작").font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 56)
            }
            .buttonStyle(.borderedProminent).tint(Theme.forest)
            .accessibilityHint("오늘 계획의 첫 과제를 엽니다. 피아노 연결이 없어도 악보와 시범은 볼 수 있습니다.")
        }
        .padding(20).background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func place(_ t: LessonTask) -> String {
        guard let id = t.phraseID, let ph = model.phrase(id) else { return "자유 연주" }
        let mv = ph.scoreID.hasSuffix("1") ? "1악장" : ph.scoreID.hasSuffix("2") ? "2악장" : "3악장"
        return "\(mv) \(ph.measureRangeLabel)"
    }

    private func summary(_ p: LessonPlan) -> String {
        let names = p.tasks.compactMap { t -> String? in
            guard let id = t.phraseID, let ph = model.phrase(id) else { return t.slot == .free ? "자유 연주" : nil }
            let mv = ph.scoreID.hasSuffix("1") ? "1악장" : ph.scoreID.hasSuffix("2") ? "2악장" : "3악장"
            return "\(mv) \(ph.measureRangeLabel)"
        }
        return "오늘: " + names.joined(separator: " · ")
    }
}

struct StreakWeekView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        let today = LocalDay.string(Date(), timeZone: .current)
        let cur = model.data.streak.current(today: today)
        HStack(spacing: 10) {
            VStack(alignment: .leading) {
                Text("\(cur.days)일 연속").font(.headline)
                Text("연습 \(cur.practiceDays)일 · 보호 \(cur.frozenDays)일").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            ForEach((0..<7).reversed(), id: \.self) { k in
                let d = LocalDay.add(today, days: -k)
                let log = model.data.streak.logs[d]
                VStack(spacing: 2) {
                    Image(systemName: log?.metGoal == true ? "circle.inset.filled" : log?.countsAsPractice == true ? "circle.lefthalf.filled" : log?.frozen == true ? "snowflake" : "circle")
                        .foregroundStyle(log?.countsAsPractice == true ? Theme.forest : Theme.muted)
                    Text(String(d.suffix(2))).font(.caption2)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(d): " + (log?.metGoal == true ? "15분 목표 달성" : log?.countsAsPractice == true ? "연습함" : log?.frozen == true ? "보호일" : "기록 없음"))
            }
        }
        .padding(16).background(.background, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct MovementProgressRow: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        HStack(spacing: 12) {
            ForEach([("I. 교정 진행", "moonlight_1"), ("II. 학습 진행", "moonlight_2"), ("III. 테크닉/원곡 진행", "moonlight_3")], id: \.1) { label, id in
                let ps = model.scores[id]?.phrases.filter { $0.kind == "music" && $0.isLessonEligible } ?? []
                let stable = ps.filter { (model.data.phraseStates[$0.id]?.stage ?? .unlearned) >= .slowStable }.count
                VStack(alignment: .leading, spacing: 6) {
                    Text(label).font(.subheadline.weight(.semibold))
                    ProgressView(value: Double(stable), total: Double(max(ps.count, 1)))
                    Text("느린 안정 이상 \(stable)/\(ps.count) 악구").font(.caption).foregroundStyle(.secondary)
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }
}

extension LessonPlan: Identifiable {}

struct TaskPlanRow: View {
    let index: Int
    let task: LessonTask
    let place: String
    var practiced: Bool = false
    var body: some View {
        let info = LearningPrinciple.info(for: task, practicedBefore: practiced)
        HStack(spacing: 12) {
            Text("\(index)").font(.callout.monospacedDigit()).foregroundStyle(.secondary).frame(width: 18)
            Text(LearningPrinciple.slotKo(task, practicedBefore: practiced)).font(.caption.weight(.semibold))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(badgeColor.opacity(0.18), in: Capsule())
                .frame(minWidth: 76, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(place).font(.body.weight(.medium))
                if let info { Text("\(info.name) — \(info.why)").font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            }
            Spacer()
            Text("\(max(1, task.seconds / 60))분").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
    private var badgeColor: Color {
        switch task.slot { case .review: return Theme.gold; case .technique: return Theme.leftHand; case .music: return Theme.forest; case .free: return Theme.muted }
    }
}
