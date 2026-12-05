# STATUS — 2026-12-05

## 0. 패키지 일관성 검증 (지시서 §10 (1))
- `Project_Moonlight_Work_Instructions.md` = `moonlight_spec/CLAUDE.md` (동일 내용). ZIP 2개는 동일 파일 목록·크기.
- JSON 4종 구문 정상. 프로토콜 25개(P01~P25) 모두 존재, `target_skill_ids` 전부 skills.json(20개)에 있음, `fallback_protocol_id` 전부 유효, `camera_required` 전부 false. 레퍼토리 20개(핵심 3, 보조 14, 후속 3) 모두 `pending`, `asset_path: null`.
- 지적 사항: README는 "보조곡 14개"라 하고 지시서는 "10~15개 후보" → 모순 아님. 레퍼토리의 `source_candidates` S03/S04는 확인 필요 상태 → 보조곡은 미탑재.

## 1. 환경 (실측)
| 항목 | 결과 |
|---|---|
| 사용자 PC | Windows (OneDrive 폴더). Mac/Xcode 없음 |
| iPad 모델/OS | **모름** — 확인 필요. 개발 타깃은 iPadOS 17+ 후보 (확정 전) |
| Apple 서명 | 확인 안 됨 |
| 빌드/테스트 환경 | 클라우드 Linux 컨테이너, Docker `swift:6.0-noble` (Swift 6.0.3), Python 3.13 + music21 9.3.0 + verovio 6.4.1 |
| LilyPond 실행 | 시도했으나 이 환경에서 다운로드 바이너리 실행이 허용되지 않음 → ADR-003의 대안 사용 |

## 2. 단계별 결과

### Phase 0 — MIDI 진단 (코드 완료 / 실물 미검증)
- 엔진: MIDI 파서, 키·페달 상태, 연결 상태 머신 — **테스트 통과**(Linux).
- 앱: `CoreMIDITransport`, `DiagnosticsView`, 가상 MIDI — **빌드 안 됨(NOT RUN)**. 앱 Swift 파일은 구문 파싱(`swiftc -parse`)만 통과, 타입 검사·컴파일은 Mac 필요.
- 실물 YDP-164: **NOT RUN**.

### Phase 1 — Vertical slice (코드 완료 / 앱 미빌드)
- 2악장 검증 악구(예: `moonlight_2.p05`, m.17–20) 기준으로 Wait/Tempo/Free/Assessment, 손별/양손, 시범, 결과, 자동 저장 — 엔진 단에서 실제 악보 데이터로 테스트 통과(`ContentTests.testRealPhraseExerciseAndSelfPlayScoresPerfect`).
- 고정 오선보: Verovio SVG + noteID 커서 (매핑률 1악장 99.9%, 2악장 100%, 3악장 100%). WKWebView 표시 코드는 미빌드.

### 콘텐츠 인제스트 (실행 완료)
- 원본: Mutopia `moonlight1/2/3-a4.ly` SHA-256
  - 1악장 `97f5f8f0b3cc31de38dd2c284f7e66f4f4b319fca0cdc941ee6f5f4927833ac5`
  - 2악장 `6132ec5dd22a626d4bb5c252a011716dc981c160d1d03ecde65fa6e0fd5dd7fd`
  - 3악장 `e5fcf3dc1f95818c98a10ac4e894dd388bd322c567eebb0f46131070d1c6304c`
  - (Mutopia 저장소 커밋 2144afd6, 대조본 craigsapp/beethoven-piano-sonatas 커밋 2d6627b8)
- 대조 결과(마디 단위, 독립 판본): 1악장 62/69, 2악장 59/61(못갖춘마디 포함), 3악장 190/201 일치. 불일치 20마디는 pending → 해당 악구는 레슨 비노출(개발 모드에서만 시범용 표시). 판본 차이인지 변환 오류인지는 사람 검토 필요 — `docs/VERIFICATION_REPORT.md`.
- 레슨 노출 가능 악구: 1악장 14/18, 2악장 13/15, 3악장 91/101.
- 처음 대조 시 일치율 ~90% → 파서 수정 3건(투명 음표 처리, 같은 음 공유 성부 병합, 대조본의 분할 마디 번호) 후 94%. 수정 이력은 숨기지 않음.

