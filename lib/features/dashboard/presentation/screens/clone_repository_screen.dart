import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/dashboard/presentation/widgets/tab_limit_warning_dialog.dart';

class CloneRepositoryScreen extends ConsumerStatefulWidget {
  final String? initialUrl;
  final GitHubRepo? selectedRepo;
  final VoidCallback onBack;

  const CloneRepositoryScreen({
    super.key,
    this.initialUrl,
    this.selectedRepo,
    required this.onBack,
  });

  @override
  ConsumerState<CloneRepositoryScreen> createState() =>
      _CloneRepositoryScreenState();
}

class _CloneRepositoryScreenState extends ConsumerState<CloneRepositoryScreen> {
  late TextEditingController _urlController;
  late TextEditingController _destinationController;
  bool _isLoading = false;
  String _loadingText = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: widget.selectedRepo != null
          ? widget.selectedRepo!.fullName
          : widget.initialUrl ?? '',
    );
    _destinationController = TextEditingController();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _browseDestination() async {
    final String? directory = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Destination Folder',
    );

    if (directory != null) {
      setState(() {
        _destinationController.text = directory;
      });
    }
  }

  Future<void> _cloneRepository() async {
    final destination = _destinationController.text.trim();
    if (destination.isEmpty) {
      setState(() {
        _error = 'Please select a destination folder';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingText = 'Cloning repository...';
      _error = null;
    });

    try {
      final gitService = ref.read(gitServiceProvider);
      String cloneUrl;
      String repoName;

      if (widget.selectedRepo != null) {
        final authService = ref.read(gitHubAuthServiceProvider);
        final token = await authService.getAccessToken();
        // Inject token for private repos or authenticated cloning
        cloneUrl = widget.selectedRepo!.cloneUrl.replaceFirst(
          'https://',
          'https://$token@',
        );
        repoName = widget.selectedRepo!.name;
      } else {
        cloneUrl = _urlController.text.trim();
        if (cloneUrl.isEmpty) {
          throw Exception('Repository URL is required');
        }
        // Extract repo name from URL
        final uri = Uri.parse(cloneUrl);
        repoName = p.basenameWithoutExtension(uri.path);
      }

      await gitService.runGitCommand(['clone', cloneUrl], destination);

      final projectPath = p.join(destination, repoName);

      // Add to dashboard
      final newProject = Project(
        path: projectPath,
        name: repoName,
        isActive: true,
      );

      _handleTabOpening(newProject);

      // Navigate back/home
      widget.onBack();
    } catch (e) {
      setState(() {
        _error = 'Failed to clone: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingText = '';
        });
      }
    }
  }

  Future<void> _handleTabOpening(Project project) async {
    final notifier = ref.read(projectTabsProvider.notifier);

    // First try to add ordinarily
    final success = notifier.addTab(project);

    if (success) {
      _activateProject(project);
    } else {
      // Limit reached, show dialog
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (context) => TabLimitWarningDialog(
          onCancel: () => Navigator.of(context).pop(),
          onConfirm: () {
            Navigator.of(context).pop();
            // Remove oldest and try again
            notifier.removeOldest();
            notifier.addTab(project);
            _activateProject(project);
          },
        ),
      );
    }
  }

  void _activateProject(Project project) {
    ref.read(activeTabPathProvider.notifier).set(project.path);
    ref.read(recentProjectsProvider.notifier).add(project);
    ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.project);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark
        ? const Color(0xFF111621)
        : const Color(0xFFF6F6F8);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final inputFillColor = isDark
        ? const Color(0xFF0F172A).withOpacity(0.5)
        : const Color(0xFFF1F5F9).withOpacity(0.5);
    final borderColor = isDark
        ? Colors.white.withOpacity(0.1)
        : Colors.black.withOpacity(0.1);

    final isSelectionMode = widget.selectedRepo != null;
    final title = isSelectionMode
        ? 'Destination Folder Select'
        : 'Clone GitHub Repository';
    final description = isSelectionMode
        ? 'Choose where to clone the selected repository on your local machine.'
        : 'Enter the repository URL to clone it to your local machine.';
    final label = isSelectionMode ? 'Selected Repository' : 'Repository URL';
    final iconAsset = isSelectionMode
        ? 'assets/svg/box.svg'
        : 'assets/svg/link.svg';

    return Container(
      color: backgroundColor,
      child: Column(
        children: [
          // Header (Back button logic handled by parent or custom header if needed,
          // but design shows just content. We might need a back button if not provided by parent nav)
          Expanded(
            child: Center(
              child: Container(
                constraints: BoxConstraints(maxWidth: 672.w),
                padding: EdgeInsets.all(40.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Title
                    Text(
                      title,
                      style: GoogleFonts.lexend(
                        color: textColor,
                        fontSize: 48.sp,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.5,
                        height: 1.0,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    16.sH,
                    // Description
                    Text(
                      description,
                      style: GoogleFonts.lexend(
                        color: secondaryTextColor,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w400,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    48.sH,

                    // Repo/URL Input
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        style: GoogleFonts.lexend(
                          color: textColor,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    8.sH,
                    TextField(
                      controller: _urlController,
                      readOnly: isSelectionMode,
                      style: GoogleFonts.lexend(
                        color: isSelectionMode ? secondaryTextColor : textColor,
                        fontSize: 14.sp,
                      ),
                      decoration: InputDecoration(
                        hintText: 'https://github.com/user/repository.git',
                        hintStyle: GoogleFonts.lexend(
                          color: secondaryTextColor,
                          fontSize: 14.sp,
                        ),
                        contentPadding: EdgeInsets.symmetric(vertical: 12.h),
                        prefixIcon: Padding(
                          padding: EdgeInsets.all(15.sp),
                          child: SvgPicture.asset(
                            iconAsset,
                            colorFilter: ColorFilter.mode(
                              secondaryTextColor,
                              BlendMode.srcIn,
                            ),
                            width: 16.sp,
                            height: 16.sp,
                          ),
                        ),
                        filled: true,
                        fillColor: inputFillColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r),
                          borderSide: const BorderSide(
                            color: Color(0xFF195DE6),
                          ),
                        ),
                      ),
                    ),
                    24.sH,

                    // Destination Input
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Destination Folder',
                        style: GoogleFonts.lexend(
                          color: textColor,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    8.sH,
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _destinationController,
                            onChanged: (value) {
                              setState(() {});
                            },
                            style: GoogleFonts.lexend(
                              color: textColor,
                              fontSize: 14.sp,
                            ),
                            decoration: InputDecoration(
                              hintText: '~/dev/projects/',
                              hintStyle: GoogleFonts.lexend(
                                color: secondaryTextColor,
                                fontSize: 14.sp,
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 12.h,
                              ),
                              prefixIcon: Padding(
                                padding: EdgeInsets.all(16.w),
                                child: SvgPicture.asset(
                                  'assets/svg/folder-open.svg',
                                  colorFilter: ColorFilter.mode(
                                    secondaryTextColor,
                                    BlendMode.srcIn,
                                  ),
                                  width: 20.sp,
                                  height: 20.sp,
                                ),
                              ),
                              filled: true,
                              fillColor: inputFillColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                                borderSide: BorderSide(color: borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                                borderSide: BorderSide(color: borderColor),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                                borderSide: const BorderSide(
                                  color: Color(0xFF195DE6),
                                ),
                              ),
                            ),
                          ),
                        ),
                        16.sW,
                        SizedBox(
                          height: 48.h,
                          child: ElevatedButton(
                            onPressed: _browseDestination,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFE2E8F0),
                              foregroundColor: textColor,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              padding: EdgeInsets.symmetric(horizontal: 24.w),
                              textStyle: GoogleFonts.lexend(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('Browse'),
                          ),
                        ),
                      ],
                    ),
                    32.sH,

                    // Clone Button
                    SizedBox(
                      width: double.infinity,
                      height: 48.h,
                      child: ElevatedButton(
                        onPressed:
                            (_isLoading ||
                                _destinationController.text.trim().isEmpty)
                            ? null
                            : _cloneRepository,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF195DE6),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(
                            0xFF195DE6,
                          ).withOpacity(0.5),
                          disabledForegroundColor: Colors.white.withOpacity(
                            0.5,
                          ),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          textStyle: GoogleFonts.lexend(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.24,
                          ),
                        ),
                        child: _isLoading
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 20.sp,
                                    height: 20.sp,
                                    child: const CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  12.sW,
                                  Text(
                                    _loadingText.isEmpty
                                        ? 'Loading...'
                                        : _loadingText,
                                    style: GoogleFonts.lexend(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SvgPicture.asset(
                                    'assets/svg/download.svg',
                                    colorFilter: const ColorFilter.mode(
                                      Colors.white,
                                      BlendMode.srcIn,
                                    ),
                                    width: 20.sp,
                                    height: 20.sp,
                                  ),
                                  8.sW,
                                  const Text('Clone Repository'),
                                ],
                              ),
                      ),
                    ),
                    if (_error != null) ...[
                      24.sH,
                      Text(
                        _error!,
                        style: GoogleFonts.lexend(
                          color: Colors.red,
                          fontSize: 14.sp,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
