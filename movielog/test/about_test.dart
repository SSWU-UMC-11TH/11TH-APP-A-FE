import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:movielog/data/services/app_info_service.dart';
import 'package:movielog/screens/about_screen.dart';
import 'package:movielog/screens/profile_screen.dart';
import 'package:movielog/view_models/about_view_model.dart';
import 'package:movielog/widgets/movielog_button.dart';

import 'support/fake_movie_log_services.dart';
import 'support/fake_tmdb_movie_service.dart';

class _FakeAppInfoService implements AppInfoService {
  _FakeAppInfoService(this._result);

  final Future<String> Function() _result;

  @override
  Future<String> getVersionLabel() => _result();
}

void main() {
  group('AboutViewModel', () {
    test('처음에는 확인 중 문구이고, 읽으면 "버전 이름 (빌드 번호)"를 보여 준다', () async {
      final AboutViewModel viewModel = AboutViewModel(
        _FakeAppInfoService(() async => '1.0.0 (1)'),
      );
      expect(viewModel.versionLabel, AboutViewModel.loadingLabel);

      int notified = 0;
      viewModel.addListener(() => notified++);
      await viewModel.load();

      expect(viewModel.versionLabel, '1.0.0 (1)');
      expect(notified, 1);
    });

    test('읽기에 실패하면 화면 전체가 아니라 문구만 "확인할 수 없음"으로 바꾼다', () async {
      final AboutViewModel viewModel = AboutViewModel(
        _FakeAppInfoService(() async => throw Exception('plugin')),
      );
      await viewModel.load();

      expect(viewModel.versionLabel, AboutViewModel.failedLabel);
    });

    test('읽는 중에 화면을 벗어나(dispose) 늦게 도착한 결과는 반영하지 않는다', () async {
      final Completer<String> completer = Completer<String>();
      final AboutViewModel viewModel = AboutViewModel(
        _FakeAppInfoService(() => completer.future),
      );
      final Future<void> loading = viewModel.load();
      viewModel.dispose();
      completer.complete('1.0.0 (1)');

      // dispose 뒤 notifyListeners를 부르면 FlutterError가 난다.
      await expectLater(loading, completes);
      expect(viewModel.versionLabel, AboutViewModel.loadingLabel);
    });
  });

  group('앱 정보 화면', () {
    late FakeMovieLogBackend backend;

    setUp(() {
      backend = FakeMovieLogBackend(initialToken: null);
      PackageInfo.setMockInitialValues(
        appName: 'MovieLog',
        packageName: 'com.makeus.movielog.app',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '',
      );
    });

    testWidgets('마이페이지 ⓘ로 /my/about에 가서 버전·TMDB 출처를 보고, 뒤로가기로 돌아온다', (
      tester,
    ) async {
      await pumpMovieLogApp(tester, backend, FakeTmdbMovieService());
      await tester.enterText(find.byType(TextFormField).at(0), 'movie@umc.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'Umc1234!');
      final Finder loginButton = find.widgetWithText(MovieLogButton, '로그인');
      await tester.ensureVisible(loginButton);
      await tester.tap(loginButton);
      await tester.pumpAndSettle();

      routerOf(tester).go('/my');
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      await tester.tap(find.byTooltip('앱 정보'));
      await tester.pumpAndSettle();

      expect(routerOf(tester).state.uri.path, AboutScreen.routePath);
      expect(find.byType(AboutScreen), findsOneWidget);
      // 자식 화면이므로 하단 NavigationBar가 보이지 않는다.
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('앱 정보'), findsOneWidget);
      expect(find.text('MovieLog'), findsOneWidget);
      expect(find.text('버전 1.0.0 (1)'), findsOneWidget);
      expect(find.text(AboutScreen.tmdbNotice), findsOneWidget);
      expect(find.bySemanticsLabel('TMDB 로고'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(routerOf(tester).state.uri.path, '/my');
      expect(find.byType(ProfileScreen), findsOneWidget);
    });
  });
}
