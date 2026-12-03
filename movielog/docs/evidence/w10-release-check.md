# 10주차 릴리스 점검 기록

- 실행 환경: Windows 11 · Flutter 3.47.9 (Dart 3.13.7) · Android 에뮬레이터 Pixel 3a **Android 14 (API 34)** · release APK
- 토큰·비밀번호·keystore 경로는 모두 `***`로 가렸습니다. 학습용 계정 이메일만 그대로 둡니다.

## 1. 앱 정보

| 항목 | 값 | 위치 |
| --- | --- | --- |
| 앱 표시명 | `MovieLog` | `android/app/src/main/AndroidManifest.xml` `android:label`, `ios/Runner/Info.plist` `CFBundleDisplayName` |
| 버전 | `1.0.0+1` → versionName `1.0.0`, versionCode `1` | `pubspec.yaml` `version` |
| namespace | `com.makeus.movielog` | `android/app/build.gradle.kts` |
| applicationId | `com.makeus.movielog.app` | `android/app/build.gradle.kts` |
| MainActivity | `android/app/src/main/kotlin/com/makeus/movielog/MainActivity.kt` (`package com.makeus.movielog`) | |
| iOS Bundle ID | `com.makeus.movielog.app` (RunnerTests: `com.makeus.movielog.app.RunnerTests`) | `ios/Runner.xcodeproj/project.pbxproj` |
| INTERNET 권한 | main Manifest에 선언 | `AndroidManifest.xml` |

```
$ grep -rn "com.example" android --include=*.kt --include=*.kts --include=*.gradle --include=*.xml
(출력 없음)
```

## 2. 코드 점검

```
$ flutter analyze
No issues found!

$ flutter test
00:36 +201: All tests passed!
```

10주차 추가 테스트 `test/about_test.dart`: AboutViewModel 성공/실패/dispose 후 늦은 응답, 마이페이지 ⓘ → `/my/about`(NavigationBar 없음, 버전 `1.0.0 (1)`, TMDB 문구·로고) → 뒤로가기 `/my`.

## 3. `.env`와 민감정보

```
$ cat .env (값 가림)
TMDB_ACCESS_TOKEN=***

$ git check-ignore -v .env
.gitignore:51:.env	.env
$ git ls-files .env
(출력 없음)
$ git log --all --oneline -- .env
(출력 없음)

$ git check-ignore -v android/key.properties
android/.gitignore:12:key.properties	android/key.properties
$ git status --short | grep -E "\.env|key\.properties|\.jks"
(출력 없음)
```

- `pubspec.yaml` `flutter: assets:`에 `.env` 등록, `lib/main.dart`에서 `await dotenv.load(fileName: '.env')`가 `runApp()`보다 먼저 실행됩니다.
- **release APK 안의 `.env` 확인**: `assets/flutter_assets/.env`를 zip에서 꺼내면 `TMDB_ACCESS_TOKEN=***(244자)`가 그대로 들어 있습니다. `.env`는 Git 노출만 막을 뿐 APK를 받은 사람에게는 숨겨지지 않으므로, APK 파일은 공유하지 않습니다.

## 4. 서명 (upload keystore)

- upload keystore: 프로젝트 밖 사용자 홈 폴더 `***/movielog-upload.jks` (RSA 2048, validity 10000일, alias `upload`)
- `android/key.properties`: storePassword/keyPassword/keyAlias/storeFile (Git 제외)
- `build.gradle.kts`: `signingConfigs.create("release")`가 `key.properties`를 읽고, `buildTypes.release.signingConfig = signingConfigs.getByName("release")`

```
$ apksigner verify --verbose --print-certs build/app/outputs/flutter-apk/app-release.apk
Verifies
Verified using v2 scheme (APK Signature Scheme v2): true
Number of signers: 1
Signer #1 certificate DN: CN=MovieLog, OU=UMC 11th, O=MovieLog, C=KR
Signer #1 certificate SHA-256 digest: b92f10f237d463e19bdc68a334bdde48976c60490aa0aea5703d3e99dcb2fb55

$ keytool -list -v -keystore ***/movielog-upload.jks -alias upload
SHA256: B9:2F:10:F2:37:D4:63:E1:9B:DC:68:A3:34:BD:DE:48:97:6C:60:49:0A:A0:AE:A5:70:3D:3E:99:DC:B2:FB:55

$ keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey   # 비교용
SHA256: 4C:53:30:F2:4C:F5:A6:AA:D7:84:D5:6B:45:E8:AB:F4:EE:CA:A7:3E:1F:C1:AD:72:94:AC:BF:19:4F:8A:89:9E
```

