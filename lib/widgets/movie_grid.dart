import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models/tmdb_movie_dto.dart';
import 'movie_card.dart';

class MovieGrid extends StatelessWidget {
  const MovieGrid({
    super.key,
    required this.movies,
    this.genreNameById = const {},
    this.footer,
  });

  final List<TmdbMovieDto> movies;
  final Map<int, String> genreNameById;
  // 카드 목록 아래에 붙일 위젯(예: 더 보기 버튼)
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const horizontalPadding = 16.0;
        const crossAxisSpacing = 12.0;
        // 포스터(3:4)와 글자 영역의 높이를 더해 카드 높이를 정한다.
        final cardWidth =
            (constraints.maxWidth - horizontalPadding * 2 - crossAxisSpacing) /
            2;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: horizontalPadding,
              ),
              sliver: SliverGrid.builder(
                itemCount: movies.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: crossAxisSpacing,
                  mainAxisSpacing: 16,
                  mainAxisExtent: cardWidth * 4 / 3 + 68,
                ),
                itemBuilder: (context, index) {
                  final movie = movies[index];
                  // 대표 장르로 첫 번째 genre_id의 이름을 보여준다.
                  final firstGenreId = movie.genreIds.firstOrNull;
                  return MovieCard(
                    movie: movie,
                    genreName: genreNameById[firstGenreId],
                    // 배열 index가 아니라 TMDB id로 이동해야 평점·즐겨찾기 movieId로 쓸 수 있다.
                    onTap: () =>
                        context.push('/movies/${movie.id}', extra: movie),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(child: footer ?? const SizedBox(height: 16)),
          ],
        );
      },
    );
  }
}
