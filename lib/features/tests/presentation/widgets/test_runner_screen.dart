import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:velocity/features/tests/domain/models/test_command.dart';
import 'package:velocity/features/tests/domain/models/test_event.dart';
import 'package:velocity/features/tests/domain/models/test_run.dart';
import 'package:velocity/features/tests/presentation/providers/test_providers.dart';
import 'package:velocity/features/tests/presentation/utils/log_colorizer.dart';

/// Full-screen test runner panel. Shows detected test commands as run
/// buttons at the top, then a tabbed area for in-flight + finished runs.
class TestRunnerScreen extends ConsumerStatefulWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const TestRunnerScreen({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  ConsumerState<TestRunnerScreen> createState() => _TestRunnerScreenState();
}

class _TestRunnerScreenState extends ConsumerState<TestRunnerScreen> {
  /// Currently selected tab index (run id list index). Reset when tabs close.
  String? _selectedRunId;

  void _start(TestCommand cmd) {
    final svc = ref.read(testRunnerServiceProvider);
    final id = svc.start(cmd);
    ref.read(activeTestRunsProvider(widget.projectPath).notifier).add(id);
    setState(() => _selectedRunId = id);
  }

  void _close(String runId) {
    ref.read(testRunnerServiceProvider).cancel(runId);
    ref.read(testRunnerServiceProvider).clear(runId);
    ref.read(activeTestRunsProvider(widget.projectPath).notifier).remove(runId);
    if (_selectedRunId == runId) {
      final remaining =
          ref.read(activeTestRunsProvider(widget.projectPath));
      setState(() => _selectedRunId = remaining.isEmpty ? null : remaining.last);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final cmdsAsync =
        ref.watch(detectedTestCommandsProvider(widget.projectPath));
    final runIds = ref.watch(activeTestRunsProvider(widget.projectPath));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Iconsax.arrow_left_copy, color: colors.textPrimary),
                onPressed: widget.onBack,
                tooltip: 'Back to Overview',
              ),
              12.sW,
              Icon(Iconsax.flash_circle_copy,
                  size: 22.sp, color: colors.primary),
              10.sW,
              Text(
                'Test Runner',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                widget.projectName,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),
        // Detected commands row
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w),
          child: cmdsAsync.when(
            loading: () => const _CommandSkeleton(),
            error: (e, _) => _CommandError(message: e.toString()),
            data: (cmds) => cmds.isEmpty
                ? _EmptyCommands(colors: colors)
                : Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children: cmds
                        .map((c) => _CommandChip(
                              command: c,
                              onTap: () => _start(c),
                            ))
                        .toList(),
                  ),
          ),
        ),
        12.sH,
        Divider(height: 1, color: colors.border),
        // Run tabs
        if (runIds.isNotEmpty) _RunTabs(
          runIds: runIds,
          selectedId: _selectedRunId,
          onSelect: (id) => setState(() => _selectedRunId = id),
          onClose: _close,
        ),
        Expanded(
          child: _selectedRunId == null
              ? _EmptyRunsState(hasCommands: cmdsAsync.value?.isNotEmpty ?? false)
              : _RunPane(runId: _selectedRunId!),
        ),
      ],
    );
  }
}

class _CommandChip extends StatelessWidget {
  final TestCommand command;
  final VoidCallback onTap;

