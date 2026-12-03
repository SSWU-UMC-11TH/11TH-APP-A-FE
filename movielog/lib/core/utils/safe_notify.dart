import 'package:flutter/foundation.dart';

/// 화면이 사라진(dispose) 뒤에는 notifyListeners를 호출하지 않도록 막는 mixin.
///
/// 서버 응답은 화면을 벗어난 뒤에 도착할 수 있다. ViewModel에 `with SafeNotify`를 붙이고
/// notifyListeners 대신 [notifyIfAlive]를, 결과를 반영하기 전에는 [isDisposed]를 확인한다.
mixin SafeNotify on ChangeNotifier {
  bool _disposed = false;
  bool get isDisposed => _disposed;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }
}
