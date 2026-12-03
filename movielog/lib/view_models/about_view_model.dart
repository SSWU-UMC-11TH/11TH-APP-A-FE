import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/services/app_info_service.dart';

/// 앱 정보 화면(/my/about)의 버전 문구 상태.
///
/// 버전을 읽는 동안 화면을 벗어날 수 있으므로 [SafeNotify]로 dispose 뒤 알림을 막는다.
/// 읽기에 실패해도 화면 전체를 오류로 만들지 않고 문구만 바꾼다.
class AboutViewModel extends ChangeNotifier with SafeNotify {
  AboutViewModel(this._service);

  final AppInfoService _service;

  static const String loadingLabel = '확인 중...';
  static const String failedLabel = '확인할 수 없음';

  String _versionLabel = loadingLabel;

  String get versionLabel => _versionLabel;

  Future<void> load() async {
    String label;
    try {
      label = await _service.getVersionLabel();
    } catch (_) {
      label = failedLabel;
    }
    if (isDisposed) return;
    _versionLabel = label;
    notifyIfAlive();
  }
}
