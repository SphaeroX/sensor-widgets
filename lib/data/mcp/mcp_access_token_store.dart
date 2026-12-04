import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The secret clients send as `Authorization: Bearer <token>` to the local
/// MCP server. Created once and kept in secure storage, so a client set up
/// once keeps working after the app restarts.
class McpAccessTokenStore {
  static const String key = 'mcp_server_access_token';

  static const AndroidOptions _androidOptions = AndroidOptions(
    encryptedSharedPreferences: true,
  );
  static const IOSOptions _iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock,
  );

  final FlutterSecureStorage _storage;
  final Random _random;

  /// Used when secure storage fails, so the server still works this session.
  String? _memory;

  McpAccessTokenStore({FlutterSecureStorage? storage, Random? random})
    : _storage = storage ?? const FlutterSecureStorage(),
      _random = random ?? Random.secure();

  Future<String> load() async {
    if (_memory != null) return _memory!;
    try {
      final stored = await _storage.read(
        key: key,
        aOptions: _androidOptions,
        iOptions: _iosOptions,
      );
      if (stored != null && stored.isNotEmpty) return _memory = stored;
    } catch (_) {}
    return regenerate();
  }

  Future<String> regenerate() async {
    final bytes = List<int>.generate(32, (_) => _random.nextInt(256));
    final token = base64Url.encode(bytes).replaceAll('=', '');
    _memory = token;
    try {
      await _storage.write(
        key: key,
        value: token,
        aOptions: _androidOptions,
        iOptions: _iosOptions,
      );
    } catch (_) {}
    return token;
  }
}
