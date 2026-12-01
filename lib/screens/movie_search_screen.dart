import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_grid.dart';
import '../widgets/movie_list_error.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movie_page_footer.dart';

// 영화 목록과 별도의 PagedMoviesViewModel을 쓰며, root Navigator 위라 하단 탭이 없다.
class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key});

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  static const _debounceDuration = Duration(milliseconds: 500);

  final _controller = TextEditingController();
  Timer? _debounce;
  String? _inputError;

  @override
  void dispose() {
    // 화면을 벗어난 뒤 대기 중이던 검색이 실행되지 않게 한다.
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  // 빈 검색어는 서버에 보내지 않고, 새 검색은 page 1부터 시작한다.
  void _submitSearch(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      setState(() => _inputError = '검색어를 입력해 주세요.');
      return;
    }
    final viewModel = context.read<PagedMoviesViewModel>();
    setState(() => _inputError = null);
    // 같은 검색어로 이미 결과가 있으면 다시 요청하지 않는다.
    if (query == viewModel.query && viewModel.phase == LoadPhase.ready) return;
    viewModel.loadInitial(query: query);
  }

  // Challenge: 입력이 500ms 멈추면 마지막 검색어로 한 번만 요청한다.
  void _onChanged(String value) {
    _debounce?.cancel();
    if (_inputError != null) setState(() => _inputError = null);
    _debounce = Timer(_debounceDuration, () {
      if (!mounted || value.trim().isEmpty) return;
      _submitSearch(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '영화 검색',
        centerTitle: true,
        onBack: () => Navigator.maybePop(context),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onChanged,
                onSubmitted: _submitSearch,
                decoration: InputDecoration(
                  hintText: '영화 제목을 검색해 보세요',
                  errorText: _inputError,
                  filled: true,
                  fillColor: AppColors.surfaceLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  suffixIcon: IconButton(
                    onPressed: () => _submitSearch(_controller.text),
                    icon: const Icon(Icons.search, color: AppColors.violet),
                    tooltip: '검색',
                  ),
                ),
              ),
            ),
            Expanded(
              child: Consumer<PagedMoviesViewModel>(
                builder: (context, vm, _) {
                  return switch (vm.phase) {
                    // 처음 진입한 상태와 결과 없음을 구분한다.
                    LoadPhase.idle => const _SearchMessage(
                      icon: Icons.search,
                      message: '보고 싶은 영화를 검색해 보세요.',
                    ),
                    LoadPhase.loading => const MovieListLoading(),
                    LoadPhase.error => MovieListError(
                      message: vm.errorMessage,
                      onRetry: () => vm.loadInitial(query: vm.query),
                    ),
                    LoadPhase.empty => _SearchMessage(
                      icon: Icons.movie_filter_outlined,
                      message: "'${vm.query}' 검색 결과가 없습니다.",
                    ),
                    LoadPhase.ready => MovieGrid(
                      movies: vm.movies,
                      footer: MoviePageFooter(vm: vm),
                    ),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchMessage extends StatelessWidget {
  const _SearchMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.gray),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(letterSpacing: 0),
            ),
          ],
        ),
      ),
    );
  }
}
