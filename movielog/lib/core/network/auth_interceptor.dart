import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

/// MovieLog 보호 API 요청에만 `Authorization: Bearer {MovieLog JWT}`를 붙인다.
///
/// 보호용 Client에만 등록하고, 그 안에서도 host·path로 한 번 더 거른다.
/// TMDB Client에는 절대 등록하지 않는다(TMDB에는 TMDB Read Access Token만 보낸다).
/// BuildContext나 화면 이동은 다루지 않는다. 401 처리는 ViewModel이 code로 판단한다.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._storage);

  static const String movieLogHost = 'workbook.devnoco.com';

  final TokenStorage _storage;

  static final RegExp _favoriteByMovieId = RegExp(r'^/v8/favorites/[1-9]\d*$');

  /// 토큰이 필요한 v8 보호 API인지 판단한다.
  ///
  /// 로그인·회원가입·중복 확인·공개 유저별 평점 조회는 포함하지 않는다.
  /// 즐겨찾기는 명세에 있는 method만 보호 요청으로 본다.
  static bool isProtected(Uri uri, {String method = 'GET'}) {
    // MovieLog 서버가 아닌 곳(TMDB 등)에는 JWT를 붙이지 않는다.
    if (uri.host != movieLogHost) return false;
    final path = uri.path;
    final upper = method.toUpperCase();

    // 8주차의 /v7 경로를 /v8로 바꾼 내 정보·평점 쓰기
    final memberAndRatings =
        path == '/v8/members/me' ||
        path == '/v8/ratings' ||
        path.startsWith('/v8/ratings/');

    // 9주차 즐겨찾기: 등록(POST)·목록(GET) / 여부 조회(GET)·해제(DELETE)
    final favorites =
        (path == '/v8/favorites' && (upper == 'GET' || upper == 'POST')) ||
        (_favoriteByMovieId.hasMatch(path) &&
            (upper == 'GET' || upper == 'DELETE'));

    // 평점·즐겨찾기 통합 저장(Challenge)
    final movieRecord = path == '/v8/movie-records' && upper == 'POST';

    return memberAndRatings || favorites || movieRecord;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!isProtected(options.uri, method: options.method)) {
      handler.next(options);
      return;
    }
    // 이전 요청이나 다른 세션의 토큰을 재사용하지 않도록 매 요청마다 새로 읽는다.
    options.headers.remove('Authorization');
    try {
      final token = await _storage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    } catch (_) {
      // 서버 401과 기기 저장소 실패는 다른 오류다. 응답 없이 unknown으로 거절한다.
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
