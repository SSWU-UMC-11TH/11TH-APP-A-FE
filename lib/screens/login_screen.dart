import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/services/saved_email_preference.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/labeled_text_field.dart';
import '../widgets/movielog_button.dart';
import '../widgets/terms_checkbox.dart';

// 로그인 성공 후 화면 이동은 직접 하지 않는다. signedIn이 되면 Router가 /home으로 보낸다.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _savedEmail = SavedEmailPreference();
  late final AuthViewModel _auth;
  bool _saveEmail = false;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthViewModel>();
    _auth.addListener(_showSessionExpired);
    // 이미 만료된 상태로 화면이 처음 열리는 경우도 한 번 확인한다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSessionExpired());
    _restoreSavedEmail();
  }

  Future<void> _restoreSavedEmail() async {
    try {
      final email = await _savedEmail.read();
      if (!mounted || email == null || email.isEmpty) return;
      setState(() {
        _emailController.text = email;
        _saveEmail = true;
      });
    } catch (_) {
      // 저장된 이메일을 못 읽어도 로그인은 계속할 수 있다.
    }
  }

  void _showSessionExpired() {
    if (!mounted || !_auth.sessionExpired) return;
    // 같은 안내가 반복되지 않도록 먼저 끈다.
    _auth.consumeSessionExpired();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('로그인이 만료됐어요. 다시 로그인해 주세요.')));
  }

  @override
  void dispose() {
    _auth.removeListener(_showSessionExpired);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    try {
      _saveEmail ? await _savedEmail.save(email) : await _savedEmail.clear();
    } catch (_) {
      // 이메일 저장 실패가 로그인을 막지 않는다.
    }
    await _auth.login(email, _passwordController.text);
  }

  String? _validateEmail(String? value) {
    return (value?.trim().isEmpty ?? true) ? '이메일을 입력해 주세요.' : null;
  }

  String? _validatePassword(String? value) {
    return (value?.isEmpty ?? true) ? '비밀번호를 입력해 주세요.' : null;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final loading = auth.status == AuthStatus.authenticating;
    final enabled = !loading && !auth.storageCleanupInProgress;
    final message = auth.message;

    return Scaffold(
      appBar: const CommonAppBar(title: '로그인', centerTitle: true),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 32),
                SvgPicture.asset(
                  'assets/logos/movielog_logo.svg',
                  width: 72,
                  height: 72,
                  semanticsLabel: 'MovieLog 로고',
                ),
                const SizedBox(height: 16),
                const Text(
                  'MovieLog에 로그인',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.titleMedium,
                ),
                const SizedBox(height: 40),
                AbsorbPointer(
                  absorbing: !enabled,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LabeledTextField(
                        label: '이메일',
                        hintText: '이메일 주소를 입력해주세요',
                        controller: _emailController,
                        validator: _validateEmail,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 16),
                      LabeledTextField(
                        label: '비밀번호',
                        hintText: '비밀번호를 입력해주세요',
                        controller: _passwordController,
                        validator: _validatePassword,
                        obscureText: true,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 16),
                      TermsCheckbox(
                        label: '이메일 저장',
                        value: _saveEmail,
                        onChanged: (value) =>
                            setState(() => _saveEmail = value),
                      ),
                    ],
                  ),
                ),
                // 로그인 실패(AUTH401_1)·요청 실패·저장 실패 문구를 Form 아래에 보여준다.
                if (message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                MovieLogButton(
                  label: '로그인',
                  width: double.infinity,
                  isLoading: loading,
                  onPressed: enabled ? _submit : null,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: enabled ? () => context.push('/signup') : null,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.violet,
                    textStyle: AppTextStyles.labelLarge,
                  ),
                  child: const Text('회원가입'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
