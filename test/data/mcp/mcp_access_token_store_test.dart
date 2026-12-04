import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/data/mcp/mcp_access_token_store.dart';

class MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late MockSecureStorage storage;
  late Map<String, String> values;

  setUp(() {
    storage = MockSecureStorage();
    values = {};
    when(
      () => storage.read(
        key: any(named: 'key'),
        aOptions: any(named: 'aOptions'),
        iOptions: any(named: 'iOptions'),
      ),
    ).thenAnswer((i) async => values[i.namedArguments[#key] as String]);
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
        aOptions: any(named: 'aOptions'),
        iOptions: any(named: 'iOptions'),
      ),
    ).thenAnswer((i) async {
      values[i.namedArguments[#key] as String] =
          i.namedArguments[#value] as String;
    });
  });

  test('creates a long random token once and keeps it', () async {
    final store = McpAccessTokenStore(storage: storage);
    final first = await store.load();
    expect(first.length, greaterThanOrEqualTo(32));
    expect(first, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
    expect(values[McpAccessTokenStore.key], first);
    expect(await store.load(), first);
  });

  test('regenerate replaces the token', () async {
    final store = McpAccessTokenStore(storage: storage);
    final first = await store.load();
    final second = await store.regenerate();
    expect(second, isNot(first));
    expect(await store.load(), second);
  });

  test('works without secure storage (keeps the token in memory)', () async {
    when(
      () => storage.read(
        key: any(named: 'key'),
        aOptions: any(named: 'aOptions'),
        iOptions: any(named: 'iOptions'),
      ),
    ).thenThrow(Exception('no keystore'));
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
        aOptions: any(named: 'aOptions'),
        iOptions: any(named: 'iOptions'),
      ),
    ).thenThrow(Exception('no keystore'));
    final store = McpAccessTokenStore(storage: storage);
    final token = await store.load();
    expect(token, isNotEmpty);
    expect(await store.load(), token);
  });
}
