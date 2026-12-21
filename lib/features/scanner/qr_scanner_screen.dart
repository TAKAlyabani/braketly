import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../models/check_in_result.dart';
import '../../models/enums.dart';

/// Organizer QR check-in scanner. Pushed with `Navigator.push`; pops with
/// `true` when at least one player was checked in during this session.
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({
    super.key,
    required this.tournamentId,
    required this.tournamentTitle,
  });

  final String tournamentId;
  final String tournamentTitle;

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

enum _SheetAction { scanNext, done }

class _QrScannerScreenState extends State<QrScannerScreen>
    with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    facing: CameraFacing.back,
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );

  bool _isHandlingScan = false;
  bool _didCheckInAny = false;
  bool _isSheetOpen = false;
  bool _isDisposed = false;
  int _sessionCheckInCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Skip while the permission prompt is up (it also makes the app
    // inactive) so we don't fight the initial start.
    if (_isDisposed || !_controller.value.hasCameraPermission) return;

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        _safeStop();
      case AppLifecycleState.resumed:
        // A result sheet or manual-entry dialog owns the camera state.
        if (!_isSheetOpen && !_isHandlingScan) _safeStart();
      case AppLifecycleState.detached:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // Camera helpers (start/stop can race on simulators; never crash on them)
  // ---------------------------------------------------------------------------

  Future<void> _safeStart() async {
    if (_isDisposed || _controller.value.isStarting) return;
    try {
      await _controller.start();
    } catch (_) {
      // Errors surface through the controller state -> errorBuilder.
    }
  }

  Future<void> _safeStop() async {
    if (_isDisposed) return;
    try {
      await _controller.stop();
    } catch (_) {
      // Ignore stop races.
    }
  }

  // ---------------------------------------------------------------------------
  // Scan handling
  // ---------------------------------------------------------------------------

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isHandlingScan) return;

    String? rawValue;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        rawValue = value;
        break;
      }
    }
    if (rawValue == null) return;

    _isHandlingScan = true;
    await _safeStop();
    if (!mounted) return;
    await _processToken(rawValue);
  }

  Future<void> _openManualEntry() async {
    if (_isHandlingScan) return;
    _isHandlingScan = true;

    final token = await showDialog<String>(
      context: context,
      builder: (_) => const _ManualTokenDialog(),
    );
    if (!mounted) return;

    if (token == null || token.trim().isEmpty) {
      _isHandlingScan = false;
      return;
    }
    await _safeStop();
    if (!mounted) return;
    await _processToken(token.trim());
  }

  Future<void> _processToken(String token) async {
    final repo = RepositoriesScope.of(context).tournaments;

    CheckInResult result;
    try {
      result = await repo.checkInByQrToken(
        tournamentId: widget.tournamentId,
        qrToken: token,
      );
    } on AppException catch (e) {
      result = CheckInResult(success: false, message: e.message);
    } catch (_) {
      result = const CheckInResult(
        success: false,
        message: 'Check-in failed. Please try again.',
      );
    }
    if (!mounted) return;

    if (result.success) {
      await HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() {
        _sessionCheckInCount++;
        _didCheckInAny = true;
      });
    } else {
      await HapticFeedback.heavyImpact();
      if (!mounted) return;
    }

    _isSheetOpen = true;
    final action = await showModalBottomSheet<_SheetAction>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ResultSheet(result: result),
    );
    _isSheetOpen = false;
    if (!mounted) return;

    if (action == _SheetAction.done) {
      Navigator.of(context).pop(_didCheckInAny);
      return;
    }

    // Scan Next (or the sheet was closed with system back).
    _isHandlingScan = false;
    await _safeStart();
    if (!mounted) return;
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_didCheckInAny);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Scan Pass',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                widget.tournamentTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (context, state, _) {
                final icon = switch (state.torchState) {
                  TorchState.on => Icons.flash_on,
                  TorchState.off => Icons.flash_off,
                  TorchState.auto => Icons.flash_auto,
                  TorchState.unavailable => null,
                };
                if (icon == null) return const SizedBox.shrink();
                return IconButton(
                  tooltip: 'Toggle torch',
                  icon: Icon(
                    icon,
                    color: state.torchState == TorchState.on
                        ? AppTheme.warning
                        : null,
                  ),
                  onPressed: state.isRunning ? _toggleTorch : null,
                );
              },
            ),
            IconButton(
              tooltip: 'Enter token manually',
              icon: const Icon(Icons.keyboard),
              onPressed: _openManualEntry,
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    // This screen manages lifecycle itself (see observer).
                    useAppLifecycleState: false,
                    errorBuilder: (context, error) => _CameraErrorView(
                      error: error,
                      onManualEntry: _openManualEntry,
                      onRetry: _safeStart,
                    ),
                    placeholderBuilder: (context) => const ColoredBox(
                      color: Colors.black,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                  ValueListenableBuilder<MobileScannerState>(
                    valueListenable: _controller,
                    builder: (context, state, _) => state.error == null
                        ? const IgnorePointer(child: _ScanReticle())
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            _BottomBar(
              count: _sessionCheckInCount,
              onManualEntry: _openManualEntry,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      // Torch not available right now; ignore.
    }
  }
}

// -----------------------------------------------------------------------------
// Overlay & bars
// -----------------------------------------------------------------------------

class _ScanReticle extends StatelessWidget {
  const _ScanReticle();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = (constraints.biggest.shortestSide * 0.68).clamp(
          180.0,
          300.0,
        );
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: side,
              height: side,
              child: CustomPaint(painter: _CornerBracketsPainter()),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                "Align player's Braketly QR pass inside the frame",
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.primary
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 28.0;
    final w = size.width;
    final h = size.height;

    final path = Path()
      // Top-left
      ..moveTo(0, len)
      ..lineTo(0, 0)
      ..lineTo(len, 0)
      // Top-right
      ..moveTo(w - len, 0)
      ..lineTo(w, 0)
      ..lineTo(w, len)
      // Bottom-right
      ..moveTo(w, h - len)
      ..lineTo(w, h)
      ..lineTo(w - len, h)
      // Bottom-left
      ..moveTo(len, h)
      ..lineTo(0, h)
      ..lineTo(0, h - len);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.count, required this.onManualEntry});

  final int count;
  final VoidCallback onManualEntry;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              const Icon(Icons.how_to_reg, size: 18, color: AppTheme.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Checked in this session: $count',
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onManualEntry,
                icon: const Icon(Icons.keyboard, size: 18),
                label: const Text('Enter Token Manually'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  const _CameraErrorView({
    required this.error,
    required this.onManualEntry,
    required this.onRetry,
  });

  final MobileScannerException error;
  final VoidCallback onManualEntry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (
      IconData icon,
      String title,
      String message,
    ) = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => (
        Icons.no_photography_outlined,
        'Camera access needed',
        'Camera permission denied. Enable it in phone Settings, or enter '
            'the pass token manually.',
      ),
      // v7 reports "no camera found" (common on emulators) as unsupported.
      MobileScannerErrorCode.unsupported => (
        Icons.videocam_off_outlined,
        'No camera found',
        'No usable camera was found on this device (common on emulators). '
            'Enter the pass token manually instead.',
      ),
      _ => (
        Icons.error_outline,
        'Camera unavailable',
        'The camera could not be started. Try again, or enter the pass '
            'token manually.',
      ),
    };

    return ColoredBox(
      color: AppTheme.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(AppTheme.radius),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 44, color: AppTheme.error),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onManualEntry,
                      icon: const Icon(Icons.keyboard),
                      label: const Text('Enter Token Manually'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry Camera'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Dialogs & sheets
// -----------------------------------------------------------------------------

class _ManualTokenDialog extends StatefulWidget {
  const _ManualTokenDialog();

  @override
  State<_ManualTokenDialog> createState() => _ManualTokenDialogState();
}

class _ManualTokenDialogState extends State<_ManualTokenDialog> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _text.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enter Pass Token'),
      content: TextField(
        controller: _text,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontFamily: 'monospace'),
        decoration: const InputDecoration(
          hintText: 'Paste or type the QR pass token',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _text,
          builder: (context, value, _) => FilledButton(
            onPressed: value.text.trim().isEmpty ? null : _submit,
            child: const Text('Check In'),
          ),
        ),
      ],
    );
  }
}

