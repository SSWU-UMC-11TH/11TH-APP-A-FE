import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../data/services/rating_api_service.dart';
import '../theme/app_colors.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/movie_detail_view_model.dart';
import '../widgets/favorite_button.dart';
import '../widgets/movie_share_sheet.dart';
import '../widgets/movie_summary.dart';
import '../widgets/rating_dialog.dart';
import '../widgets/tmdb_poster_image.dart';

/// 영화 상세 화면.
///
/// 보여줄 영화와 평점 등록 상태는 [MovieDetailViewModel]이 갖는다.
/// 영화는 [MovieDetailLoader]가 extra 또는 TMDB 재조회로 준비해 둔다.
///
/// 8주차부터 평점 Dialog의 별점·코멘트를 MovieLog v7 POST(토큰 기반)로 저장한다.
/// 이 화면은 등록만 하고, 수정·삭제는 마이페이지 "내가 등록한 평점"에서 한다.
///
/// 9주차: 3주차의 mock 즐겨찾기 버튼을 지우고, 제목 오른쪽 [FavoriteButton]이
/// [FavoriteDetailViewModel]로 서버(`/v8/favorites/{movieId}`) 값을 보여 준다.
/// Challenge: 아직 즐겨찾기하지 않은 영화는 평점 Dialog의 "즐겨찾기에도 추가"로
/// `POST /v8/movie-records`에 평점과 즐겨찾기를 한 번에 저장한다.
class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  @override
  void initState() {
    super.initState();
    // build에서 조회하지 않고, 화면이 처음 만들어질 때 서버의 즐겨찾기 여부를 한 번 조회한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoriteDetailViewModel>().load();
    });
  }

  Future<void> _openRatingDialog() async {
    final MovieDetailViewModel viewModel = context.read<MovieDetailViewModel>();
    final FavoriteDetailViewModel favorite = context
        .read<FavoriteDetailViewModel>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    // 서버에서 "아직 즐겨찾기하지 않음"을 확인했을 때만 체크박스를 보여 주고 통합 저장을 쓴다.
    // 이미 즐겨찾기했거나 여부를 모르면 기존 평점 등록 API(POST /v8/ratings)로 평점만 저장한다.
    final bool useMovieRecord =
        favorite.hasLoadedStatus &&
        !favorite.isFavorite &&
        viewModel.movieRecordService != null;

    final bool? saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // 저장 중 바깥 탭으로 닫히는 것도 막는다.
      builder: (_) => RatingDialog(
        showAddToFavorite: useMovieRecord,
        // movieId는 ViewModel이 가진 TMDB 영화 id이므로 콜백 밖으로 따로 넘기지 않는다.
        onSubmit: (int score, String? comment, bool addToFavorites) async {
          await viewModel.saveRating(
            score: score,
            comment: comment,
            useMovieRecord: useMovieRecord,
            addToFavorites: addToFavorites,
          );
          if (viewModel.submitStatus != SubmitStatus.success) {
            // 400·네트워크는 Dialog를 열어 두고, 409·회원 없음·만료는 닫고 Snackbar로 안내한다.
            throw RatingWriteException(
              viewModel.submitMessage ?? '저장에 실패했습니다.',
              code: viewModel.submitCode,
              closeDialog: viewModel.submitClosesDialog,
            );
          }
        },
      ),
    );

    // 저장 요청과 Snackbar 표시는 다른 비동기 경계이므로 mounted를 다시 확인한다.
    if (!mounted) return;
    if (saved == true) {
      messenger.showSnackBar(const SnackBar(content: Text('평점을 저장했습니다.')));
      // 통합 저장이면 북마크를 서버 값으로 다시 맞춘다.
      if (useMovieRecord) favorite.syncFromServer();
      return;
    }
    // 저장에 실패해 닫혔거나, 실패한 뒤 취소로 닫았다면 실패 이유를 알린다.
    if (viewModel.submitStatus == SubmitStatus.error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '평점을 저장하지 못했습니다. ${viewModel.submitMessage ?? ''}'.trim(),
          ),
        ),
      );
      if (viewModel.submitCode == 'FAVORITE409_1') favorite.syncFromServer();
    }
  }

  Future<void> _openShareSheet(TmdbMovieDto movie) async {
    final String? selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return MovieShareSheet(movieTitle: movie.title);
      },
    );

    if (selected == null || !mounted) return;

    // BottomSheet가 닫힌 뒤에 Snackbar를 띄워야 가려지지 않는다.
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$selected을(를) 실행했어요.')));
  }

  @override
  Widget build(BuildContext context) {
    final MovieDetailViewModel viewModel = context
        .watch<MovieDetailViewModel>();
    final TmdbMovieDto movie = viewModel.movie;
    final int? myScore = viewModel.myScore;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        centerTitle: true,
        leading: IconButton(
          // 상세 화면을 닫고 이전 화면으로 돌아간다.
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text(
          'Cinema Archive',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: () => _openShareSheet(movie),
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 16 / 10,
            // 가로 이미지(backdrop)가 없으면 포스터를, 둘 다 없으면 placeholder를 보여준다.
            child: TmdbPosterImage(
              posterPath: movie.backdropPath ?? movie.posterPath,
              size: 'w780',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // 제목·정보 오른쪽에 북마크(즐겨찾기) 버튼을 둔다.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: MovieSummary(
                        movie: movie,
                        myRating: myScore?.toDouble(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const FavoriteButton(),
                  ],
                ),
                const SizedBox(height: 28),
                Text('시놉시스', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                if (movie.overview.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        '줄거리 정보가 없어요.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  Text(
                    movie.overview,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _MovieDetailActionBar(
        // 보호 Route라 이 화면에 왔다면 이미 로그인 상태다.
        onRatingTap: _openRatingDialog,
      ),
    );
  }
}

/// 상세 화면 하단에 고정되는 평점 남기기 버튼.
///
/// 9주차: 즐겨찾기 버튼은 제목 옆 북마크로 옮겼으므로 평점 버튼이 전체 너비를 쓴다.
class _MovieDetailActionBar extends StatelessWidget {
  const _MovieDetailActionBar({required this.onRatingTap});

  final VoidCallback onRatingTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: onRatingTap,
            icon: const Icon(Icons.rate_review_outlined, size: 20),
            label: const Text('평점 남기기'),
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
