# ADR-004 오선보 렌더링: 빌드 시 Verovio SVG
- 상태: 채택
- 결정: 앱에서 Verovio를 실행하지 않고, 빌드 시 music21→MusicXML→Verovio로 악구별 SVG를 미리 만들어 번들. Verovio 요소 ID ↔ 앱 noteID 매핑(timemap + MIDI pitch)을 `idmap.json`으로 저장하고 WKWebView에서 CSS 클래스로 커서 표시.
- 이유: 런타임 의존성·CDN 없음(오프라인), 자체 악보 렌더러 개발 금지 준수, Verovio(LGPL) 라이브러리를 앱에 링크하지 않음.
- 한계: 꾸밈음·음자리표 변경·기호 미표시, 악보 판형이 원 판본과 다름. 개선은 MEI 직접 생성 또는 앱 내 Verovio 통합(라이선스 검토 후).
