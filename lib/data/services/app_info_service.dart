import 'package:package_info_plus/package_info_plus.dart';

// pubspec.yaml의 version(1.0.0+1)에서 만들어진 값을 설치된 앱에서 읽는다.
class AppInfoService {
  // 예: '1.0.0 (1)' — 버전 이름과 빌드 번호
  Future<String> getVersionLabel() async {
    final info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  }
}
