import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movielog/screens/splash_screen.dart';

void main() {
  testWidgets('세션 확인 중에는 로고, 제목, 설명과 인디케이터가 표시된다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.bySemanticsLabel('MovieLog 로고'), findsOneWidget);
    expect(find.text('영화의 순간을\n기록하세요'), findsOneWidget);
    expect(find.text('보고 싶은 영화부터 나만의 평점까지\n한곳에서 관리해요'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('다시 시도'), findsNothing);
  });

  testWidgets('세션 확인에 실패하면 안내 문구와 다시 시도 버튼이 표시된다', (
    WidgetTester tester,
  ) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          message: '로그인 상태를 확인하지 못했어요.',
          onRetry: () => retried = true,
        ),
      ),
    );

    expect(find.text('로그인 상태를 확인하지 못했어요.'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    expect(retried, isTrue);
  });
}
