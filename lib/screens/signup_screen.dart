import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/create_member_request.dart';
import '../view_models/learning_member_session.dart';
import '../view_models/signup_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/labeled_text_field.dart';
import '../widgets/movielog_button.dart';
import '../widgets/signup_header.dart';
import '../widgets/terms_checkbox.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  // 서버 규칙: 소문자·대문자·숫자·!@#$%^&* 중 특수문자를 각각 하나 이상 포함한다.
  static final _passwordRules = [
    RegExp('[a-z]'),
    RegExp('[A-Z]'),
    RegExp('[0-9]'),
    RegExp(r'[!@#$%^&*]'),
  ];

  final _formKey = GlobalKey<FormState>();

  final _nicknameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  bool _agreedToTerms = false;

  @override
  void dispose() {
    _nicknameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  String? _validateNickname(String? value) {
    final nickname = value?.trim() ?? '';

    if (nickname.isEmpty) {
      return '닉네임을 입력해주세요.';
    }

    if (nickname.length < 2 || nickname.length > 12) {
      return '닉네임은 2~12자여야 합니다.';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return '이메일을 입력해주세요.';
    }

    if (!_emailPattern.hasMatch(email)) {
      return '올바른 이메일 형식이 아닙니다.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';

    if (password.isEmpty) {
      return '비밀번호를 입력해주세요.';
    }

    if (password.length < 8 ||
        !_passwordRules.every((rule) => rule.hasMatch(password))) {
      return '대문자·소문자·숫자·특수문자(!@#\$%^&*)를 포함해 8자 이상 입력해주세요.';
    }

    return null;
  }

  Future<void> _submit() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;
    FocusScope.of(context).unfocus();

    final viewModel = context.read<SignUpViewModel>();
    final session = context.read<LearningMemberSession>();
    final messenger = ScaffoldMessenger.of(context);

    // 비밀번호는 요청 body로만 보내고 로그나 저장소에 남기지 않는다.
    await viewModel.submit(
      CreateMemberRequest(
        email: _emailController.text,
        password: _passwordController.text,
        nickname: _nicknameController.text,
      ),
    );
    if (!mounted) return;

    final memberId = viewModel.createdMemberId;
    if (viewModel.submitStatus == SubmitStatus.success && memberId != null) {
      session.setMemberId(memberId);
      messenger.showSnackBar(
        SnackBar(content: Text('회원가입이 완료되었습니다. (memberId $memberId)')),
      );
      // 가입 후에는 회원가입 화면으로 돌아오지 않도록 go로 이동
      context.go('/movies');
      return;
    }
    final message = viewModel.snackbarMessage;
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SignUpViewModel>();
    final nicknameValid = _validateNickname(_nicknameController.text) == null;
    final emailValid = _validateEmail(_emailController.text) == null;

    // 형식 검증과 서버 중복 확인을 모두 통과하고 제출 중이 아니어야 가입할 수 있다.
    final canSubmit =
        nicknameValid &&
        emailValid &&
        viewModel.nicknameCheckStatus == CheckStatus.available &&
        viewModel.emailCheckStatus == CheckStatus.available &&
        _validatePassword(_passwordController.text) == null &&
        _agreedToTerms &&
        !viewModel.isSubmitting;

    // 제출 중에는 화면을 벗어날 수 없고, 끝나면(성공·실패) 다시 뒤로 갈 수 있다.
    return PopScope(
      canPop: !viewModel.isSubmitting,
      child: Scaffold(
        appBar: CommonAppBar(
          title: '회원가입',
          onBack: () => Navigator.maybePop(context),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 32,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 24),
                            const SignUpHeader(),
                            const SizedBox(height: 32),
                            LabeledTextField(
                              label: '닉네임',
                              hintText: '닉네임을 입력해주세요',
                              controller: _nicknameController,
                              validator: _validateNickname,
                              textInputAction: TextInputAction.next,
                              errorText: viewModel.nicknameErrorText,
                              helperText:
                                  viewModel.nicknameCheckStatus ==
                                      CheckStatus.available
                                  ? '사용할 수 있는 닉네임입니다.'
                                  : null,
                              onChanged: viewModel.onNicknameChanged,
                              onFieldSubmitted: (_) =>
                                  _emailFocusNode.requestFocus(),
                              trailing: MovieLogButton(
                                label: '중복 확인',
                                isLoading:
                                    viewModel.nicknameCheckStatus ==
                                    CheckStatus.checking,
                                onPressed:
                                    nicknameValid && viewModel.canCheckNickname
                                    ? () => viewModel.checkNickname(
                                        _nicknameController.text,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 16),
                            LabeledTextField(
                              label: '이메일',
                              hintText: '이메일 주소를 입력해주세요',
                              controller: _emailController,
                              focusNode: _emailFocusNode,
                              validator: _validateEmail,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              errorText: viewModel.emailErrorText,
                              helperText:
                                  viewModel.emailCheckStatus ==
                                      CheckStatus.available
                                  ? '사용할 수 있는 이메일입니다.'
                                  : null,
                              onChanged: viewModel.onEmailChanged,
                              onFieldSubmitted: (_) =>
                                  _passwordFocusNode.requestFocus(),
                              trailing: MovieLogButton(
                                label: '중복 확인',
                                isLoading:
                                    viewModel.emailCheckStatus ==
                                    CheckStatus.checking,
                                onPressed: emailValid && viewModel.canCheckEmail
                                    ? () => viewModel.checkEmail(
                                        _emailController.text,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 16),
                            LabeledTextField(
                              label: '비밀번호',
                              hintText: '비밀번호를 입력해주세요',
                              controller: _passwordController,
                              focusNode: _passwordFocusNode,
                              validator: _validatePassword,
                              obscureText: true,
                              textInputAction: TextInputAction.done,
                              // 로컬 검증을 통과해도 서버가 거부한 값이면 계속 에러로 보인다.
                              errorText: viewModel.passwordErrorText,
                              onChanged: (_) {
                                viewModel.onPasswordChanged();
                                setState(() {});
                              },
                              onFieldSubmitted: (_) =>
                                  _passwordFocusNode.unfocus(),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 24),
                            TermsCheckbox(
                              value: _agreedToTerms,
                              onChanged: (value) {
                                setState(() {
                                  _agreedToTerms = value;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            // Form 하단 제출 버튼은 부모 최대 너비를 모두 쓴다.
                            MovieLogButton(
                              label: '가입하기',
                              width: double.infinity,
                              isLoading: viewModel.isSubmitting,
                              onPressed: canSubmit ? _submit : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