### Phase 2 — 교육 엔진 (코드·테스트 완료)
- 25개 프로토콜 로드·지원 상태 표기(guided / 변형 검증 필요 / 텍스트만). P19 페달, P23 머릿속 연습은 텍스트만, P05/P10/P12/P22는 검증된 변형·운지 데이터가 없으면 비활성.
- 규칙 엔진·숙련/복습·계획 — 테스트 통과.

### Phase 3 — 사용성 (코드 작성 / 미빌드)
- 4탭, 알림, Streak/Freeze, 성장(악구 지도·MIDI 재생), 접근성 라벨, 백업, 오프라인(네트워크 호출 코드 없음), 연결 복원.

## 3. 테스트 결과 (T01~T18)
테스트 로그: `docs/test-results/swift-test-linux-2026-12-05.log` — 2026-12-05, Linux x86_64, Swift 6.0.3, **62개 실행 / 0 실패**.

| ID | 결과 | 비고 |
|---|---|---|
| T01 | 로직 PASS / 실물 NOT RUN | 10회 재연결 시 중복 연결 없음(시뮬레이션) |
| T02 | 합성 fixture PASS / 실물 NOT RUN | vel0, running status, 분할 패킷, 화음, 페달, 음 고착 없음 |
| T03 | 부분 PASS | 단절·중단 시 평가 안 함. 실제 sleep/background는 NOT RUN |
| T04 | PASS | 누락 후 회복, 대체=FN+FP, 반복음, 삽입, 화음 순서, 단일 지연음 |
| T05 | PASS | Wait 시간 무감점·재사용 금지, Free 무채점, Tempo 카운트인, 표현 연주 판정 보류 |
| T06 | 부분 PASS | 붙임줄/꾸밈음/손 배정 제외, 반복·D.C. 전개. repeat ending 실연주 경로 UI는 미구현 |
| T07 | PASS | 실패 유형별 처방, 3회 실패·2분 무개선 전환, 통증 중단 |
| T08 | PASS | 당일≠장기 숙련, 1/3/7일 복습, unknown, 휴식 후 stale |
| T09 | PASS | 5/15/30/60분 예산 준수, 3악장 포함, 통증·피로 예외 |
| T10 | 로직 PASS | 5분/15분, Freeze 주 2회·이월 없음, 시간대 중복 방지, 알림 정책. 실제 알림 권한 NOT RUN |
| T11 | 코드 검토만 | 네트워크 호출 코드 없음, 악보·렌더링 번들. 기기 비행기 모드 NOT RUN |
| T12 | PASS | 체크섬, 손상 파일 거부, 병합 시 중복일 없음, 삭제 |
| T13 | NOT RUN | UI 테스트 코드만 작성(`App/MoonlightUITests`) |
| T14 | NOT RUN | 헤드폰/USB 오디오 경로 실물 확인 필요 |
| T15 | 자동 부분 PASS | 3악장 로드, 출처 표기, 미검증 마디 악구 비노출, 운지 출처 필수. 사람 검토 미완 |
| T16 | 합성 PASS / 실물 NOT RUN | 100 events/s × 60s 파싱 누락 0, 400음 정렬 < 5s. 입력→커서 50ms 미측정 |
| T17 | PASS | v1→v2 마이그레이션 |
| T18 | NOT RUN | 설치·서명 불가 환경 |

## 4. 미해결 / 사용자 확인이 필요한 일
1. **Mac 확보 방법 선택** (무료 Apple ID 7일 서명 / 유료 계정 / 지인 Mac 등) — README 참조.
2. iPad 모델·iPadOS 버전, 단자(USB-C/Lightning), 보유 케이블.
3. 실물 연결 후: 진단 화면에서 건반·페달 이벤트 확인(T01/T02), 헤드폰 경로(T14).
4. 선택: 검토 대기 20마디를 PDF와 비교 검토, 판본 운지 표시 여부.

## 5. 알려진 한계
- 오선보: 꾸밈음 미표시, 음자리표 변경 미반영, 아티큘레이션·셈여림·운지 기호 미표시. 화면 악보는 연습용 단순화 렌더링이며 원 판본 PDF를 대체하지 않음.
- 3악장 m.164–167(아르페지오 지속음 표기), m.188(카덴차) 등은 표기 차이로 pending.
- 지연 보정은 실측 전까지 0 (임의 보정 안 함).
- 모든 수치(임계값·시간 배분·Freeze 2회 등)는 제품 가설(근거 D).
