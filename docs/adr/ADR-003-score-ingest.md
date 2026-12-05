# ADR-003 악보 인제스트: LilyPond 원본 직접 해석 + 독립 판본 대조
- 상태: 채택
- 배경: 지시서는 Mutopia(CC BY-SA)를 1차 소스로 지정. 표준 경로(LilyPond/MuseScore로 MusicXML 변환)는 이 환경에서 불가(LilyPond 바이너리 실행 불허, python-ly의 MusicXML 변환은 2.10 문법 파일에서 오류).
- 결정: `tools/ingest/ly_parser.py` — 이 3개 파일에 쓰인 LilyPond 문법 부분집합을 해석해 음표 이벤트를 직접 추출(상대 음높이, 화음, 잇단음, 꾸밈음, 성부, 보표 이동, 반복·다른 끝, 붙임줄, 운지, 투명 음표). MIDI로 악보를 재구성하지 않음.
- 검증: 편집본과 인코더가 다른 kernScores(Durand 1915) 인코딩과 마디별 대조(`verify_scores.py`). 같은 원천이 아니므로 독립 근거. 일치 마디만 레슨 노출, 불일치는 pending + 보고서.
- 위험: 파서 버그와 판본 차이를 자동으로 구별할 수 없음 → 사람 검토 항목으로 남김. LilyPond가 쓸 수 있는 환경이 생기면 공식 MIDI 출력과 3중 대조 권장.