APK 인증서 SHA-256 = upload keystore SHA-256 (`b92f…fb55`), debug 키(`4C53…899E`)와는 다릅니다. 인증서 이름이 아니라 지문으로 판별했습니다.

## 5. 빌드 산출물

```
$ flutter build apk --release
√ Built build\app\outputs\flutter-apk\app-release.apk (55.4MB)

$ flutter build appbundle --release
√ Built build\app\outputs\bundle\release\app-release.aab (53.8MB)

$ adb install -r build/app/outputs/flutter-apk/app-release.apk
Performing Streamed Install
Success
```

## 6. 앱 아이콘 · 네이티브 Splash

- `flutter_launcher_icons ^0.14.4`, `flutter_native_splash ^2.4.8` (둘 다 `dev_dependencies`)
- 아이콘: `assets/icon/app_icon.png` → Android `mipmap-*/ic_launcher.png`, iOS `AppIcon.appiconset` (`remove_alpha_ios: true`)
- 어댑티브(Challenge B): 배경 `#FAF9F5`, 전경 `assets/icon/app_icon_foreground.png`(로고를 가운데 약 44% 폭에 두고 사방 여백) → `mipmap-anydpi-v26/ic_launcher.xml`
- Splash: `color #FAF9F5` + `image assets/icon/app_icon.png`(Android 11 이하·iOS), `android_12.color #FAF9F5`(Android 12+ — image를 지정하지 않아 런처 아이콘이 가운데 표시)
- 확인 기기는 **Android 14** 이므로 `android_12` 섹션이 적용된 화면입니다(`w10-14-native-splash-android14.png`).

실행 흐름 구분:

```
OS 네이티브 Splash(#FAF9F5 + 아이콘, Flutter 엔진 시작 전 OS가 그림)
→ Flutter 엔진 시작 → main()에서 .env 로드
→ 8주차 SplashScreen(/start, 저장된 토큰 확인·세션 복원)
→ 토큰 없음/만료: /login, 복원 성공: /home
```

## 7. 릴리스 Smoke Test (Android 14 에뮬레이터, release APK)

| # | 단계 | 결과 | 증거 |
| --- | --- | --- | --- |
| 1 | 앱 시작 (홈 화면 아이콘으로 실행) | 성공 | `w10-11-home-screen-icon.png` |
| 2 | 네이티브 Splash → W8 세션 Splash 구분 | 성공 | `w10-14-native-splash-android14.png` (W8 Splash는 토큰이 없어 즉시 `/login`으로 넘어가 짧게 지나감) |
| 3 | 로그인 화면 진입 | 성공 | `w10-20-login.png` |
| 4 | 로그인 성공 (v8 서버) | 성공 | `w10-21-home.png` |
| 5 | 홈 인기 영화 표시 (TMDB) | 성공 | `w10-21-home.png`, `w10-22-home-popular.png` |
| 6 | 영화 목록 / 검색 | 성공 | `w10-23-movies.png`, `w10-24-search.png` ("Inception") |
| 7 | 영화 상세 진입 | 성공 | `w10-25-detail.png` |
| 8 | 즐겨찾기 등록 / 해제 | 성공 | `w10-26-favorite-added.png`, `w10-29-favorite-removed.png` |
| 9 | 마이페이지 → 내 즐겨찾기 (등록 반영, 해제 후 빈 목록 갱신) | 성공 | `w10-27-mypage.png`, `w10-28-my-favorites.png`, `w10-30-my-favorites-empty.png` |
| 10 | ⓘ → 앱 정보(버전 `1.0.0 (1)`, TMDB 로고·출처 문구) → 뒤로가기 | 성공 | `w10-31-about.png`, `w10-32-back-to-mypage.png` |
| 11 | 로그아웃 | 성공 | `w10-33-logout-login.png` |
| 12 | 보호 화면 접근 차단 (로그아웃 뒤 뒤로가기는 앱 종료, 재실행 시 `/login`) | 성공 | `w10-35-back-after-logout-exits.png`, `w10-34-relaunch-blocked.png` |
| - | Smoke Test 연속 캡처 | - | `docs/videos/w10-release-smoke-test.gif` |
| - | iOS 무서명 빌드·시뮬레이터 (Challenge A) | 미검증 | Windows 환경이라 Xcode 사용 불가. Bundle ID·Display Name만 프로젝트 파일에서 변경 |
| - | iOS 배포용 IPA | 미검증 | macOS·유료 Apple Developer Program 없음 |
| - | Play 내부 테스트 | 미검증 | Play Console 개발자 계정 없음 (AAB 생성까지만 확인) |
| - | 실기기 설치 | 미검증 | 에뮬레이터에서만 확인 |
| - | Android 11 이하 Splash(`color`·`image`) | 미검증 | API 34 에뮬레이터만 사용 |

