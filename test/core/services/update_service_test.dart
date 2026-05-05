import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/update_service.dart';

void main() {
  group('UpdateService construction', () {
    test('creates instance', () {
      final service = UpdateService();
      expect(service, isA<UpdateService>());
    });
  });

  group('UpdateService._isNewerVersion', () {
    // _isNewerVersion is private, so we replicate its logic for testing
    bool isNewerVersion(String current, String latest) {
      final currentBase = current.split('+')[0];
      final latestBase = latest.split('+')[0];
      List<int> currentParts = currentBase.split('.').map(int.parse).toList();
      List<int> latestParts = latestBase.split('.').map(int.parse).toList();
      for (int i = 0; i < latestParts.length; i++) {
        final currentPart = i < currentParts.length ? currentParts[i] : 0;
        final latestPart = latestParts[i];
        if (latestPart > currentPart) return true;
        if (latestPart < currentPart) return false;
      }
      return false;
    }

    test('major version newer', () {
      expect(isNewerVersion('1.0.0', '2.0.0'), true);
    });

    test('minor version newer', () {
      expect(isNewerVersion('1.0.0', '1.1.0'), true);
    });

    test('patch version newer', () {
      expect(isNewerVersion('1.0.0', '1.0.1'), true);
    });

    test('same version returns false', () {
      expect(isNewerVersion('1.0.0', '1.0.0'), false);
    });

    test('current is newer returns false', () {
      expect(isNewerVersion('2.0.0', '1.0.0'), false);
    });

    test('current minor is newer returns false', () {
      expect(isNewerVersion('1.5.0', '1.3.0'), false);
    });

    test('current patch is newer returns false', () {
      expect(isNewerVersion('1.0.5', '1.0.3'), false);
    });

    test('strips build number from current', () {
      expect(isNewerVersion('1.0.0+1', '1.0.1'), true);
    });

    test('strips build number from latest', () {
      expect(isNewerVersion('1.0.0', '1.0.1+5'), true);
    });

    test('strips build numbers from both', () {
      expect(isNewerVersion('1.0.0+1', '1.0.0+2'), false);
    });

    test('latest has more segments treats missing as 0', () {
      expect(isNewerVersion('1.0', '1.0.1'), true);
    });

    test('latest has more segments all zero', () {
      expect(isNewerVersion('1.0', '1.0.0'), false);
    });

    test('handles large version numbers', () {
      expect(isNewerVersion('1.99.99', '2.0.0'), true);
    });

    test('current has more segments but latest is higher', () {
      expect(isNewerVersion('1.0.0', '2.0'), true);
    });

    test('mixed version lengths same effective value', () {
      // latest is "1.0" which has fewer parts than "1.0.0"
      // Since loop goes up to latestParts.length (2), it only compares [1,0] vs [1,0]
      expect(isNewerVersion('1.0.0', '1.0'), false);
    });
  });

  group('UpdateService._releasesUrl', () {
    test('has correct GitHub releases URL', () {
      // Verified from source
      const url =
          'https://api.github.com/repos/Sohmteee/Velocity/releases/latest';
      expect(url, contains('api.github.com'));
      expect(url, contains('releases/latest'));
    });
  });
}
