// SECURITY NOTE:
// This file previously implemented XOR "encryption" with a hardcoded key
// embedded in the APK. This provided zero security — anyone who decompiled
// the APK could recover the key and decrypt stored tokens instantly.
//
// FlutterSecureStorage already provides OS-level encryption:
//   - Android: Android Keystore (AES-GCM, hardware-backed where available)
//   - iOS: Secure Enclave / Keychain with kSecAttrAccessibleWhenUnlocked
//
// The additional XOR layer was security theater. It has been removed.
// Tokens are now stored directly in FlutterSecureStorage without any wrapping.

class CryptoUtils {
  CryptoUtils._();

  /// Identity function — FlutterSecureStorage handles encryption via OS Keystore.
  /// Kept for API compatibility during migration.
  static String encrypt(String input) => input;

  /// Identity function — FlutterSecureStorage handles decryption via OS Keystore.
  /// Kept for API compatibility during migration.
  static String decrypt(String input) => input;
}