  const _CommandChip({required this.command, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Iconsax.play_circle_copy, size: 14.sp, color: colors.primary),
            8.sW,
            Text(
              command.displayName,
              style: GoogleFonts.lexend(
                color: colors.textPrimary,
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            8.sW,
            Text(
              command.displayCommand,
              style: GoogleFonts.sourceCodePro(
                color: colors.textSecondary,
                fontSize: 11.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommandSkeleton extends StatelessWidget {
  const _CommandSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Skeletonizer(
      enabled: true,
      effect: ShimmerEffect(
        baseColor: colors.cardBackground,
        highlightColor: colors.hoverBackground,
        duration: const Duration(milliseconds: 1400),
      ),
      child: Wrap(
        spacing: 8.w,
        children: List.generate(
          3,
          (_) => Container(
            width: 160.w,
            height: 36.h,
            decoration: BoxDecoration(
              color: colors.cardBackground,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: colors.border),
            ),
          ),
        ),
      ),
    );
  }
}

class _CommandError extends StatelessWidget {
  final String message;
  const _CommandError({required this.message});

  @override
  Widget build(BuildContext context) {
    return Text(
      'Couldn\'t scan for tests: ${message.replaceAll('Exception: ', '')}',
      style: GoogleFonts.lexend(
        color: Colors.red.shade300,
        fontSize: 12.sp,
      ),
    );
  }
}

class _EmptyCommands extends StatelessWidget {
  final SemanticThemeColors colors;
  const _EmptyCommands({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Iconsax.info_circle_copy,
              size: 16.sp, color: colors.textSecondary),
          10.sW,
          Expanded(
            child: Text(
              'No test command detected. Velocity recognises pubspec.yaml, '
              'package.json scripts.test, Cargo.toml, pytest.ini / pyproject.toml, '
              'and go.mod.',
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 12.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RunTabs extends ConsumerWidget {
  final List<String> runIds;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onClose;

  const _RunTabs({
    required this.runIds,
    required this.selectedId,
    required this.onSelect,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    return SizedBox(
      height: 36.h,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        itemCount: runIds.length,
        itemBuilder: (_, i) {
          final runId = runIds[i];
          final isActive = runId == selectedId;
          final runAsync = ref.watch(testRunProvider(runId));
          final run = runAsync.value;
          final framework = run?.command.framework ?? 'test';
          final status = run?.status ?? TestRunStatus.running;
          return _RunTab(
            label: framework,
            status: status,
            active: isActive,
            colors: colors,
            onTap: () => onSelect(runId),
            onClose: () => onClose(runId),
          );
        },
      ),
    );
  }
}

class _RunTab extends StatelessWidget {
  final String label;
  final TestRunStatus status;
  final bool active;
  final SemanticThemeColors colors;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _RunTab({
    required this.label,
    required this.status,
    required this.active,
    required this.colors,
    required this.onTap,
    required this.onClose,
  });

  Color get _statusColor => switch (status) {
        TestRunStatus.running => colors.primary,
        TestRunStatus.passed => Colors.green.shade400,
        TestRunStatus.failed => Colors.red.shade400,
        TestRunStatus.cancelled => Colors.orange.shade400,
      };

  IconData get _statusIcon => switch (status) {
        TestRunStatus.running => Iconsax.refresh_circle_copy,
        TestRunStatus.passed => Iconsax.tick_circle_copy,
        TestRunStatus.failed => Iconsax.close_circle_copy,
        TestRunStatus.cancelled => Iconsax.stop_circle_copy,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(right: 6.w, top: 4.h, bottom: 4.h),
      decoration: BoxDecoration(
        color: active ? colors.cardBackground : Colors.transparent,
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(
          color: active ? colors.border : Colors.transparent,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6.r),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_statusIcon, size: 14.sp, color: _statusColor),
              6.sW,
              Text(
                label,
                style: GoogleFonts.lexend(
                  color: colors.textPrimary,
                  fontSize: 12.sp,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              6.sW,
              InkWell(
                onTap: onClose,
                borderRadius: BorderRadius.circular(10.r),
                child: Padding(
                  padding: EdgeInsets.all(2.w),
                  child: Icon(Iconsax.close_circle_copy,
                      size: 12.sp, color: colors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRunsState extends StatelessWidget {
  final bool hasCommands;
  const _EmptyRunsState({required this.hasCommands});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Iconsax.flash_circle_copy,
              size: 36.sp, color: colors.textSecondary.withOpacity(0.5)),
          12.sH,
          Text(
            hasCommands ? 'Click a command above to start a run' : 'No tests yet',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// One run's main view — header (status / duration / actions) + body
/// (stream or parsed depending on settings).
class _RunPane extends ConsumerWidget {
  final String runId;
  const _RunPane({required this.runId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runAsync = ref.watch(testRunProvider(runId));
    final run = runAsync.value;
    if (run == null) return const SizedBox.shrink();

    final view = ref.watch(
      settingsProvider.select((s) => s.testRunnerView),
    );

    return Column(
      children: [
        _RunHeader(run: run),
        Expanded(
          child: view == 'parsed' && _hasParser(run.command.framework)
              ? _ParsedView(run: run)
              : _StreamView(run: run),
        ),
      ],
    );
  }

  bool _hasParser(String framework) =>
      framework == 'flutter' ||
      framework == 'dart' ||
      framework == 'node' ||
      framework == 'pytest' ||
      framework == 'go';
}

class _RunHeader extends ConsumerStatefulWidget {
  final TestRun run;
  const _RunHeader({required this.run});

  @override
  ConsumerState<_RunHeader> createState() => _RunHeaderState();
}

class _RunHeaderState extends ConsumerState<_RunHeader> {
  /// Drives a 1-second rebuild while the run is in flight so the duration
  /// counter ticks even when the test process isn't emitting log lines.
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _RunHeader old) {
    super.didUpdateWidget(old);
    if (widget.run.status != old.run.status) _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    _ticker?.cancel();
    if (widget.run.status == TestRunStatus.running) {
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) {
          if (mounted) setState(() {});
        },
      );
    } else {
      _ticker = null;
    }
  }

  String _formatDuration(Duration d) {
    final s = d.inSeconds;
    if (s < 60) return '${s}s';
    return '${(s ~/ 60)}m ${s % 60}s';
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final colors = context.semanticColors;
    final running = run.status == TestRunStatus.running;
    final svc = ref.read(testRunnerServiceProvider);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: _statusBg(run.status, colors),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Text(
              _statusLabel(run.status),
              style: GoogleFonts.lexend(
                color: _statusFg(run.status),
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          12.sW,
          Text(
            run.command.displayCommand,
            style: GoogleFonts.sourceCodePro(
              color: colors.textPrimary,
              fontSize: 12.sp,
            ),
          ),
          const Spacer(),
          if (run.parsedResults.isNotEmpty) ...[
            _Counter(
              label: 'pass',
              count: run.passedCount,
              color: Colors.green.shade400,
            ),
            8.sW,
            if (run.failedCount > 0) ...[
              _Counter(
                label: 'fail',
                count: run.failedCount,
                color: Colors.red.shade400,
              ),
              8.sW,
            ],
            if (run.skippedCount > 0) ...[
              _Counter(
                label: 'skip',
                count: run.skippedCount,
                color: Colors.orange.shade400,
              ),
              8.sW,
            ],
          ],
          Icon(Iconsax.clock, size: 12.sp, color: colors.textSecondary),
          4.sW,
          Text(
            _formatDuration(run.duration),
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 11.sp,
            ),
          ),
          12.sW,
          if (running)
            IconButton(
              icon: Icon(Iconsax.stop_circle_copy,
                  size: 18.sp, color: Colors.red.shade400),
              tooltip: 'Stop',
              onPressed: () => svc.cancel(run.id),
            )
          else
            IconButton(
              icon: Icon(Iconsax.refresh_copy,
                  size: 18.sp, color: colors.primary),
              tooltip: 'Re-run',
              onPressed: () {
                svc.clear(run.id);
                final newId = svc.start(run.command);
                ref
                    .read(activeTestRunsProvider(run.repoPath).notifier)
                    .remove(run.id);
                ref
                    .read(activeTestRunsProvider(run.repoPath).notifier)
                    .add(newId);
              },
            ),
        ],
      ),
    );
  }

  static String _statusLabel(TestRunStatus s) => switch (s) {
        TestRunStatus.running => 'RUNNING',
        TestRunStatus.passed => 'PASSED',
        TestRunStatus.failed => 'FAILED',
        TestRunStatus.cancelled => 'CANCELLED',
      };

  static Color _statusBg(TestRunStatus s, SemanticThemeColors colors) =>
      switch (s) {
        TestRunStatus.running => colors.primary.withOpacity(0.15),
        TestRunStatus.passed => Colors.green.shade400.withOpacity(0.15),
        TestRunStatus.failed => Colors.red.shade400.withOpacity(0.15),
        TestRunStatus.cancelled => Colors.orange.shade400.withOpacity(0.15),
      };

  static Color _statusFg(TestRunStatus s) => switch (s) {
        TestRunStatus.running => Colors.blue.shade300,
        TestRunStatus.passed => Colors.green.shade400,
        TestRunStatus.failed => Colors.red.shade400,
        TestRunStatus.cancelled => Colors.orange.shade400,
      };
}

class _Counter extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _Counter({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        '$count $label',
        style: GoogleFonts.lexend(
          color: color,
          fontSize: 10.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Live console view — auto-scroll-to-bottom by default; user scroll
/// disables auto-follow.
class _StreamView extends StatefulWidget {
  final TestRun run;
  const _StreamView({required this.run});

  @override
  State<_StreamView> createState() => _StreamViewState();
}

class _StreamViewState extends State<_StreamView> {
  final _scroll = ScrollController();
  bool _autoFollow = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final atBottom = _scroll.offset >= _scroll.position.maxScrollExtent - 4;
      if (_autoFollow != atBottom) {
        setState(() => _autoFollow = atBottom);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _StreamView old) {
    super.didUpdateWidget(old);
    if (_autoFollow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final lines = widget.run.events;
    final framework = widget.run.command.framework;
    return Container(
      color: colors.background,
      // SelectionArea lets the user click-drag (or Shift+click) across
      // multiple log lines and Ctrl+C the entire selection — without it,
      // each line widget would be its own selection island.
      child: SelectionArea(
        child: ListView.builder(
          controller: _scroll,
          itemCount: lines.length,
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          itemBuilder: (_, i) {
            final ev = lines[i];
            if (ev is StdoutLine) {
              return _ConsoleLine(
                text: ev.text,
                error: false,
                framework: framework,
              );
            }
            if (ev is StderrLine) {
              return _ConsoleLine(
                text: ev.text,
                error: true,
                framework: framework,
              );
            }
            if (ev is Done) {
              return _ConsoleLine(
                text: '— exited with code ${ev.exitCode} —',
                error: ev.exitCode != 0,
                dim: true,
                framework: framework,
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }
}

class _ConsoleLine extends StatelessWidget {
  final String text;
  final bool error;
  final bool dim;
  final String framework;

  const _ConsoleLine({
    required this.text,
    required this.error,
    required this.framework,
    this.dim = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final base = GoogleFonts.jetBrainsMono(
      color: error
          ? Colors.red.shade300
          : (dim ? colors.textSecondary : colors.textPrimary),
      fontSize: 11.sp,
      height: 1.55,
    );

    if (text.isEmpty) {
      return Text(' ', style: base);
    }

    // For stderr / dim meta lines we don't run the colorizer — they're
    // already styled distinctively. Everything else (stdout) goes through
    // the framework-aware ANSI + heuristic pipeline.
    //
    // Selection across lines is provided by the SelectionArea wrapper in
    // _StreamView — these are plain Text.rich children so the parent
    // selection registrar can stitch them into one contiguous selection.
    final spans = (error || dim)
        ? [TextSpan(text: text, style: base)]
        : LogColorizer.spansFor(
            line: text,
            framework: framework,
            base: base,
          );

    return Text.rich(TextSpan(children: spans, style: base));
  }
}

/// Per-test parsed view. Click a failed test → expand to its captured output.
class _ParsedView extends StatefulWidget {
  final TestRun run;
  const _ParsedView({required this.run});

  @override
  State<_ParsedView> createState() => _ParsedViewState();
}

class _ParsedViewState extends State<_ParsedView> {
  final _expanded = <int>{};

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final results = widget.run.parsedResults;
    if (results.isEmpty) {
      return Center(
        child: Text(
          widget.run.status == TestRunStatus.running
              ? 'Waiting for first result…'
              : 'No parsed results — switch to Stream view in Settings.',
          style: GoogleFonts.lexend(
            color: colors.textSecondary,
            fontSize: 12.sp,
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: results.length,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      itemBuilder: (_, i) {
        final r = results[i];
        final (icon, color) = switch (r.status) {
          TestStatus.passed => (Iconsax.tick_circle_copy, Colors.green.shade400),
          TestStatus.failed => (Iconsax.close_circle_copy, Colors.red.shade400),
          TestStatus.skipped => (Iconsax.minus_cirlce_copy, Colors.orange.shade400),
          TestStatus.running => (Iconsax.refresh_circle_copy, colors.primary),
        };
        final expanded = _expanded.contains(i);

        return Padding(
          padding: EdgeInsets.symmetric(vertical: 2.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: r.output == null
                    ? null
                    : () => setState(() {
                          expanded
                              ? _expanded.remove(i)
                              : _expanded.add(i);
                        }),
                child: Row(
                  children: [
                    Icon(icon, size: 14.sp, color: color),
                    8.sW,
                    Expanded(
                      child: Text(
                        r.name,
                        style: GoogleFonts.lexend(
                          color: colors.textPrimary,
                          fontSize: 12.sp,
                        ),
                      ),
                    ),
                    if (r.durationMs != null) ...[
                      6.sW,
                      Text(
                        '${r.durationMs}ms',
                        style: GoogleFonts.lexend(
                          color: colors.textSecondary,
                          fontSize: 10.sp,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (expanded && r.output != null) ...[
                4.sH,
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(6.r),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    r.output!,
                    style: GoogleFonts.jetBrainsMono(
                      color: colors.textSecondary,
                      fontSize: 11.sp,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
