import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_text_styles.dart';
import '../widgets/common_app_bar.dart';
import 'profile_screen.dart';

// 1주차에 만든 프로필 화면의 본문(ProfileBody)을 마이페이지 탭에서 재사용한다.
class MyPageScreen extends StatelessWidget {
  const MyPageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CommonAppBar(title: '내 프로필'),
      body: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 16),
        child: ProfileBody(
          footer: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('내가 등록한 평점', style: AppTextStyles.bodyLarge),
            trailing: const Icon(Icons.chevron_right),
            // push로 열어야 뒤로 가기 시 마이페이지로 돌아온다.
            onTap: () => context.push('/my/ratings'),
          ),
        ),
      ),
    );
  }
}
