import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/session/session_guard.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/app_info_service.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/member_api_service.dart';
import '../data/services/rating_api_service.dart';
import '../data/services/sign_up_service.dart';
import '../data/services/tmdb_movie_service.dart';
import '../screens/about_screen.dart';
import '../screens/edit_profile_screen.dart';
import '../screens/favorites_screen.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/main_screen.dart';
import '../screens/movie_detail_loader.dart';
import '../screens/movie_list_screen.dart';
import '../screens/movie_search_screen.dart';
import '../screens/my_page_screen.dart';
import '../screens/my_ratings_screen.dart';
import '../screens/signup_screen.dart';
import '../screens/splash_screen.dart';
import '../view_models/about_view_model.dart';
import '../view_models/auth_view_model.dart';
import '../view_models/edit_profile_view_model.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/movie_home_view_model.dart';
import '../view_models/movie_list_view_model.dart';
import '../view_models/my_ratings_view_model.dart';
import '../view_models/paged_movies_view_model.dart';
import '../view_models/session_ratings_store.dart';
import '../view_models/signup_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movielog_button.dart';

// 인증 상태만 보고 어느 화면을 허용할지 정한다. 비동기 작업은 하지 않는다.
String? authRedirect(AuthStatus status, String location) {
  const publicPaths = {'/login', '/signup'};
  final atStart = location == '/start';
  final atPublic = publicPaths.contains(location);

  return switch (status) {
    // 토큰 확인 중 또는 확인 실패(재시도): 스플래시 유지
    AuthStatus.initializing ||
    AuthStatus.retryRequired => atStart ? null : '/start',
    // 로그아웃 또는 로그인 요청 중: 공개 화면만 허용
    AuthStatus.signedOut ||
    AuthStatus.authenticating => atPublic ? null : '/login',
    // 로그인됨: 스플래시와 로그인·회원가입 화면은 홈으로 보낸다.
    AuthStatus.signedIn => (atStart || atPublic) ? '/home' : null,
  };
}

class AppRouter {
  AppRouter._();

  static final rootNavigatorKey = GlobalKey<NavigatorState>();

