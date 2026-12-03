import 'package:package_info_plus/package_info_plus.dart';

/// 설치된 앱의 버전 정보를 읽는다.
///
/// 값은 `pubspec.yaml`의 `version: 1.0.0+1`에서 빌드 때 만들어진다.
/// 화면에 버전을 직접 적지 않으므로 version을 바꾸고 다시 빌드하면 화면도 바뀐다.
class AppInfoService {
  /// `1.0.0 (1)`처럼 버전 이름과 빌드 번호를 합친 문구를 돌려준다.
  Future<String> getVersionLabel() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  }
}
