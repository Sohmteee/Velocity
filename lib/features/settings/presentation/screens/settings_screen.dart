import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:gitpilot/core/theme/semantic_theme_colors.dart';
import 'package:gitpilot/core/utils/responsive.dart';
import 'package:gitpilot/features/settings/domain/models/settings_model.dart';
import 'package:gitpilot/features/settings/presentation/providers/settings_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // State variables for toggles and inputs
  final TextEditingController _apiKeyController = TextEditingController();
  bool _isApiKeyVisible = false;

  @override
  void initState() {
    super.initState();
    // Initialize controller with current settings
    final settings = ref.read(settingsProvider);
    _apiKeyController.text = settings.apiKey;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);

    ref.listen<SettingsModel>(settingsProvider, (previous, next) {
      if (next.apiKey != _apiKeyController.text) {
        _apiKeyController.text = next.apiKey;
      }
    });

    return Column(
      children: [
        // Header
        _buildHeader(),

        // Settings Content
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(32.w), // Reduced padding
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Settings',
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 24.sp, // Reduced font size
                    fontWeight: FontWeight.w900,
                  ),
                ),
                8.sH,
                Text(
                  'Your changes are saved automatically.',
                  style: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 14.sp,
                  ),
                ),
                32.sH,

                // Sections
                _buildSection(
                  title: 'General',
                  children: [
                    _buildDropdownRow(
                      title: 'Theme',
                      subtitle: 'Choose your preferred interface theme.',
                      value: settings.themeMode,
                      items: ['System', 'Light', 'Dark'],
                      onChanged: (val) => settingsNotifier.setTheme(val!),
                    ),
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'Project Management',
                  children: [
                    _buildToggleRow(
                      title: 'Automatically open last project on launch',
                      subtitle:
                          'Save time by jumping right back into your work.',
                      value: settings.openLastProject,
                      onChanged: (val) =>
                          settingsNotifier.setOpenLastProject(val),
                    ),
                    Divider(color: context.semanticColors.border, height: 32.h),
                    _buildToggleRow(
                      title: 'Auto commit',
                      subtitle:
                          'Automatically commit and push after AI generates a message.',
                      value: settings.autoCommit,
                      onChanged: (val) => settingsNotifier.setAutoCommit(val),
                    ),
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'AI Historian',
                  children: [
                    _buildInputRow(
                      title: 'Gemini API Key',
                      subtitle: 'Enter your personal Gemini API key.',
                      controller: _apiKeyController,
                      placeholder: '••••••••••••••••••••••••••••••',
                      isPassword: true,
                      isPasswordVisible: _isApiKeyVisible,
                      onVisibilityToggle: () {
                        setState(() {
                          _isApiKeyVisible = !_isApiKeyVisible;
                        });
                      },
                      onChanged: (val) => settingsNotifier.setApiKey(val),
                    ),
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'Notifications',
                  children: [
                    _buildDropdownRow(
                      title: 'Gentle Nudge Interval',
                      subtitle: 'Reminds you to commit uncommitted changes.',
                      value: settings.nudgeInterval,
                      items: [
                        'Off',
                        '1 minute',
                        '2 minutes',
                        '5 minutes',
                        '10 minutes',
                        '15 minutes',
                        '20 minutes',
                        '30 minutes',
                        '1 hour',
                      ],
                      onChanged: (val) =>
                          settingsNotifier.setNudgeInterval(val!),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 70.h,
      padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 12.h),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.semanticColors.border),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Search Bar
          Container(
            width: 300.w,
            height: 38.h,
            decoration: BoxDecoration(
              color: context.semanticColors.cardBackground,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: context.semanticColors.border),
            ),
            child: TextField(
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp,
              ),
              decoration: InputDecoration(
                hintText: 'Search settings...',
                hintStyle: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 13.sp,
                ),
                prefixIcon: Padding(
                  padding: EdgeInsets.all(10.w),
                  child: SvgPicture.asset(
                    'assets/svg/search.svg',
                    colorFilter: ColorFilter.mode(
                      context.semanticColors.textSecondary,
                      BlendMode.srcIn,
                    ),
                    width: 18.sp,
                    height: 18.sp,
                  ),
                ),
                border: InputBorder.none,
                contentPadding: EdgeInsets.only(bottom: 12.h),
              ),
            ),
          ),
          // const Spacer(),
          // // Profile Icon
          // CircleAvatar(
          //   backgroundColor: Colors.amber[200],
          //   radius: 18.r,
          //   child: Icon(Icons.person, color: Colors.brown, size: 20.sp),
          // ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground.withOpacity(0.5),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          title: Text(
            title,
            style: TextStyle(
              color: context.semanticColors.textPrimary,
              fontSize: 14.sp, // Reduced font size
              fontWeight: FontWeight.bold,
            ),
          ),
          iconColor: context.semanticColors.textSecondary,
          collapsedIconColor: context.semanticColors.textSecondary,
          childrenPadding: EdgeInsets.all(24.w).copyWith(top: 0),
          children: children,
        ),
      ),
    );
  }

  Widget _buildDropdownRow({
    required String title,
    required String subtitle,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp, // Reduced font size
                fontWeight: FontWeight.w500,
              ),
            ),
            4.sH,
            Text(
              subtitle,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 11.sp, // Reduced font size
              ),
            ),
          ],
        ),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: 12.w,
            vertical: 2.h,
          ), // Reduced vertical padding
          decoration: BoxDecoration(
            color: context.semanticColors.sidebarBackground,
            borderRadius: BorderRadius.circular(6.r),
            border: Border.all(color: context.semanticColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              dropdownColor: context.semanticColors.sidebarBackground,
              icon: Icon(
                Icons.keyboard_arrow_down,
                color: context.semanticColors.textSecondary,
                size: 16.sp,
              ),
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp,
              ), // Reduced font size
              onChanged: onChanged,
              isDense: true, // Compact mode
              items: items.map((String item) {
                return DropdownMenuItem<String>(value: item, child: Text(item));
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToggleRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp, // Reduced font size
                fontWeight: FontWeight.w500,
              ),
            ),
            4.sH,
            Text(
              subtitle,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 11.sp, // Reduced font size
              ),
            ),
          ],
        ),
        _FluentSwitch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _buildInputRow({
    required String title,
    required String subtitle,
    required TextEditingController controller,
    String? placeholder,
    bool isPassword = false,
    bool isPasswordVisible = false,
    VoidCallback? onVisibilityToggle,
    ValueChanged<String>? onChanged,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp, // Reduced font size
                fontWeight: FontWeight.w500,
              ),
            ),
            4.sH,
            Text(
              subtitle,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 11.sp, // Reduced font size
              ),
            ),
          ],
        ),
        SizedBox(
          width: 280.w, // Increased width
          child: SizedBox(
            height: 42.h,
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              obscureText: isPassword && !isPasswordVisible,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp,
              ),
              decoration: InputDecoration(
                hintText: placeholder,
                hintStyle: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 13.sp,
                ),
                filled: true,
                fillColor: context.semanticColors.sidebarBackground,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 0,
                ),
                suffixIcon: isPassword
                    ? IconButton(
                        icon: Icon(
                          isPasswordVisible
                              ? IconlyLight.show
                              : IconlyLight.hide,
                          color: context.semanticColors.textSecondary,
                          size: 20.sp,
                        ),
                        onPressed: onVisibilityToggle,
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6.r),
                  borderSide: BorderSide(color: context.semanticColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6.r),
                  borderSide: BorderSide(color: context.semanticColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6.r),
                  borderSide: BorderSide(color: context.semanticColors.primary),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FluentSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _FluentSwitch({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 45.w,
        height: 25.h,
        padding: EdgeInsets.symmetric(horizontal: 3.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.r),
          color: value ? context.semanticColors.primary : Colors.transparent,
          border: Border.all(
            color: value
                ? context.semanticColors.primary
                : context.semanticColors.textSecondary,
            width: 1.w,
          ),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 17.w,
                height: 17.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value
                      ? Colors.white
                      : context.semanticColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
