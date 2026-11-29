/// 지금 도착한 응답이 "현재 로그인 세션"의 것인지 판정한다.
///
/// [AuthSessionBridge]만 [startSession]·[invalidate]를 호출한다.
/// 화면이나 ViewModel은 요청 시점의 [generation]을 기억해 두었다가 [isCurrent]로 확인만 한다.
/// 계정 구분에는 GET me로 확인한 email을 쓰고, memberId를 추측하지 않는다.
class SessionGuard {
  int _generation = 0;
  String? _accountId;

  int get generation => _generation;
  String? get accountId => _accountId;

  /// 검증된 새 세션을 시작한다. 같은 계정이라도 토큰이 새로 발급되면 새 세션이다.
  int startSession(String accountId) {
    _accountId = accountId;
    return ++_generation;
  }

  /// 로그아웃·만료·계정 전환. 이전 세션에서 시작한 요청의 결과는 모두 버려진다.
  void invalidate() {
    _accountId = null;
    _generation++;
  }

  bool isCurrent(int generation, String accountId) =>
      _generation == generation && _accountId == accountId;
}
