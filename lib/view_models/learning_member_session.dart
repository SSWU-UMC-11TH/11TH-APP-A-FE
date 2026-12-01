import 'package:flutter/foundation.dart';

// 회원가입으로 받은 memberId를 메모리에만 보관한다. 재시작하면 사라진다.
// memberId를 안다는 것은 인증이 아니며, JWT 주차에 토큰 기반으로 바뀐다.
class LearningMemberSession extends ChangeNotifier {
  int? memberId;

  void setMemberId(int id) {
    memberId = id;
    notifyListeners();
  }

  void clear() {
    memberId = null;
    notifyListeners();
  }
}
