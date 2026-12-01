import 'package:flutter/material.dart';

import '../widgets/common_app_bar.dart';
import '../widgets/edit_profile_button.dart';
import '../widgets/favorite_genres.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_stats.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: CommonAppBar(title: '내 프로필'),
      body: SafeArea(
        minimum: EdgeInsets.symmetric(horizontal: 16),
        child: ProfileBody(),
      ),
    );
  }
}

class ProfileBody extends StatelessWidget {
  const ProfileBody({
    super.key,
    this.header = const ProfileHeader(),
    this.onEditProfile,
    this.footer,
  });

  // 마이페이지는 GET me로 받은 닉네임·가입일을 담은 헤더를 넘긴다.
  final Widget header;
  final VoidCallback? onEditProfile;
  // 마이페이지처럼 본문 아래에 메뉴를 덧붙일 때 사용한다.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 24),
          Center(child: EditProfileButton(onPressed: onEditProfile)),
          const SizedBox(height: 32),
          // 사진·통계·장르는 기존 디자인 예시이며 v7 GET me 응답에는 없다.
          const ProfileStats(),
          const SizedBox(height: 32),
          const FavoriteGenres(),
          if (footer != null) ...[const SizedBox(height: 24), footer!],
        ],
      ),
    );
  }
}
