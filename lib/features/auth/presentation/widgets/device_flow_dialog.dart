import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

/// Drives the GitHub Device Flow end-to-end:
///
///   1. POSTs `/login/device/code` and shows the resulting user code.
///   2. Opens the verification URL (`github.com/login/device`) in the
///      system browser and copies the code to the clipboard.
///   3. Polls `/login/oauth/access_token` until the user authorises.
///
/// Returns the access token on success, or `null` if the user cancels.
///
/// Use [runDeviceFlow] from anywhere with a [BuildContext] — this is the
/// drop-in replacement for the previous OAuth callback flow.
Future<String?> runDeviceFlow(
  BuildContext context,
  GitHubAuthService authService,
) async {
  return showDialog<String?>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _DeviceFlowDialog(authService: authService),
  );
}

class _DeviceFlowDialog extends StatefulWidget {
  final GitHubAuthService authService;
  const _DeviceFlowDialog({required this.authService});

  @override
  State<_DeviceFlowDialog> createState() => _DeviceFlowDialogState();
}

class _DeviceFlowDialogState extends State<_DeviceFlowDialog> {
  DeviceFlowStart? _flow;
  String? _error;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    widget.authService.cancelDeviceFlow();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final flow = await widget.authService.beginDeviceFlow();
      if (!mounted) return;
      setState(() => _flow = flow);

      // Auto-open verification URL + copy code so the user only has to paste.
      await _openVerificationUri(flow.verificationUri);
      await Clipboard.setData(ClipboardData(text: flow.userCode));
      if (mounted) setState(() => _copied = true);

      // Begin polling. `null` means the dialog was disposed mid-flight.
      final token = await widget.authService.pollForToken(flow);
      if (!mounted) return;
      Navigator.of(context).pop(token);
    } on DeviceFlowException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Authentication failed: $e');
    }
  }

  Future<void> _openVerificationUri(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _copyCode() async {
    final code = _flow?.userCode;
    if (code == null) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  void _cancel() {
    widget.authService.cancelDeviceFlow();
    Navigator.of(context).pop(null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Dialog(
      backgroundColor: colors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420.w),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                width: 56.w,
                height: 56.w,
                decoration: BoxDecoration(
                  color: colors.primary.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Iconsax.shield_tick,
                  size: 28.sp,
                  color: colors.primary,
                ),
              ),
              16.sH,
              Text(
                'Connect to GitHub',
                style: GoogleFonts.lexend(
                  color: colors.textPrimary,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              8.sH,
              if (_error != null)
                _ErrorBlock(message: _error!, onRetry: () {
                  setState(() {
                    _error = null;
                    _flow = null;
                    _copied = false;
                  });
                  _start();
                })
              else if (_flow == null)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.h),
                  child: Column(
                    children: [
                      SizedBox(
                        width: 28.sp,
                        height: 28.sp,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: colors.primary,
                        ),
                      ),
                      12.sH,
                      Text(
                        'Requesting a device code…',
                        style: GoogleFonts.lexend(
                          color: colors.textSecondary,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ),
                )
              else
                _CodeBlock(
                  flow: _flow!,
                  copied: _copied,
                  onCopy: _copyCode,
                  onOpen: () => _openVerificationUri(_flow!.verificationUri),
                ),
              16.sH,
              TextButton(
                onPressed: _cancel,
                child: Text(
                  'Cancel',
                  style: GoogleFonts.lexend(
                    color: colors.textSecondary,
                    fontSize: 13.sp,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CodeBlock extends StatelessWidget {
  final DeviceFlowStart flow;
  final bool copied;
  final VoidCallback onCopy;
  final VoidCallback onOpen;

  const _CodeBlock({
    required this.flow,
    required this.copied,
    required this.onCopy,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final url = flow.verificationUri.replaceAll(RegExp(r'^https?://'), '');

    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Enter this code on ',
                style: GoogleFonts.lexend(
                  color: colors.textSecondary,
                  fontSize: 12.sp,
                ),
              ),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: GestureDetector(
                  onTap: onOpen,
                  child: Text(
                    url,
                    style: GoogleFonts.lexend(
                      color: colors.primary,
                      fontSize: 12.sp,
                      decoration: TextDecoration.underline,
                      decorationColor: colors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        12.sH,
        // The code itself, broken into per-character cells like Electron.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6.w,
          children: flow.userCode.split('').map((ch) {
            if (ch == '-') {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 2.w),
                child: Text(
                  '-',
                  style: GoogleFonts.lexend(
                    color: colors.textSecondary,
                    fontSize: 18.sp,
                  ),
                ),
              );
            }
            return Container(
              width: 30.w,
              height: 38.h,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: BorderRadius.circular(6.r),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                ch,
                style: GoogleFonts.sourceCodePro(
                  color: colors.textPrimary,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
            );
          }).toList(),
        ),
        12.sH,
        // Copy button — toggles to "Copied" + check.
        TextButton.icon(
          onPressed: onCopy,
          style: TextButton.styleFrom(
            foregroundColor:
                copied ? Colors.green.shade400 : colors.textSecondary,
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
          ),
          icon: Icon(
            copied ? Iconsax.tick_circle : Iconsax.copy,
            size: 14.sp,
          ),
          label: Text(
            copied ? 'Copied' : 'Copy code',
            style: GoogleFonts.lexend(fontSize: 11.sp),
          ),
        ),
        4.sH,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 12.sp,
              height: 12.sp,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: colors.primary,
              ),
            ),
            8.sW,
            Text(
              'Waiting for authorisation…',
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 11.sp,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBlock({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: Colors.red.shade400.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(color: Colors.red.shade400.withOpacity(0.3)),
          ),
          child: Text(
            message,
            style: GoogleFonts.lexend(
              color: Colors.red.shade300,
              fontSize: 12.sp,
              height: 1.5,
            ),
          ),
        ),
        12.sH,
        ElevatedButton.icon(
          onPressed: onRetry,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
          ),
          icon: Icon(Iconsax.refresh, size: 14.sp),
          label: Text(
            'Try again',
            style: GoogleFonts.lexend(fontSize: 12.sp),
          ),
        ),
      ],
    );
  }
}
