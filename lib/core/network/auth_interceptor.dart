import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

// 워크북 보호 API에만 Bearer를 붙인다. TMDB·이미지·공개 API에는 절대 보내지 않는다.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._storage);
  final TokenStorage _storage;

  static final _favoriteMoviePath = RegExp(r'^/v8/favorites/[1-9]\d*$');

  bool _isProtected(RequestOptions options) {
    // MovieLog 서버가 아닌 곳(TMDB 등)에는 JWT를 붙이지 않는다.
    if (options.uri.host != 'workbook.devnoco.com') return false;
    final path = options.uri.path;
    final method = options.method.toUpperCase();

    // 로그인·회원가입·중복 확인·유저별 평점 조회는 보호 요청이 아니다.
    final memberOrRating =
        path == '/v8/members/me' ||
        path == '/v8/ratings' ||
        path.startsWith('/v8/ratings/');
    // 즐겨찾기: 등록(POST)·목록(GET) / 여부 조회(GET)·해제(DELETE)
    final favorites =
        (path == '/v8/favorites' && (method == 'GET' || method == 'POST')) ||
        (_favoriteMoviePath.hasMatch(path) &&
            (method == 'GET' || method == 'DELETE'));
    // 평점·즐겨찾기 통합 저장(Challenge)
    final movieRecord = path == '/v8/movie-records' && method == 'POST';

    return memberOrRating || favorites || movieRecord;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isProtected(options)) {
      handler.next(options);
      return;
    }
    // 이전 요청의 토큰을 재사용하지 않도록 매번 저장소에서 다시 읽는다.
    options.headers.remove('Authorization');
    try {
      final token = await _storage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    } catch (_) {
      // 서버 401과 기기 저장소 실패는 다른 오류로 구분한다.
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: StateError('인증 저장소를 읽지 못했습니다.'),
        ),
      );
    }
  }
}
