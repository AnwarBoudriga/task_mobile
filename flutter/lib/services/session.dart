import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the login token on the device (SharedPreferences).
/// For stricter storage use flutter_secure_storage (Keychain / Keystore) instead.
class Session {
  static const _key = 'auth_token';
  static String? token;

  static Future<void> load() async => token = (await SharedPreferences.getInstance()).getString(_key);

  static Future<void> save(String value) async {
    token = value;
    await (await SharedPreferences.getInstance()).setString(_key, value);
  }

  static Future<void> clear() async {
    token = null;
    await (await SharedPreferences.getInstance()).remove(_key);
  }
}
