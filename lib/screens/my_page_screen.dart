import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/movie_formatters.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movielog_button.dart';
import '../widgets/profile_header.dart';
import 'about_screen.dart';
import 'profile_screen.dart';

// 1주차에 만든 프로필 본문(ProfileBody)을 재사용하고, 닉네임·가입일은 GET me 결과로 채운다.
class MyPageScreen extends StatelessWidget {
  const MyPageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 프로필 수정 뒤 member가 바뀌면 다시 그려지도록 watch로 구독한다.
    final auth = context.watch<AuthViewModel>();
    final member = auth.member;

    return Scaffold(
      appBar: CommonAppBar(
        title: '내 프로필',
        actions: [
          // 앱 정보(TMDB 출처) 진입점. 로그아웃 버튼 왼쪽에 둔다.
          IconButton(
            tooltip: '앱 정보',
            color: AppColors.violet,
            icon: const Icon(Icons.info_outline),
            onPressed: () => context.push(AboutScreen.routePath),
          ),
          TextButton(
            // 직접 로그아웃은 signedOut만 만들고, 이동은 Router가 /login으로 한다.
            onPressed: auth.storageCleanupInProgress ? null : auth.logout,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.violet,
              textStyle: AppTextStyles.labelLarge,
            ),
            child: const Text('로그아웃'),
          ),
        ],
      ),
      body: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 16),
        child: switch ((member, auth.memberStatus)) {
          (null, MemberLoadStatus.error) => _MemberLoadError(
            onRetry: () => auth.loadMember(force: true),
          ),
          (null, _) => const MovieListLoading(),
          (final member?, _) => ProfileBody(
            header: ProfileHeader(
              nickname: member.nickname,
              subtitle: '${formatDate(member.createdAt)} 가입',
            ),
            onEditProfile: () => context.push('/my/profile/edit'),
            footer: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('내가 등록한 평점', style: AppTextStyles.bodyLarge),
                  trailing: const Icon(Icons.chevron_right),
                  // push로 열어야 뒤로 가기 시 마이페이지로 돌아온다.
                  onTap: () => context.push('/my/ratings'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('내 즐겨찾기', style: AppTextStyles.bodyLarge),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/my/favorites'),
                ),
              ],
            ),
          ),
        },
      ),
    );
  }
}

class _MemberLoadError extends StatelessWidget {
  const _MemberLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: AppColors.error),
          const SizedBox(height: 12),
          Text(
            '내 정보를 불러오지 못했어요.',
            style: AppTextStyles.bodyLarge.copyWith(letterSpacing: 0),
          ),
          const SizedBox(height: 16),
          // 화면 크기와 관계없이 같은 크기를 쓰는 고정 너비 버튼
          MovieLogButton(label: '다시 시도', width: 120, onPressed: onRetry),
        ],
      ),
    );
  }
}
