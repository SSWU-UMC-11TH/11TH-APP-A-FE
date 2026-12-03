import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movielog/screens/favorites_screen.dart';
import 'package:movielog/screens/login_screen.dart';
import 'package:movielog/screens/movie_search_screen.dart';
import 'package:movielog/widgets/favorite_button.dart';
import 'package:movielog/widgets/movie_card.dart';
import 'package:movielog/widgets/movielog_button.dart';
import 'package:movielog/widgets/rating_dialog.dart';

import 'support/fake_movie_log_services.dart';
import 'support/fake_tmdb_movie_service.dart';

const String tokenA = 'token-movie@umc.com';

late FakeTmdbMovieService service;
late FakeMovieLogBackend backend;

/// 실제 휴대폰과 비슷한 세로 화면(360x800)에서 앱을 띄운다.
Future<void> pumpAt(WidgetTester tester, String location) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await pumpMovieLogApp(tester, backend, service, location: location);
}

final Finder bookmark = find.descendant(
  of: find.byType(FavoriteButton),
  matching: find.byType(IconButton),
);

IconData? bookmarkIcon(WidgetTester tester) =>
    (tester.widget<IconButton>(bookmark.first).icon as Icon).icon;

/// 화면에 Scrollable이 여럿(장르 Chip·TextField 등)이라 목록의 Scrollable을 직접 고른다.
Finder scrollableOf(Finder list) =>
    find.descendant(of: list, matching: find.byType(Scrollable)).first;

