# ADR-001 아키텍처: 순수 Swift 코어 + 얇은 SwiftUI 앱
- 상태: 채택 (2026-12-05)
- 결정: 도메인 로직(MIDI 파싱, 정렬, 지표, 커리큘럼, 습관, 저장)을 UI·CoreMIDI·AVFoundation에 의존하지 않는 Swift 패키지 `MoonlightCore`로 분리. 앱은 CoreMIDI/AVAudioEngine/UserNotifications/WKWebView 어댑터와 SwiftUI 화면만 가짐.
- 이유: Mac이 없는 환경에서 엔진을 Linux에서 테스트하기 위함(지시서 §0 Windows 지침). DI·가짜 시계(`FakeClock`)·가상 MIDI로 결정적 테스트.
- 지시서 레이어 대응: MIDITransport(`CoreMIDITransport`+`MIDI1StreamParser`+`ConnectionMonitor`), ScoreStore(`ScoreLibrary`), ScoreRenderer(`ScoreWebView`+사전 렌더 SVG), Playback(`DemoScheduler`+`AudioService`), AlignmentEngine(`Aligner`), MetricsEngine, CurriculumEngine(`RuleEngine`/`MasteryEngine`/`LessonPlanner`), PracticeSessionCoordinator, Persistence(`JSONStore`/`BackupService`/`Migration`), Notifications(`NotificationService`), UI.
- 변경: 저장소는 SwiftData/SQLite 대신 원자적 JSON 파일. 개인용 단일 사용자·데이터 소량이라 충분하고 Linux에서 테스트 가능. 기록이 커지면 SQLite로 이전(스키마 버전 필드 준비됨).
- MIDI 콜백 스레드에서는 파싱 큐로 넘기기만 하고 UI/디스크/분석을 하지 않음.