  // refreshListenable에 AuthViewModel을 연결하려고 인스턴스를 받아 만든다.
  static GoRouter createRouter(AuthViewModel authViewModel) {
    return GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/start',
      // 인증 상태가 바뀌면 redirect를 다시 실행한다.
      refreshListenable: authViewModel,
      redirect: (context, state) =>
          authRedirect(authViewModel.status, state.uri.path),
      routes: [
        GoRoute(
          path: '/start',
          builder: (context, state) {
            final auth = context.watch<AuthViewModel>();
            return SplashScreen(
              message: auth.message,
              onRetry: auth.status == AuthStatus.retryRequired
                  ? auth.restoreSession
                  : null,
            );
          },
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/signup',
          builder: (context, state) => ChangeNotifierProvider<SignUpViewModel>(
            create: (context) => SignUpViewModel(context.read<SignUpService>()),
            child: const SignUpScreen(),
          ),
        ),
        ShellRoute(
          builder: (context, state, child) {
            return MainScreen(
              currentIndex: indexFromLocation(state.uri.path),
              child: child,
            );
          },
          routes: [
            GoRoute(
              path: '/home',
              // 화면별 ViewModel은 Route 안에서 만들고, 생성 시 한 번만 불러온다.
              builder: (context, state) =>
                  ChangeNotifierProvider<MovieHomeViewModel>(
                    create: (context) =>
                        MovieHomeViewModel(context.read<TmdbMovieService>())
                          ..loadPopular(),
                    child: const HomeScreen(),
                  ),
            ),
            GoRoute(
              path: '/movies',
              // 장르 Chip과 page 목록은 서로 다른 ViewModel이 맡는다.
              builder: (context, state) => MultiProvider(
                providers: [
                  ChangeNotifierProvider<MovieListViewModel>(
                    create: (context) =>
                        MovieListViewModel(context.read<TmdbMovieService>()),
                  ),
                  ChangeNotifierProvider<PagedMoviesViewModel>(
                    create: (context) => PagedMoviesViewModel(
                      tmdbApi: context.read<TmdbMovieService>(),
                    ),
                  ),
                ],
                child: const MovieListScreen(),
              ),
              routes: [
                // 정적인 search를 동적인 :movieId보다 먼저 등록해야 영화 id로 해석되지 않는다.
                GoRoute(
                  path: 'search',
                  parentNavigatorKey: rootNavigatorKey,
                  // 영화 목록과 별도의 인스턴스를 쓴다.
                  builder: (context, state) =>
                      ChangeNotifierProvider<PagedMoviesViewModel>(
                        create: (context) => PagedMoviesViewModel(
                          tmdbApi: context.read<TmdbMovieService>(),
                        ),
                        child: const MovieSearchScreen(),
                      ),
                ),
                GoRoute(
                  // 상세 화면은 NavigationBar 없이 전체 화면으로 표시
                  parentNavigatorKey: rootNavigatorKey,
                  // 주소에는 배열 index가 아니라 TMDB id가 들어간다.
                  path: ':movieId',
                  builder: (context, state) {
                    final id = int.tryParse(
                      state.pathParameters['movieId'] ?? '',
                    );
                    if (id == null || id < 1) {
                      return const MovieDetailMessage(
                        message: '영화 ID가 올바르지 않습니다.',
                      );
                    }
                    final auth = context.watch<AuthViewModel>();
                    final member = auth.member;
                    final guard = context.read<SessionGuard>();
                    // 내 정보가 준비되고 현재 세션과 일치할 때까지 기다린다.
                    if (member == null || guard.accountId != member.email) {
                      return _MemberLoading(
                        title: 'Cinema Archive',
                        auth: auth,
                      );
                    }
                    // extra는 직접 접근하면 없을 수 있어 id가 같을 때만 쓴다.
                    final extra = state.extra;
                    return ChangeNotifierProvider<FavoriteDetailViewModel>(
                      // 계정이나 세션이 바뀌면 이전 사용자의 ViewModel을 버리고 새로 만든다.
                      key: ValueKey('${member.email}:${guard.generation}'),
                      create: (context) => FavoriteDetailViewModel(
                        movieId: id,
                        favoriteApi: context.read<FavoriteApiService>(),
                        sessionGuard: guard,
                        accountId: member.email,
                        auth: auth,
                      ),
                      child: MovieDetailLoader(
                        movieId: id,
                        initialMovie: extra is TmdbMovieDto && extra.id == id
                            ? extra
                            : null,
                      ),
                    );
                  },
                ),
              ],
            ),
            GoRoute(
              path: '/my',
              builder: (context, state) => const MyPageScreen(),
              routes: [
                GoRoute(
                  // 최종 경로: /my/ratings
                  path: 'ratings',
                  // root Navigator 위에 표시해 하단 NavigationBar를 가린다.
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) =>
                      ChangeNotifierProvider<MyRatingsViewModel>(
                        create: (context) => MyRatingsViewModel(
                          context.read<RatingApiService>(),
                          context.read<TmdbMovieService>(),
                          context.read<AuthViewModel>(),
                          context.read<SessionRatingsStore>(),
                        )..load(),
                        child: const MyRatingsScreen(),
                      ),
                ),
                GoRoute(
                  // 최종 경로: /my/about
                  path: 'about',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) =>
                      ChangeNotifierProvider<AboutViewModel>(
                        create: (_) => AboutViewModel(AppInfoService())..load(),
                        child: const AboutScreen(),
                      ),
                ),
                GoRoute(
                  // 최종 경로: /my/favorites
                  path: 'favorites',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) {
                    final auth = context.watch<AuthViewModel>();
                    final member = auth.member;
                    final guard = context.read<SessionGuard>();
                    if (member == null || guard.accountId != member.email) {
                      return _MemberLoading(title: '내 즐겨찾기', auth: auth);
                    }
                    // 즐겨찾기 API에는 memberId를 보내지 않고 JWT로 구분한다.
                    // email은 화면 쪽 세션 구분(ValueKey)에만 쓴다.
                    return ChangeNotifierProvider<FavoritesViewModel>(
                      key: ValueKey('${member.email}:${guard.generation}'),
                      create: (context) => FavoritesViewModel(
                        favoriteApi: context.read<FavoriteApiService>(),
                        tmdbApi: context.read<TmdbMovieService>(),
                        sessionGuard: guard,
                        accountId: member.email,
                        auth: auth,
                      ),
                      child: FavoritesScreen(
                        onOpenMovie: (movie) async {
                          await context.push(
                            '/movies/${movie.id}',
                            extra: movie,
                          );
                        },
                      ),
                    );
                  },
                ),
                GoRoute(
                  // 최종 경로: /my/profile/edit
                  path: 'profile/edit',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) {
                    final auth = context.watch<AuthViewModel>();
                    if (auth.member == null) {
                      return _MemberLoading(title: '프로필 수정', auth: auth);
                    }
                    return ChangeNotifierProvider<EditProfileViewModel>(
                      create: (context) => EditProfileViewModel(
                        context.read<MemberApiService>(),
                        auth,
                      ),
                      child: const EditProfileScreen(),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static int indexFromLocation(String path) {
    if (path.startsWith('/movies')) return 1;
    if (path.startsWith('/my')) return 2;

    return 0;
  }
}

// 내 정보(member)를 아직 못 불러왔거나 세션 연결 전이면 로딩·재시도를 보여준다.
class _MemberLoading extends StatelessWidget {
  const _MemberLoading({required this.title, required this.auth});

  final String title;
  final AuthViewModel auth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: title,
        centerTitle: true,
        onBack: () => Navigator.maybePop(context),
      ),
      body: auth.memberStatus == MemberLoadStatus.error
          ? Center(
              child: MovieLogButton(
                label: '다시 시도',
                onPressed: () => auth.loadMember(force: true),
              ),
            )
          : const MovieListLoading(),
    );
  }
}
