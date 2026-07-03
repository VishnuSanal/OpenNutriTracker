import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/utils/secure_app_storage_provider.dart';

/// Stores the user's own Google Gemini API key for the opt-in AI meal capture
/// feature. The key is a per-user secret and never goes into Hive/config or
/// the `.env`/`envied` build-time secrets — it lives only in the platform
/// Keychain/Keystore via [FlutterSecureStorage], reusing the same
/// Android/iOS options as the Hive encryption key.
class AiApiKeyDataSource {
  static const _apiKeyStorageKey = 'aiMealCaptureApiKey';

  final _log = Logger('AiApiKeyDataSource');
  final FlutterSecureStorage _secureStorage;

  AiApiKeyDataSource({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? SecureAppStorageProvider.secureAppStorage;

  /// Returns the stored API key, or null when none has been entered. A stored
  /// empty string is treated as "no key" so a cleared field never counts as a
  /// key present.
  Future<String?> getApiKey() async {
    final value = await _secureStorage.read(key: _apiKeyStorageKey);
    if (value == null || value.isEmpty) return null;
    return value;
  }

  Future<bool> hasApiKey() async => (await getApiKey()) != null;

  Future<void> setApiKey(String apiKey) async {
    _log.fine('Storing AI meal capture API key in secure storage');
    await _secureStorage.write(key: _apiKeyStorageKey, value: apiKey.trim());
  }

  Future<void> clearApiKey() async {
    _log.fine('Clearing AI meal capture API key from secure storage');
    await _secureStorage.delete(key: _apiKeyStorageKey);
  }
}
