# Moonlight 앱을 Windows PC에서 iPad에 설치하기 (무료 Apple ID)

Mac 없이 설치하는 방법입니다. GitHub가 만든 설치 파일(.ipa)을 PC의 **Sideloadly**가 내 Apple ID로 서명해서 iPad에 넣습니다.

> 무료 Apple ID로 설치한 앱은 **7일 뒤 실행이 안 됩니다.** 그때마다 4단계를 다시 하면 됩니다(기록은 유지됩니다).
> 무료 ID로는 이런 앱을 동시에 3개까지만 설치할 수 있습니다.

## 1. 설치 파일 받기
1. GitHub에 로그인한 상태에서 저장소 `krhoroto/piano`의 **Actions** 탭 → 가장 최근 `ci` 실행을 엽니다.
2. 아래쪽 **Artifacts**에서 `Moonlight-날짜-시각KST`(예: `Moonlight-20261206-1834KST`)를 내려받습니다(zip).
3. 압축을 풀면 같은 이름의 `.ipa` 파일이 나옵니다.

## 2. PC 준비 (처음 한 번)
1. Sideloadly를 공식 사이트(https://sideloadly.io)에서 내려받아 설치합니다.
2. Sideloadly 안내에 따라 **iTunes와 iCloud를 Apple 웹사이트 버전으로** 설치합니다(Microsoft Store 버전은 인식이 안 될 수 있습니다).

## 3. iPad 준비 (처음 한 번)
1. iPad를 USB 케이블로 PC에 연결하고, iPad에 뜨는 "이 컴퓨터를 신뢰하겠습니까?"에서 **신뢰**를 누릅니다.

## 4. 설치
1. Sideloadly를 열고 위쪽에서 iPad가 선택됐는지 확인합니다.
2. 내려받은 `.ipa` 파일을 Sideloadly 창으로 끌어다 놓습니다.
3. Apple ID 칸에 이메일을 넣고 **Start** → 비밀번호(및 2단계 인증 코드)를 입력합니다.
   - 비밀번호는 Apple 서버로만 전송된다고 Sideloadly는 설명합니다. 걱정되면 이 용도로 별도 Apple ID를 만들어 써도 됩니다.
   - "App ID is not available" 같은 오류가 나면 **Advanced options**에서 Bundle ID를 `com.내이름.moonlight`처럼 바꾼 뒤 다시 Start 합니다.
4. "Done"이 나오면 설치 완료입니다.

## 5. iPad에서 실행 허용 (처음 한 번)
> **개발자 모드 메뉴는 4단계로 앱을 한 번 설치한 뒤에야 설정에 나타납니다.** 설치 전에는 메뉴가 없는 게 정상입니다.
> 메뉴가 보이는데 켜지지 않으면 회사·학교 등이 관리하는 iPad(기기 관리 프로필)일 수 있습니다.

1. **설정 → 개인정보 보호 및 보안 → (맨 아래) 개발자 모드**를 켜고 iPad를 재시동합니다. 재시동 후 뜨는 확인 창에서 **켜기**.
2. **설정 → 일반 → VPN 및 기기 관리**에서 내 Apple ID 항목을 눌러 **신뢰**합니다.
3. 홈 화면의 Moonlight 앱을 실행합니다.

## 6. 피아노 연결
YDP-164 뒷면 **USB TO HOST** 단자 ↔ USB A-B 케이블 ↔ (USB-C iPad는 USB-C 어댑터/허브) ↔ iPad.
앱 첫 화면 안내대로 건반 하나를 눌러 "입력이 확인됐어요"가 나오면 연결 성공입니다.

## 7일 후 다시 서명하기
앱이 열리지 않으면 4단계만 다시 하면 됩니다. 연습 기록은 그대로 남습니다.
불안하면 미리 앱 **설정 → 기록 → 내보내기**로 백업해 두세요.
