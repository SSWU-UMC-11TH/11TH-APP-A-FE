import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/about_view_model.dart';
import '../widgets/common_app_bar.dart';

/// 마이페이지의 자식 화면 "앱 정보" (/my/about, 10주차).
///
/// 앱 이름, package_info_plus로 읽은 버전, TMDB 출처 문구와 로고, 라이선스 진입점을 보여 준다.
/// root Navigator 위에 열리므로 하단 NavigationBar가 없다.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String routePath = '/my/about';

  /// TMDB FAQ가 요구하는 출처 문구. 워크북 문구를 그대로 쓴다.
  static const String tmdbNotice =
      'This product uses the TMDB API but is not endorsed or certified by TMDB.';

  @override
  Widget build(BuildContext context) {
    final String versionLabel = context.watch<AboutViewModel>().versionLabel;

    return Scaffold(
      appBar: CommonAppBar(
        title: '앱 정보',
        centerTitle: true,
        onBack: () => context.pop(),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          children: <Widget>[
            const SizedBox(height: 24),
            Center(
              child: Image.asset('assets/logos/movielog_logo.png', width: 84),
            ),
            const SizedBox(height: 24),
            const Text(
              'MovieLog',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              '버전 $versionLabel',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall,
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.fieldBorder),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '영화 정보 · TMDB',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 공식 로고의 색·비율은 그대로 두고, MovieLog 로고(84×84)보다 작게 보이도록 폭만 정한다.
                  Image.asset(
                    'assets/logos/tmdb_logo.png',
                    width: 120,
                    semanticLabel: 'TMDB 로고',
                  ),
                  const SizedBox(height: 16),
                  const Text(tmdbNotice, style: AppTextStyles.bodyMedium),
                  const SizedBox(height: 10),
                  const SelectableText(
                    'https://www.themoviedb.org',
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text('오픈소스 라이선스', style: AppTextStyles.titleMedium),
            const SizedBox(height: 12),
            const Text(
              'Manrope (SIL OFL 1.1) · Material Symbols (Apache 2.0)',
              style: AppTextStyles.bodyMedium,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'MovieLog',
                  applicationVersion: versionLabel,
                ),
                child: const Text('Flutter/패키지 라이선스 보기'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
