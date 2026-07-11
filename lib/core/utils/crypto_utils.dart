import 'dart:convert';

class CryptoUtils {
  static const String _key = 'AstroCareSecureKey_2026';

  static String encrypt(String input) {
    final List<int> bytes = utf8.encode(input);
    final List<int> keyBytes = utf8.encode(_key);
    final List<int> encrypted = [];
    for (int i = 0; i < bytes.length; i++) {
      encrypted.add(bytes[i] ^ keyBytes[i % keyBytes.length]);
    }
    return base64Url.encode(encrypted);
  }

  static String decrypt(String base64input) {
    if (base64input.isEmpty) return '';
    try {
      final List<int> bytes = base64Url.decode(base64input);
      final List<int> keyBytes = utf8.encode(_key);
      final List<int> decrypted = [];
      for (int i = 0; i < bytes.length; i++) {
        decrypted.add(bytes[i] ^ keyBytes[i % keyBytes.length]);
      }
      return utf8.decode(decrypted);
    } catch (_) {
      return '';
    }
  }
}
