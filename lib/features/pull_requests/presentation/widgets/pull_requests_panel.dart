import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/pull_requests/domain/models/pr_comment_model.dart';
import 'package:velocity/features/pull_requests/domain/models/pull_request_model.dart';
import 'package:velocity/features/pull_requests/presentation/providers/pull_request_providers.dart';

/// Full-screen panel showing GitHub pull requests.
class PullRequestsPanel extends ConsumerWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const PullRequestsPanel({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    final prsAsync = ref.watch(pullRequestsProvider(projectPath));
    final currentFilter = ref.watch(prFilterProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Row(
            children: [
              IconButton(
                icon: Icon(
                  Iconsax.arrow_left_copy,
                  color: colors.textPrimary,
                ),
                onPressed: onBack,
                tooltip: 'Back to Overview',
              ),
              12.sW,
              Icon(Iconsax.arrow_swap_horizontal_copy, size: 22.sp, color: colors.primary),
              10.sW,
              Text(
                'Pull Requests',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              // Filter tabs
              _buildFilterTabs(context, ref, currentFilter),
              16.sW,
              IconButton(
                icon: Icon(
                  Iconsax.refresh_copy,
                  color: colors.textSecondary,
                  size: 18.sp,
                ),
                tooltip: 'Refresh',
                onPressed: () =>
                    ref.invalidate(pullRequestsProvider(projectPath)),
              ),
              12.sW,
              Text(
                projectName,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.border),

        // Body
        Expanded(
          child: prsAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: colors.primary),
            ),
            error: (e, _) => _buildErrorState(context, ref, e),
            data: (prs) => prs.isEmpty
                ? _buildEmptyState(context, currentFilter)
                : _buildPrList(context, prs),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterTabs(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) {
    final colors = context.semanticColors;
    const filters = ['open', 'closed', 'all'];

    return Container(
      decoration: BoxDecoration(
        color: colors.hoverBackground,
        borderRadius: BorderRadius.circular(8.r),
      ),
      padding: EdgeInsets.all(3.r),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: filters.map((f) {
          final isActive = f == current;
          return GestureDetector(
            onTap: () =>
                ref.read(prFilterProvider.notifier).state = f,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
              decoration: BoxDecoration(
                color: isActive ? colors.cardBackground : Colors.transparent,
                borderRadius: BorderRadius.circular(6.r),
                border: isActive
                    ? Border.all(color: colors.border)
                    : null,
              ),
              child: Text(
                f[0].toUpperCase() + f.substring(1),
                style: GoogleFonts.lexend(
                  color: isActive ? colors.textPrimary : colors.textSecondary,
                  fontSize: 12.sp,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, WidgetRef ref, Object error) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Iconsax.warning_2_copy,
            size: 48.sp,
            color: Colors.orange.shade400,
          ),
          16.sH,
          Text(
            'Failed to load pull requests',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            error.toString().replaceAll('Exception: ', ''),
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 12.sp,
            ),
            textAlign: TextAlign.center,
          ),
          16.sH,
          TextButton.icon(
            onPressed: () =>
                ref.invalidate(pullRequestsProvider(projectPath)),
            icon: Icon(Iconsax.refresh_copy, size: 16.sp),
            label: Text('Retry', style: GoogleFonts.lexend(fontSize: 13.sp)),
            style: TextButton.styleFrom(foregroundColor: colors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, String filter) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Iconsax.arrow_swap_horizontal_copy,
            size: 64.sp,
            color: colors.textSecondary.withValues(alpha: 0.4),
          ),
          20.sH,
          Text(
            'No Pull Requests',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            filter == 'all'
                ? 'This repository has no pull requests yet.'
                : 'No $filter pull requests found.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 13.sp,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrList(BuildContext context, List<PullRequestModel> prs) {
    return ListView.separated(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
      itemCount: prs.length,
      separatorBuilder: (_, _) => 8.sH,
      itemBuilder: (context, index) =>
          _PrTile(projectPath: projectPath, pr: prs[index]),
    );
  }

  Widget _buildPrItem(
    BuildContext context,
    PullRequestModel pr, {
    bool expanded = false,
    VoidCallback? onToggle,
    Widget? expandedBody,
  }) {
    final colors = context.semanticColors;

    final (stateColor, stateIcon) = switch (pr.state) {
      PrState.open => pr.draft
          ? (Colors.grey.shade500, Iconsax.arrow_swap_horizontal_copy)
          : (Colors.green.shade400, Iconsax.arrow_swap_horizontal_copy),
      PrState.merged => (Colors.purple.shade400, Iconsax.arrow_swap_horizontal_copy),
      PrState.closed => (Colors.red.shade400, Iconsax.close_circle_copy),
    };

    return InkWell(
      onTap: onToggle ?? () => _openUrl(pr.htmlUrl),
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(stateIcon, size: 18.sp, color: stateColor),
                10.sW,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: pr.title,
                                    style: GoogleFonts.lexend(
                                      color: colors.textPrimary,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' #${pr.number}',
                                    style: GoogleFonts.lexend(
                                      color: colors.textSecondary,
                                      fontSize: 13.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          8.sW,
                          // State badge
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 3.h,
                            ),
                            decoration: BoxDecoration(
                              color: stateColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(
                                color: stateColor.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              pr.stateLabel,
                              style: GoogleFonts.lexend(
                                color: stateColor,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      8.sH,
                      // Branch info
                      Row(
                        children: [
                          Icon(
                            Iconsax.hierarchy,
                            size: 12.sp,
                            color: colors.textSecondary,
                          ),
                          4.sW,
                          Flexible(
                            child: Text(
                              '${pr.headBranch} → ${pr.baseBranch}',
                              style: GoogleFonts.sourceCodePro(
                                color: colors.textSecondary,
                                fontSize: 11.sp,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      8.sH,
                      // Meta row
                      Row(
                        children: [
                          // Author
                          CircleAvatar(
                            radius: 8.r,
                            foregroundImage: NetworkImage(pr.author.avatarUrl),
                            onForegroundImageError: (_, _) {},
                            backgroundColor: colors.hoverBackground,
                            child: Text(
                              pr.author.login.isNotEmpty
                                  ? pr.author.login[0].toUpperCase()
                                  : '?',
                              style: TextStyle(fontSize: 8.sp),
                            ),
                          ),
                          4.sW,
                          Text(
                            pr.author.login,
                            style: GoogleFonts.lexend(
                              color: colors.textSecondary,
                              fontSize: 11.sp,
                            ),
                          ),
                          12.sW,
                          // Time
                          Icon(
                            Iconsax.clock,
                            size: 12.sp,
                            color: colors.textSecondary,
                          ),
                          4.sW,
                          Text(
                            timeago.format(pr.updatedAt ?? pr.createdAt),
                            style: GoogleFonts.lexend(
                              color: colors.textSecondary,
                              fontSize: 11.sp,
                            ),
                          ),
                          if (pr.comments > 0) ...[
                            12.sW,
                            Icon(
                              Iconsax.message,
                              size: 12.sp,
                              color: colors.textSecondary,
                            ),
                            4.sW,
                            Text(
                              '${pr.comments}',
                              style: GoogleFonts.lexend(
                                color: colors.textSecondary,
                                fontSize: 11.sp,
                              ),
                            ),
                          ],
                          // Reviewers
                          if (pr.reviewers.isNotEmpty) ...[
                            12.sW,
                            Icon(
                              Iconsax.people,
                              size: 12.sp,
                              color: colors.textSecondary,
                            ),
                            4.sW,
                            Text(
                              pr.reviewers.map((r) => r.login).join(', '),
                              style: GoogleFonts.lexend(
                                color: colors.textSecondary,
                                fontSize: 11.sp,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                      // Labels
                      if (pr.labels.isNotEmpty) ...[
                        8.sH,
                        Wrap(
                          spacing: 6.w,
                          runSpacing: 4.h,
                          children: pr.labels
                              .map((l) => _buildLabel(context, l))
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                8.sW,
                // External link button — kept clickable so opening on GitHub
                // is still one tap away.
                IconButton(
                  iconSize: 14.sp,
                  padding: EdgeInsets.all(4.w),
                  constraints: const BoxConstraints(),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _openUrl(pr.htmlUrl),
                  tooltip: 'Open on GitHub',
                  icon: Icon(
                    Iconsax.export_3,
                    color: colors.textSecondary,
                  ),
                ),
                4.sW,
                Icon(
                  expanded
                      ? Iconsax.arrow_up_2_copy
                      : Iconsax.arrow_down_1_copy,
                  size: 14.sp,
                  color: colors.textSecondary,
                ),
              ],
            ),
            if (expanded && expandedBody != null) ...[
              12.sH,
              Divider(height: 1, color: colors.border),
              12.sH,
              expandedBody,
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(BuildContext context, PrLabel label) {
    // Parse hex color from GitHub label
    final colorInt = int.tryParse(label.color, radix: 16) ?? 0x888888;
    final color = Color(0xFF000000 | colorInt);
    // Use white or black text depending on luminance
    final textColor =
        color.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Text(
        label.name,
        style: GoogleFonts.lexend(
          color: textColor,
          fontSize: 10.sp,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}

/// Stateful tile that toggles to reveal the PR description, conversation
/// comments, and inline review comments. Comments are fetched on first
/// expand and kept by Riverpod.
class _PrTile extends ConsumerStatefulWidget {
  final String projectPath;
  final PullRequestModel pr;

  const _PrTile({required this.projectPath, required this.pr});

  @override
  ConsumerState<_PrTile> createState() => _PrTileState();
}

class _PrTileState extends ConsumerState<_PrTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    // Reach into the parent panel to reuse its tile renderer (so layout
    // tweaks stay in one place).
    final panel = context.findAncestorWidgetOfExactType<PullRequestsPanel>();
    final pr = widget.pr;

    return _PullRequestsPanelInternalTileBuilder(
      panel: panel,
      pr: pr,
      expanded: _expanded,
      onToggle: () => setState(() => _expanded = !_expanded),
      expandedBody: _expanded
          ? _PrExpandedBody(
              projectPath: widget.projectPath,
              pr: pr,
            )
          : null,
    );
  }
}

/// Tiny shim widget that calls into [PullRequestsPanel._buildPrItem] with the
/// expanded params. Keeps the rendering logic in the panel where the
/// existing styles live.
class _PullRequestsPanelInternalTileBuilder extends StatelessWidget {
  final PullRequestsPanel? panel;
  final PullRequestModel pr;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget? expandedBody;

  const _PullRequestsPanelInternalTileBuilder({
    required this.panel,
    required this.pr,
    required this.expanded,
    required this.onToggle,
    required this.expandedBody,
  });

  @override
  Widget build(BuildContext context) {
    if (panel != null) {
      return panel!._buildPrItem(
        context,
        pr,
        expanded: expanded,
        onToggle: onToggle,
        expandedBody: expandedBody,
      );
    }
    // Fallback (panel not in tree — shouldn't happen): a minimal tile.
    return ListTile(title: Text(pr.title), subtitle: Text('#${pr.number}'));
  }
}

/// Body shown beneath the PR title when expanded — description + comments.
class _PrExpandedBody extends ConsumerWidget {
  final String projectPath;
  final PullRequestModel pr;

  const _PrExpandedBody({required this.projectPath, required this.pr});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    final commentsAsync = ref.watch(
      prCommentsProvider(PrCommentsKey(projectPath, pr.number)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Description
        if ((pr.body ?? '').trim().isNotEmpty) ...[
          Text(
            'Description',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          6.sH,
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: colors.border),
            ),
            child: SelectableText(
              pr.body!.trim(),
              style: GoogleFonts.lexend(
                color: colors.textPrimary,
                fontSize: 12.sp,
                height: 1.5,
              ),
            ),
          ),
          12.sH,
        ],

        // Comments
        commentsAsync.when(
          loading: () => Padding(
            padding: EdgeInsets.symmetric(vertical: 12.h),
            child: Row(
              children: [
                SizedBox(
                  width: 14.sp,
                  height: 14.sp,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.primary,
                  ),
                ),
                10.sW,
                Text(
                  'Loading comments…',
                  style: GoogleFonts.lexend(
                    color: colors.textSecondary,
                    fontSize: 12.sp,
                  ),
                ),
              ],
            ),
          ),
          error: (e, _) => Text(
            'Couldn\'t load comments: $e',
            style: GoogleFonts.lexend(
              color: Colors.red.shade400,
              fontSize: 12.sp,
            ),
          ),
          data: (bundle) =>
              _CommentsSection(conversation: bundle.conversation, review: bundle.review),
        ),
      ],
    );
  }
}

/// Renders the conversation comments + inline review comments grouped per file.
class _CommentsSection extends StatelessWidget {
  final List<PrIssueComment> conversation;
  final List<PrReviewComment> review;

  const _CommentsSection({required this.conversation, required this.review});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final total = conversation.length + review.length;

    if (total == 0) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: Row(
          children: [
            Icon(Iconsax.message, size: 14.sp, color: colors.textSecondary),
            8.sW,
            Text(
              'No comments yet.',
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 12.sp,
              ),
            ),
          ],
        ),
      );
    }

    // Group review comments by file path.
    final inlineByFile = <String, List<PrReviewComment>>{};
    for (final c in review) {
      inlineByFile.putIfAbsent(c.path, () => []).add(c);
    }
    for (final list in inlineByFile.values) {
      list.sort((a, b) {
        final aLine = a.line ?? a.originalLine ?? 0;
        final bLine = b.line ?? b.originalLine ?? 0;
        final byLine = aLine.compareTo(bLine);
        return byLine != 0 ? byLine : a.id.compareTo(b.id);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (conversation.isNotEmpty) ...[
          Text(
            'Conversation',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          8.sH,
          ...conversation.map((c) => _IssueCommentTile(comment: c)),
          12.sH,
        ],
        if (inlineByFile.isNotEmpty) ...[
          Text(
            'Inline review comments',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          8.sH,
          ...inlineByFile.entries
              .map((e) => _FileReviewBlock(file: e.key, comments: e.value)),
        ],
      ],
    );
  }
}

class _IssueCommentTile extends StatelessWidget {
  final PrIssueComment comment;
  const _IssueCommentTile({required this.comment});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 9.r,
                foregroundImage: NetworkImage(comment.userAvatarUrl),
                onForegroundImageError: (_, _) {},
                backgroundColor: colors.hoverBackground,
              ),
              8.sW,
              Text(
                comment.userLogin,
                style: GoogleFonts.lexend(
                  color: colors.textPrimary,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              8.sW,
              Text(
                'commented ${timeago.format(comment.createdAt)}',
                style: GoogleFonts.lexend(
                  color: colors.textSecondary,
                  fontSize: 11.sp,
                ),
              ),
            ],
          ),
          8.sH,
          SelectableText(
            comment.body,
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 12.sp,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _FileReviewBlock extends StatelessWidget {
  final String file;
  final List<PrReviewComment> comments;
  const _FileReviewBlock({required this.file, required this.comments});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // File header
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: colors.hoverBackground,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(8.r),
                topRight: Radius.circular(8.r),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    file,
                    style: GoogleFonts.sourceCodePro(
                      color: colors.textPrimary,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${comments.length} ${comments.length == 1 ? 'comment' : 'comments'}',
                  style: GoogleFonts.lexend(
                    color: colors.textSecondary,
                    fontSize: 10.sp,
                  ),
                ),
              ],
            ),
          ),
          // Comments
          ...comments.asMap().entries.map((e) {
            final idx = e.key;
            final c = e.value;
            return Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                border: idx == 0
                    ? null
                    : Border(top: BorderSide(color: colors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 8.r,
                        foregroundImage: NetworkImage(c.userAvatarUrl),
                        onForegroundImageError: (_, _) {},
                        backgroundColor: colors.hoverBackground,
                      ),
                      6.sW,
                      Text(
                        c.userLogin,
                        style: GoogleFonts.lexend(
                          color: colors.textPrimary,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      8.sW,
                      Text(
                        '· ${c.lineLabel} · ${timeago.format(c.createdAt)}',
                        style: GoogleFonts.lexend(
                          color: colors.textSecondary,
                          fontSize: 10.sp,
                        ),
                      ),
                    ],
                  ),
                  if (c.diffHunk.isNotEmpty) ...[
                    6.sH,
                    Container(
                      width: double.infinity,
                      constraints: BoxConstraints(maxHeight: 120.h),
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(6.r),
                        border: Border.all(color: colors.border),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Text(
                          c.diffHunk,
                          style: GoogleFonts.sourceCodePro(
                            color: colors.textSecondary,
                            fontSize: 10.sp,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                  6.sH,
                  SelectableText(
                    c.body,
                    style: GoogleFonts.lexend(
                      color: colors.textPrimary,
                      fontSize: 12.sp,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
