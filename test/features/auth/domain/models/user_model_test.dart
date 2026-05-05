import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';

void main() {
  group('User construction', () {
    test('creates User with all required fields', () {
      final user = User(uid: 'abc123');
      expect(user.uid, 'abc123');
    });

    test('creates User with default isPro = false', () {
      final user = User(uid: '1');
      expect(user.isPro, false);
    });

    test('creates User with nullable fields as null', () {
      final user = User(uid: '1');
      expect(user.email, isNull);
      expect(user.displayName, isNull);
      expect(user.photoURL, isNull);
      expect(user.publicRepos, isNull);
      expect(user.followers, isNull);
      expect(user.following, isNull);
      expect(user.githubProfileUrl, isNull);
      expect(user.planCode, isNull);
      expect(user.paystackSubscriptionCode, isNull);
      expect(user.storedPlanType, isNull);
      expect(user.nextChargeDate, isNull);
      expect(user.subscriptionStatus, isNull);
    });

    test('creates User with all fields populated', () {
      final now = DateTime.now();
      final user = User(
        uid: 'u1',
        email: 'test@test.com',
        displayName: 'Test User',
        photoURL: 'https://example.com/photo.png',
        isPro: true,
        publicRepos: 10,
        followers: 100,
        following: 50,
        githubProfileUrl: 'https://github.com/test',
        planCode: 'PLN_yearly_premium',
        paystackSubscriptionCode: 'SUB_123',
        storedPlanType: 'Yearly',
        nextChargeDate: now,
        subscriptionStatus: 'active',
      );
      expect(user.email, 'test@test.com');
      expect(user.displayName, 'Test User');
      expect(user.photoURL, 'https://example.com/photo.png');
      expect(user.isPro, true);
      expect(user.publicRepos, 10);
      expect(user.followers, 100);
      expect(user.following, 50);
      expect(user.githubProfileUrl, 'https://github.com/test');
      expect(user.planCode, 'PLN_yearly_premium');
      expect(user.paystackSubscriptionCode, 'SUB_123');
      expect(user.storedPlanType, 'Yearly');
      expect(user.nextChargeDate, now);
      expect(user.subscriptionStatus, 'active');
    });
  });

  group('planType getter', () {
    test('returns storedPlanType when available ("Monthly")', () {
      final user = User(uid: '1', storedPlanType: 'Monthly');
      expect(user.planType, 'Monthly');
    });

    test('returns storedPlanType when available ("Yearly")', () {
      final user = User(uid: '1', storedPlanType: 'Yearly');
      expect(user.planType, 'Yearly');
    });

    test('returns "Monthly" when both storedPlanType and planCode are null', () {
      final user = User(uid: '1');
      expect(user.planType, 'Monthly');
    });

    test('returns "Yearly" when planCode contains "year"', () {
      final user = User(uid: '1', planCode: 'PLN_yearly_premium');
      expect(user.planType, 'Yearly');
    });

    test('returns "Yearly" when planCode contains "annual"', () {
      final user = User(uid: '1', planCode: 'annual-plan-123');
      expect(user.planType, 'Yearly');
    });

    test('returns "Monthly" when planCode does not contain year/annual', () {
      final user = User(uid: '1', planCode: 'PLN_monthly_basic');
      expect(user.planType, 'Monthly');
    });

    test('returns "Monthly" for empty planCode', () {
      final user = User(uid: '1', planCode: '');
      expect(user.planType, 'Monthly');
    });

    test('returns "Yearly" for planCode "YEARLY-premium" (case insensitive)', () {
      final user = User(uid: '1', planCode: 'YEARLY-premium');
      expect(user.planType, 'Yearly');
    });

    test('returns "Yearly" for planCode containing "ANNUAL" (uppercase)', () {
      final user = User(uid: '1', planCode: 'ANNUAL_PRO');
      expect(user.planType, 'Yearly');
    });

    test('prioritizes storedPlanType over planCode when both present', () {
      final user = User(
        uid: '1',
        storedPlanType: 'Monthly',
        planCode: 'yearly-plan',
      );
      expect(user.planType, 'Monthly');
    });
  });
}
