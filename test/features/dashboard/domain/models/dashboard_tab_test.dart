import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';

void main() {
  group('DashboardTab enum', () {
    test('has exactly 8 values', () {
      expect(DashboardTab.values.length, 8);
    });

    test('contains all expected values', () {
      expect(DashboardTab.values, contains(DashboardTab.home));
      expect(DashboardTab.values, contains(DashboardTab.allProjects));
      expect(DashboardTab.values, contains(DashboardTab.settings));
      expect(DashboardTab.values, contains(DashboardTab.githubRepos));
      expect(DashboardTab.values, contains(DashboardTab.cloneRepo));
      expect(DashboardTab.values, contains(DashboardTab.project));
      expect(DashboardTab.values, contains(DashboardTab.notifications));
      expect(DashboardTab.values, contains(DashboardTab.profile));
    });

    test('each value has correct index', () {
      expect(DashboardTab.home.index, 0);
      expect(DashboardTab.allProjects.index, 1);
      expect(DashboardTab.settings.index, 2);
      expect(DashboardTab.githubRepos.index, 3);
      expect(DashboardTab.cloneRepo.index, 4);
      expect(DashboardTab.project.index, 5);
      expect(DashboardTab.notifications.index, 6);
      expect(DashboardTab.profile.index, 7);
    });
  });
}
