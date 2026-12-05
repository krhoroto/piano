# ADR-002 개발 환경: Mac 없음
- 상태: 채택
- 사실: 사용자 PC는 Windows. 작업 환경은 Linux 컨테이너. Xcode·iOS SDK·서명·실기기 없음.
- 결정: 코어는 Linux에서 빌드·테스트. iOS 앱은 XcodeGen `project.yml`로 제공(.xcodeproj를 손으로 만들지 않음 — 생성기가 더 안정적). macOS CI 워크플로 포함.
- 결과: iOS 빌드/설치/UI 테스트는 NOT RUN으로 기록. 컴파일 오류가 있을 수 있으며 첫 Mac 빌드 때 수정 필요.
