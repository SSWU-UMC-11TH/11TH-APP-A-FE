import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/about_view_model.dart';
import '../widgets/common_app_bar.dart';

// 마이페이지의 자식 화면. root Navigator 위에 열려 하단 NavigationBar가 없다.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const routePath = '/my/about';

  @override
  Widget build(BuildContext context) {
    final versionLabel = context.watch<AboutViewModel>().versionLabel;

    return Scaffold(
      appBar: CommonAppBar(
        title: '앱 정보',
        centerTitle: true,
        onBack: () => Navigator.maybePop(context),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Center(
              child: Image.asset(
                'assets/logos/movielog_logo.png',
                width: 84,
                semanticLabel: 'MovieLog 로고',
              ),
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
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: 32),
            // TMDB가 MovieLog를 보증하는 것처럼 보이지 않도록 출처만 밝힌다.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '영화 정보 · TMDB',
                    style: AppTextStyles.titleSmall.copyWith(
                      color: AppColors.violet,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 공식 로고는 색상·비율·방향을 바꾸지 않고, MovieLog 로고보다 작게 둔다.
                  Image.asset(
                    'assets/logos/tmdb_logo.png',
                    width: 120,
                    semanticLabel: 'TMDB 로고',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'This product uses the TMDB API but is not endorsed or certified by TMDB.',
                    style: AppTextStyles.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  const SelectableText(
                    'https://www.themoviedb.org',
                    style: AppTextStyles.labelMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text(
              '오픈소스 라이선스',
              style: AppTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Manrope · Material Symbols',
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
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.violet,
                  padding: EdgeInsets.zero,
                  textStyle: AppTextStyles.labelLarge,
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