class _ResultSheet extends StatelessWidget {
  const _ResultSheet({required this.result});

  final CheckInResult result;

  @override
  Widget build(BuildContext context) {
    final isAlreadyCheckedIn =
        !result.success && result.status == RegistrationStatus.checkedIn;
    final (IconData icon, Color color, String headline) = result.success
        ? (Icons.check_circle, AppTheme.success, 'Checked in successfully')
        : isAlreadyCheckedIn
        ? (Icons.warning_amber_rounded, AppTheme.warning, 'Already checked in')
        : (Icons.cancel, AppTheme.error, 'Check-in rejected');
    final showPlayer = result.success || isAlreadyCheckedIn;
    final playerName = result.playerDisplayName;
    final checkedInAt = result.checkedInAt;

    // System back closes the sheet with null, handled like "Scan Next".
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: color),
            const SizedBox(height: 12),
            Text(
              headline,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (showPlayer && playerName != null && playerName.isNotEmpty)
              Text(
                playerName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (showPlayer && checkedInAt != null) ...[
              const SizedBox(height: 4),
              Text(
                isAlreadyCheckedIn
                    ? 'Originally checked in ${formatDateTime(checkedInAt)}'
                    : 'Checked in ${formatDateTime(checkedInAt)}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
            ],
            if (!showPlayer)
              Text(
                result.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 15,
                ),
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop(_SheetAction.done),
                    child: const Text('Done'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pop(_SheetAction.scanNext),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scan Next'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
