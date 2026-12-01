import 'package:flutter/foundation.dart';

import '../data/models/rating_dto.dart';

// v7에는 토큰 기반 '내 평점 목록 GET'이 없어서, 현재 로그인 세션에서
// 등록 response로 받은 Rating만 메모리에 보관한다. 재시작하면 복원되지 않는다.
class SessionRatingsStore extends ChangeNotifier {
  int? _version;
  final List<RatingDto> _ratings = [];

  // 세션 버전이 바뀌면(로그아웃·만료·다른 계정 로그인) 이전 세션 평점을 버린다.
  List<RatingDto> ratingsFor(int sessionVersion) {
    _sync(sessionVersion);
    return List.unmodifiable(_ratings);
  }

  void upsert(int sessionVersion, RatingDto rating) {
    _sync(sessionVersion);
    final index = _ratings.indexWhere((r) => r.ratingId == rating.ratingId);
    if (index == -1) {
      _ratings.insert(0, rating);
    } else {
      _ratings[index] = rating;
    }
    notifyListeners();
  }

  void remove(int sessionVersion, int ratingId) {
    _sync(sessionVersion);
    _ratings.removeWhere((r) => r.ratingId == ratingId);
    notifyListeners();
  }

  void _sync(int sessionVersion) {
    if (_version == sessionVersion) return;
    _version = sessionVersion;
    _ratings.clear();
  }
}
