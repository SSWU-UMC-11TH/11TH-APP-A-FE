class LoginRequest {
  const LoginRequest({required this.email, required this.password});

  final String email;
  final String password;

  // 비밀번호는 입력한 문자 그대로 보내고 어디에도 저장하지 않는다.
  Map<String, dynamic> toJson() => {
    'email': email.trim(),
    'password': password,
  };
}

// v7 로그인 result에는 memberId가 없다. JWT payload에서 추정하지 않는다.
class LoginResult {
  const LoginResult({required this.nickname, required this.accessToken});

  final String nickname;
  final String accessToken;

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      nickname: json['nickname'] as String,
      accessToken: json['accessToken'] as String,
    );
  }
}
