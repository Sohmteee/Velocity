import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:velocity/core/services/github_auth_service.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late MockFlutterSecureStorage mockStorage;
  late GitHubAuthService service;

  setUp(() {
    mockStorage = MockFlutterSecureStorage();
    service = GitHubAuthService(mockStorage);
  });

  group('GitHubAuthService.getAccessToken', () {
    test('returns token from secure storage', () async {
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => 'ghp_test_token_123');
      final token = await service.getAccessToken();
      expect(token, 'ghp_test_token_123');
    });

    test('returns null when storage has no token', () async {
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);
      final token = await service.getAccessToken();
      expect(token, isNull);
    });

    test('caches token after reading from storage', () async {
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => 'token');
      // First call reads from storage
      await service.getAccessToken();
      // Second call should use cache (storage only called once)
      await service.getAccessToken();
      verify(() => mockStorage.read(key: any(named: 'key'))).called(1);
    });

    test('handles storage read error gracefully', () async {
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenThrow(Exception('Storage error'));
      when(() => mockStorage.deleteAll()).thenAnswer((_) async {});
      final token = await service.getAccessToken();
      expect(token, isNull);
    });
  });

  group('GitHubAuthService.signOut', () {
    test('clears cached token and deletes from storage', () async {
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => 'token');

      // Cache a token first
      await service.getAccessToken();

      // Sign out
      await service.signOut();

      // After sign out, token should be null
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);
      final token = await service.getAccessToken();
      expect(token, isNull);
    });
  });

  group('GitHubAuthService.isAuthenticated', () {
    test('returns true when token exists', () async {
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => 'valid_token');
      final result = await service.isAuthenticated();
      expect(result, true);
    });

    test('returns false when token is null', () async {
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);
      final result = await service.isAuthenticated();
      expect(result, false);
    });
  });
}