Future<void> openFavoritesFromMyPage(WidgetTester tester) async {
  routerOf(tester).go('/my');
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('내 즐겨찾기'));
  await tester.tap(find.text('내 즐겨찾기'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    service = FakeTmdbMovieService()
      ..detailById = {
        550: fixtureMovie(550, title: '파이트 클럽'),
        680: fixtureMovie(680, title: '펄프 픽션'),
        13: fixtureMovie(13, title: '포레스트 검프'),
      };
    backend = FakeMovieLogBackend();
  });

  group('영화 상세 즐겨찾기 버튼', () {
    testWidgets('진입 시 서버 여부를 반영하고, 등록·해제 중에는 북마크 자리에만 인디케이터를 보여 준다', (
      tester,
    ) async {
      await pumpAt(tester, '/movies/550');
      expect(backend.favoriteApi.checkCalls, [550]);
      expect(bookmarkIcon(tester), Icons.bookmark_border);
      // 3주차 mock 버튼은 없다.
      expect(find.widgetWithText(OutlinedButton, '즐겨찾기'), findsNothing);

      final gate = Completer<void>();
      backend.favoriteApi.writeGate = gate;
      await tester.tap(bookmark);
      await tester.pump();
      expect(find.byKey(const ValueKey('favorite-progress')), findsOneWidget);
      expect(bookmark, findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(bookmarkIcon(tester), Icons.bookmark);
      expect(find.text('즐겨찾기에 추가했습니다.'), findsOneWidget);
      await flushSnackBar(tester);

      backend.favoriteApi.writeGate = null;
      await tester.tap(bookmark);
      await tester.pumpAndSettle();
      expect(bookmarkIcon(tester), Icons.bookmark_border);
      expect(find.text('즐겨찾기에서 삭제했습니다.'), findsOneWidget);
      expect(backend.favoriteApi.server[tokenA], isEmpty);
      await flushSnackBar(tester);
    });

    testWidgets('등록에 실패하면 이전 아이콘을 유지하고 실패를 안내한다', (tester) async {
      await pumpAt(tester, '/movies/550');
      backend.favoriteApi.failNetwork = true;
      await tester.tap(bookmark);
      await tester.pumpAndSettle();

      expect(bookmarkIcon(tester), Icons.bookmark_border);
      expect(find.text('즐겨찾기 등록에 실패했습니다.'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      await flushSnackBar(tester);
    });

    testWidgets('여부 조회가 AUTH401_4이면 세션을 정리하고 로그인 화면으로 간다', (tester) async {
      backend.favoriteApi.expired = true;
      await pumpAt(tester, '/movies/550');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('로그인이 만료됐어요. 다시 로그인해 주세요.'), findsOneWidget);
      expect(backend.tokenStorage.token, isNull);
      await flushSnackBar(tester);
    });
  });

  group('마이페이지 → 내 즐겨찾기', () {
    testWidgets('목록을 보여 주고, 상세에서 해제한 뒤 뒤로가면 목록에서 사라진다', (tester) async {
      backend.favoriteApi.seed(tokenA, [550, 680]);
      await pumpAt(tester, '/home');
      await openFavoritesFromMyPage(tester);

      expect(routerOf(tester).state.uri.path, '/my/favorites');
      expect(find.byType(FavoritesScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isTrue);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byType(MovieCardContent), findsNWidgets(2));
      expect(find.text('파이트 클럽'), findsOneWidget);

      await tester.tap(find.text('파이트 클럽'));
      await tester.pumpAndSettle();
      expect(routerOf(tester).state.uri.path, '/movies/550');
      expect(bookmarkIcon(tester), Icons.bookmark);
      await tester.tap(bookmark);
      await tester.pumpAndSettle();
      await flushSnackBar(tester);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.byType(FavoritesScreen), findsOneWidget);
      expect(find.text('파이트 클럽'), findsNothing);
      expect(find.text('펄프 픽션'), findsOneWidget);
      expect(backend.favoriteApi.listCalls, 2);
    });

    testWidgets('빈 목록·조회 오류·영화 정보 한 건 실패를 서로 다르게 보여 준다', (tester) async {
      await pumpAt(tester, '/my/favorites');
      expect(find.text('아직 즐겨찾기한 영화가 없습니다.'), findsOneWidget);

      backend.favoriteApi.failNetwork = true;
      routerOf(tester).go('/my');
      await tester.pumpAndSettle();
      routerOf(tester).go('/my/favorites');
      await tester.pumpAndSettle();
      expect(find.text('내 즐겨찾기 목록을 불러오지 못했습니다.'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);

      backend.favoriteApi.failNetwork = false;
      backend.favoriteApi.seed(tokenA, [550, 680]);
      service.failDetailIds = {680};
      await tester.tap(find.widgetWithText(MovieLogButton, '다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text('파이트 클럽'), findsOneWidget);
      expect(find.text('영화 #680'), findsOneWidget);
      expect(find.text('영화 정보를 불러오지 못했습니다.'), findsOneWidget);

      service.failDetailIds = {};
      service.detailCalls.clear();
      await tester.tap(find.widgetWithText(MovieLogButton, '정보 재조회'));
      await tester.pumpAndSettle();
      expect(service.detailCalls, [680]);
      expect(find.text('펄프 픽션'), findsOneWidget);
      expect(find.text('영화 #680'), findsNothing);
    });

    testWidgets('로그아웃 후 다른 계정으로 로그인하면 이전 계정의 즐겨찾기가 보이지 않는다', (tester) async {
      backend.authApi.accounts['other@umc.com'] = (
        password: 'Other123!',
        nickname: '다른계정',
      );
      backend.memberApi.members['token-other@umc.com'] = fixtureMember(
        email: 'other@umc.com',
        nickname: '다른계정',
      );
      backend.favoriteApi.seed(tokenA, [550]);
      backend.favoriteApi.seed('token-other@umc.com', [13]);

      await pumpAt(tester, '/home');
      await openFavoritesFromMyPage(tester);
      expect(find.text('파이트 클럽'), findsOneWidget);

      routerOf(tester).go('/my');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '로그아웃'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'other@umc.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'Other123!');
      await tester.tap(find.widgetWithText(MovieLogButton, '로그인'));
      await tester.pumpAndSettle();

      await openFavoritesFromMyPage(tester);
      expect(find.text('파이트 클럽'), findsNothing);
      expect(find.text('포레스트 검프'), findsOneWidget);
    });
  });

  group('영화 목록 다음 page', () {
    testWidgets('끝까지 스크롤하면 다음 page를 붙이고, 실패하면 같은 page를 다시 시도한다', (
      tester,
    ) async {
      await pumpAt(tester, '/movies');
      expect(service.discoverCalls.map((c) => c.page), [1]);

      service.failDiscoverPages = {2};
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -6000),
        3000,
      );
      await tester.pumpAndSettle();
      expect(service.discoverCalls.map((c) => c.page), [1, 2]);
      final retry = find.widgetWithText(MovieLogButton, '다음 페이지 다시 시도');
      await tester.scrollUntilVisible(
        retry,
        200,
        scrollable: scrollableOf(find.byType(CustomScrollView)),
      );
      expect(retry, findsOneWidget);
      // 기존 카드는 그대로 있다.
      expect(find.byType(MovieCard), findsWidgets);

      service.failDiscoverPages = {};
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(service.discoverCalls.map((c) => c.page), [1, 2, 2]);
      expect(retry, findsNothing);
    });
  });

  group('영화 검색', () {
    testWidgets('목록의 검색 아이콘으로 들어가 결과를 보고 상세로 이동한다', (tester) async {
      await pumpAt(tester, '/movies');
      await tester.tap(find.byTooltip('영화 검색'));
      await tester.pumpAndSettle();
      expect(routerOf(tester).state.uri.path, '/movies/search');
      expect(find.byType(MovieSearchScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('검색어를 입력하면 영화를 찾아 드려요.'), findsOneWidget);

      // 빈 검색어는 서버에 보내지 않는다.
      await tester.tap(find.byTooltip('검색'));
      await tester.pump();
      expect(find.text('검색어를 입력해 주세요.'), findsOneWidget);
      expect(service.searchCalls, isEmpty);

      await tester.enterText(find.byType(TextField), '인셉션');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(service.searchCalls.single, (page: 1, query: '인셉션'));
      expect(find.text('인셉션 결과 1'), findsOneWidget);

      // 제출 뒤 debounce 타이머가 다시 요청하지 않는다.
      await tester.pump(MovieSearchScreen.debounceDuration);
      expect(service.searchCalls, hasLength(1));

      final first = service.searchCalls.length;
      await tester.tap(find.text('인셉션 결과 1'));
      await tester.pumpAndSettle();
      expect(routerOf(tester).state.uri.path, startsWith('/movies/'));
      expect(find.text('Cinema Archive'), findsOneWidget);
      expect(service.searchCalls, hasLength(first));
    });

    testWidgets('결과 없음과 오류를 구분하고 다시 시도할 수 있다', (tester) async {
      await pumpAt(tester, '/movies/search');
      await tester.enterText(find.byType(TextField), '없는영화');
      await tester.tap(find.byTooltip('검색'));
      await tester.pumpAndSettle();
      expect(find.text('"없는영화" 검색 결과가 없습니다.'), findsOneWidget);

      service.failSearch = true;
      await tester.enterText(find.byType(TextField), '인셉션');
      await tester.tap(find.byTooltip('검색'));
      await tester.pumpAndSettle();
      expect(find.text('검색 결과를 불러오지 못했습니다.'), findsOneWidget);

      service.failSearch = false;
      await tester.tap(find.widgetWithText(MovieLogButton, '다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text('인셉션 결과 1'), findsOneWidget);
    });

    testWidgets('입력을 멈추고 500ms가 지나면 마지막 검색어로 한 번만 검색한다(Challenge)', (
      tester,
    ) async {
      await pumpAt(tester, '/movies/search');
      for (final value in ['어', '어벤', '어벤져', '어벤져스']) {
        await tester.enterText(find.byType(TextField), value);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(service.searchCalls, isEmpty);

      await tester.pump(MovieSearchScreen.debounceDuration);
      await tester.pumpAndSettle();
      expect(service.searchCalls.single, (page: 1, query: '어벤져스'));
      expect(find.text('어벤져스 결과 1'), findsOneWidget);

      // 공백만 입력하면 요청하지 않는다.
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump(MovieSearchScreen.debounceDuration);
      expect(service.searchCalls, hasLength(1));
    });

    testWidgets('검색 결과는 더 보기로 이어서 불러온다', (tester) async {
      await pumpAt(tester, '/movies/search');
      await tester.enterText(find.byType(TextField), '인셉션');
      await tester.tap(find.byTooltip('검색'));
      await tester.pumpAndSettle();

      final more = find.widgetWithText(MovieLogButton, '더 보기');
      await tester.scrollUntilVisible(
        more,
        200,
        scrollable: scrollableOf(find.byType(ListView)),
      );
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(service.searchCalls.last, (page: 2, query: '인셉션'));
      await tester.scrollUntilVisible(
        find.text('더 이상 조회할 페이지가 없습니다.'),
        200,
        scrollable: scrollableOf(find.byType(ListView)),
      );
      expect(more, findsNothing);
    });
  });

  group('평점·즐겨찾기 통합 저장 (Challenge)', () {
    Future<void> openRatingDialog(WidgetTester tester, int movieId) async {
      await pumpAt(tester, '/movies/$movieId');
      await tester.tap(find.widgetWithText(ElevatedButton, '평점 남기기'));
      await tester.pumpAndSettle();
      final stars = find.descendant(
        of: find.byType(RatingDialog),
        matching: find.byIcon(Icons.star),
      );
      await tester.tap(stars.at(3));
      await tester.pumpAndSettle();
    }

    final Finder confirm = find.descendant(
      of: find.byType(RatingDialog),
      matching: find.widgetWithText(MovieLogButton, '확인'),
    );

    testWidgets('체크하면 movie-records로 한 번에 저장하고 북마크를 서버 값으로 맞춘다', (
      tester,
    ) async {
      await openRatingDialog(tester, 550);
      expect(find.text('즐겨찾기에도 추가'), findsOneWidget);
      await tester.tap(find.text('즐겨찾기에도 추가'));
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(find.byType(RatingDialog), findsNothing);
      expect(backend.movieRecordApi.calls.single, {
        'movieId': 550,
        'score': 4,
        'addToFavorites': true,
      });
      expect(backend.ratingService.createCalls, isEmpty);
      expect(find.text('평점을 저장했습니다.'), findsOneWidget);
      expect(bookmarkIcon(tester), Icons.bookmark);
      await flushSnackBar(tester);
    });

    testWidgets('체크하지 않으면 addToFavorites=false로 보내고 북마크는 그대로다', (tester) async {
      await openRatingDialog(tester, 550);
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(backend.movieRecordApi.calls.single['addToFavorites'], isFalse);
      expect(bookmarkIcon(tester), Icons.bookmark_border);
      await flushSnackBar(tester);
    });

    testWidgets('FAVORITE409_1이면 Dialog를 닫고 Snackbar로 안내한다', (tester) async {
      backend.movieRecordApi.failure = (
        status: 409,
        code: 'FAVORITE409_1',
        message: '이미 이 영화를 즐겨찾기하셨습니다.',
      );
      await openRatingDialog(tester, 550);
      await tester.tap(find.text('즐겨찾기에도 추가'));
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(find.byType(RatingDialog), findsNothing);
      expect(
        find.textContaining('이미 즐겨찾기한 영화라 평점도 저장되지 않았습니다.'),
        findsOneWidget,
      );
      await flushSnackBar(tester);
    });

    testWidgets('네트워크 실패는 Dialog를 열어 두고 입력한 별점·코멘트를 유지한다', (tester) async {
      backend.movieRecordApi.failNetwork = true;
      await openRatingDialog(tester, 550);
      final comment = find.descendant(
        of: find.byType(RatingDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(comment, '다시 보고 싶다');
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(find.byType(RatingDialog), findsOneWidget);
      expect(find.text('네트워크 연결을 확인한 뒤 다시 시도해 주세요.'), findsOneWidget);
      expect(find.text('4점'), findsOneWidget);
      expect(tester.widget<TextField>(comment).controller!.text, '다시 보고 싶다');
    });
  });
}