Smoke Test 계정은 학습 서버(workbook.devnoco.com v8)에 새로 만든 `mongmo.w10.4840@umc-study.dev`입니다.

## 8. 트러블슈팅

```
문제 상황: flutter pub add 뒤 "Building with plugins requires symlink support. Please enable Developer Mode" 메시지와 exit code 1
실행한 명령: flutter pub add package_info_plus / flutter pub get
사용한 플랫폼/기기: Windows 11
오류 메시지: Building with plugins requires symlink support.
확인한 파일: pubspec.lock, .flutter-plugins-dependencies
원인: Windows 데스크톱 플러그인 심볼릭 링크 생성에 개발자 모드가 필요함. 의존성 해석·pubspec.lock 갱신은 끝난 상태
수정 내용: Android 빌드에는 영향이 없어 그대로 진행
다시 실행한 명령: flutter analyze / flutter test / flutter build apk --release
결과: 모두 성공
남은 미검증: Windows 데스크톱 빌드(이번 주차 범위 아님)
```

```
문제 상황: dart pub add --dev flutter_launcher_icons flutter_native_splash가 0.9.3 / 2.2.16 같은 오래된 버전으로 해석됨
실행한 명령: dart pub add --dev flutter_launcher_icons flutter_native_splash
사용한 플랫폼/기기: Windows 11
오류 메시지: 없음 (flutter_launcher_icons 0.9.3 (0.14.4 available))
확인한 파일: pubspec.yaml, pubspec.lock
원인: 버전을 지정하지 않으면 다른 의존성(xml)과 함께 풀 수 있는 조합을 찾다가 오래된 버전을 고름
수정 내용: dart pub add --dev "flutter_launcher_icons:^0.14.4" "flutter_native_splash:^2.4.8"로 최신 버전을 지정 (xml 7.0.1 → 6.6.1로 내려가며 해결)
다시 실행한 명령: dart run flutter_launcher_icons / dart run flutter_native_splash:create
결과: 아이콘·Splash 생성 성공
남은 미검증: 없음
```

```
문제 상황: 어댑티브 아이콘을 적용하기 전에는 로고가 흰 원 안의 작은 사각형으로 보임
실행한 명령: dart run flutter_launcher_icons (adaptive 설정 없이)
사용한 플랫폼/기기: Android 14 에뮬레이터
오류 메시지: 없음
확인한 파일: android/app/src/main/res/mipmap-*/ic_launcher.png
원인: Android 8.0+ 런처가 일반 아이콘을 흰 배경 모양 안에 축소해 넣음
수정 내용: adaptive_icon_background "#FAF9F5", adaptive_icon_foreground(투명 전경, 안전 영역 안 로고) 추가 후 재생성, 앱 삭제 후 재설치
다시 실행한 명령: flutter clean / flutter build apk --release / adb uninstall com.makeus.movielog.app / adb install
결과: 원 전체가 warmWhite 배경이고 로고가 잘리지 않음 (w10-15-adaptive-before-after.png)
남은 미검증: 다른 아이콘 모양(사각·물방울) — 에뮬레이터 런처가 모양 변경을 지원하지 않음
```
