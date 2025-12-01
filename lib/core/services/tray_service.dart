import 'dart:io';

import 'package:system_tray/system_tray.dart';

class TrayService {
  static final TrayService _instance = TrayService._internal();

  factory TrayService() {
    return _instance;
  }

  TrayService._internal();

  final SystemTray _systemTray = SystemTray();
  final AppWindow _appWindow = AppWindow();

  Function(String)? onMenuItemSelected;

  Future<void> init() async {
    String iconPath = Platform.isWindows
        ? 'assets/app_icon.ico'
        : 'assets/app_icon.png';

    await _systemTray.initSystemTray(title: "Velocity", iconPath: iconPath);

    final Menu menu = Menu();
    await menu.buildFrom([
      MenuItemLabel(label: 'Show', onClicked: (menuItem) => _appWindow.show()),
      MenuItemLabel(label: 'Hide', onClicked: (menuItem) => _appWindow.hide()),
      MenuSeparator(),
      MenuItemLabel(
        label: 'Home',
        onClicked: (menuItem) {
          _appWindow.show();
          onMenuItemSelected?.call('home');
        },
      ),
      MenuItemLabel(
        label: 'All Projects',
        onClicked: (menuItem) {
          _appWindow.show();
          onMenuItemSelected?.call('all_projects');
        },
      ),
      MenuItemLabel(
        label: 'Add New Project',
        onClicked: (menuItem) {
          _appWindow.show();
          onMenuItemSelected?.call('add_project');
        },
      ),
      MenuItemLabel(
        label: 'Settings',
        onClicked: (menuItem) {
          _appWindow.show();
          onMenuItemSelected?.call('settings');
        },
      ),
      MenuSeparator(),
      MenuItemLabel(label: 'Exit', onClicked: (menuItem) => _appWindow.close()),
    ]);

    await _systemTray.setContextMenu(menu);

    _systemTray.registerSystemTrayEventHandler((eventName) {
      if (eventName == kSystemTrayEventClick) {
        Platform.isWindows ? _appWindow.show() : _systemTray.popUpContextMenu();
      } else if (eventName == kSystemTrayEventRightClick) {
        Platform.isWindows ? _systemTray.popUpContextMenu() : _appWindow.show();
      }
    });
  }
}
