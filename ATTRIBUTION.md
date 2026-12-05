# 출처와 라이선스

## 악보 (앱에 포함)
- **Beethoven, Piano Sonata No.14 Op.27 No.2 "Moonlight"** — Mutopia Project piece #276
  (https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=276). Source edition: Berners, 1908 (ed. A. Winterberger).
  Typeset by Mutopia contributors, **CC BY-SA 2.5** (https://creativecommons.org/licenses/by-sa/2.5/).
- 앱의 `Scores/*.json`(음표 이벤트·악구)과 `Notation/**/*.svg`(렌더링)는 위 LilyPond 원본을 변환한 2차 저작물이며 **CC BY-SA 2.5**로 제공됩니다. 원본 파일은 `tools/ingest/sources/mutopia/`에 그대로 포함되어 있습니다.
- 운지: 위 판본(1908)에 인쇄된 운지. 전문가 검토 전.

## 대조용 (앱에 포함하지 않음)
- craigsapp/beethoven-piano-sonatas (kernScores), sonata14-1/2/3.krn — Durand 1915, ed. Paul Dukas, encoded by Craig Stuart Sapp.
  저장소에 라이선스 표기가 없어 빌드 시 대조에만 사용하고 배포물에 넣지 않습니다.
- DCML Beethoven Piano Sonatas(CC BY-NC-SA 4.0)는 사용하지 않았습니다.

## 소프트웨어
- Verovio 6.4.1 (LGPL-3.0) — 빌드 시 SVG 생성에만 사용, 앱에 라이브러리 미포함.
- music21 9.3.0 (BSD-3-Clause) — 빌드 시 MusicXML 생성.
- 앱 런타임 외부 의존성 없음 (Apple SDK만 사용).

## 연구·교수법 근거
`MoonlightCore/Sources/MoonlightCore/Resources/Data/sources.json` 참고 (E01–E05). 앱 내 프로토콜 근거 등급(A–D) 표시는 해당 파일 기준이며, 구체 수치는 모두 제품 가설(D)입니다.
