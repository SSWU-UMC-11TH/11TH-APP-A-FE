import 'package:shared_preferences/shared_preferences.dart';

// '이메일 저장'을 켰을 때 이메일만 평문 저장소에 둔다.
// 비밀번호와 토큰은 절대 여기에 저장하지 않는다(토큰은 secure storage).
class SavedEmailPreference {
  SavedEmailPreference({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _savedEmailKey = 'movielog.saved_email';

  final SharedPreferencesAsync _preferences;

  Future<String?> read() => _preferences.getString(_savedEmailKey);

  Future<void> save(String email) {
    return _preferences.setString(_savedEmailKey, email.trim());
  }

  Future<void> clear() => _preferences.remove(_savedEmailKey);
}
