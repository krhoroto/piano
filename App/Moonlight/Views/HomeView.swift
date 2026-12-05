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
                    header
                    lessonCard
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) { StreakWeekView(); freePlayCard.frame(maxWidth: 320) }
                        VStack(spacing: 16) { StreakWeekView(); freePlayCard }
                    }
                    Text("악장별 진도").font(.headline).padding(.top, 4)
                    MovementProgressRow()
                }
                .padding(24)
                .frame(maxWidth: 1000)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.ivory.opacity(0.35))
            .fullScreenCover(item: $runningPlan) { plan in LessonRunnerView(plan: plan) }
            .fullScreenCover(isPresented: $freePlay) { FreePlayView() }
            .onAppear { minutes = model.data.settings.dailyMinutes }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(.dateTime.month().day().weekday(.wide).locale(Locale(identifier: "ko_KR"))))
                    .font(.subheadline).foregroundStyle(.secondary)
                Text("오늘도 한 걸음").font(Theme.title(34))
            }
            Spacer()
            ConnectionChip()
            NavigationLink { SettingsView() } label: { Image(systemName: "gearshape").font(.title3).frame(width: 44, height: 44) }
                .accessibilityLabel("설정")
        }
    }

    private var resumable: Bool {
        if let p = model.todayPlan { return p.resumePointer > 0 && p.resumePointer < p.tasks.count }
        return false
    }

    private var lessonCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("오늘의 레슨").font(Theme.title(26))
                Spacer()
                Menu {
                    Picker("연습 시간", selection: $minutes) {
                        Text("5분 · 짧게").tag(5); Text("15분 · 기본").tag(15); Text("30분").tag(30); Text("60분").tag(60)
                    }
                } label: {
                    Label("\(minutes)분", systemImage: "clock").font(.body.weight(.medium))
                        .padding(.horizontal, 14).frame(minHeight: 40)
                        .background(Theme.forest.opacity(0.1), in: Capsule())
                }
                .accessibilityLabel("연습 시간 \(minutes)분, 바꾸기")
                .onChange(of: minutes) { _, m in model.refreshPlan(minutes: m) }
            }
            if let p = model.todayPlan {
                if p.restSuggested { Label(p.message, systemImage: "leaf").font(.callout) }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(p.tasks.enumerated()), id: \.element.id) { i, t in
                        TaskPlanRow(index: i + 1, task: t, place: place(t),
                                    practiced: t.phraseID.map { model.data.phraseStates[$0] != nil } ?? false,
                                    state: i < p.resumePointer ? .done : (i == p.resumePointer ? .current : .upcoming),
                                    isLast: i == p.tasks.count - 1)
                    }
                }
            }
            Button {
                if resumable, let p = model.todayPlan { runningPlan = p }
                else { model.refreshPlan(minutes: minutes); runningPlan = model.todayPlan }
            } label: {
                Label(resumable ? "이어서 하기" : "레슨 시작", systemImage: "play.fill")
                    .font(.title3.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 60)
            }
            .buttonStyle(.borderedProminent).tint(Theme.forest)
            .accessibilityHint("오늘 계획의 첫 과제를 엽니다. 피아노가 없어도 화면 건반으로 해 볼 수 있어요.")
            Text("복습은 간격을 두고, 다른 악장과 섞어서 배치했어요. 과제마다 왜 하는지 먼저 알려 드려요.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(24)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
    }

    private var freePlayCard: some View {
        Button { freePlay = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "music.note").font(.title2).foregroundStyle(Theme.forest)
                    .frame(width: 48, height: 48).background(Theme.forest.opacity(0.1), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("자유 연주").font(.headline)
                    Text("채점 없이 마음대로").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 84)
            .background(.background, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func place(_ t: LessonTask) -> String {
        guard let id = t.phraseID, let ph = model.phrase(id), let s = model.score(for: id) else { return "자유 연주" }
        return "\(s.movementKo) · \(ph.barsKo)"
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
            ForEach([("1악장 · 느리게", "moonlight_1"), ("2악장 · 가볍게", "moonlight_2"), ("3악장 · 빠르게", "moonlight_3")], id: \.1) { label, id in
                let ps = model.scores[id]?.phrases.filter { $0.kind == "music" && $0.isLessonEligible } ?? []
                let stable = ps.filter { (model.data.phraseStates[$0.id]?.stage ?? .unlearned) >= .slowStable }.count
                VStack(alignment: .leading, spacing: 6) {
                    Text(label).font(.subheadline.weight(.semibold))
                    ProgressView(value: Double(stable), total: Double(max(ps.count, 1)))
                    Text("익힌 구간 \(stable) / \(ps.count)").font(.caption).foregroundStyle(.secondary)
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }
}

extension LessonPlan: Identifiable {}

struct TaskPlanRow: View {
    enum RowState { case done, current, upcoming }
    let index: Int
    let task: LessonTask
    let place: String
    var practiced: Bool = false
    var state: RowState = .upcoming
    var isLast = false

    var body: some View {
        let info = LearningPrinciple.info(for: task, practicedBefore: practiced)
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                ZStack {
                    Circle().fill(state == .upcoming ? Color.clear : Theme.forest)
                    Circle().stroke(Theme.forest, lineWidth: 2)
                    if state == .done { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.white) }
                    else { Text("\(index)").font(.caption.weight(.bold)).foregroundStyle(state == .current ? .white : Theme.forest) }
                }
                .frame(width: 28, height: 28)
                if !isLast { Rectangle().fill(Theme.forest.opacity(0.25)).frame(width: 2).frame(minHeight: 30) }
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(LearningPrinciple.slotKo(task, practicedBefore: practiced)).font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(badgeColor.opacity(0.18), in: Capsule())
                    Text(place).font(.body.weight(.semibold))
                    Spacer()
                    Text("\(max(1, task.seconds / 60))분").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if let info { Text("\(info.name) — \(info.why)").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.bottom, isLast ? 0 : 14)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(state == .done ? "완료" : state == .current ? "다음 과제" : "")
    }
    private var badgeColor: Color {
        switch task.slot { case .review: return Theme.gold; case .technique: return Theme.leftHand; case .music: return Theme.forest; case .free: return Theme.muted }
    }
}
