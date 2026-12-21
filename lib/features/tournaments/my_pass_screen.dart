import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../../models/registration.dart';

/// Lists the player's registrations as offline-scannable QR passes.
/// Embedded inside `MainShell`'s IndexedStack, so it has no AppBar.
class MyPassScreen extends StatefulWidget {
  const MyPassScreen({
    super.key,
    required this.session,
    this.refreshSignal = 0,
    this.onBrowseTournaments,
  });

  final AuthSession session;
  final int refreshSignal;
  final VoidCallback? onBrowseTournaments;

  @override
  State<MyPassScreen> createState() => _MyPassScreenState();
}

class _MyPassScreenState extends State<MyPassScreen> {
  List<Registration> _registrations = const [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _didInitialLoad = false;
  int _requestId = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitialLoad) {
      _didInitialLoad = true;
      _load(showSpinner: false); // _isLoading already starts true.
    }
  }

  @override
  void didUpdateWidget(covariant MyPassScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != oldWidget.refreshSignal ||
        widget.session.userId != oldWidget.session.userId) {
      _load(showSpinner: false);
    }
  }

  Future<void> _load({bool showSpinner = true}) async {
    final requestId = ++_requestId;
    if (showSpinner) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    final repo = RepositoriesScope.of(context).tournaments;
    try {
      final regs = await repo.getMyRegistrations();
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _registrations = regs;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e is AppException
            ? e.message
            : 'Could not load your passes. Please try again.';
      });
    }
  }

  Future<void> _copyToken(Registration reg) async {
    await Clipboard.setData(ClipboardData(text: reg.qrToken));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Pass token copied')));
  }

  Future<void> _enlargePass(Registration reg) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EnlargedPassDialog(registration: reg),
    );
    if (!mounted) return;
  }

  @override
  Widget build(BuildContext context) {
    final isOrganizer = widget.session.role == UserRole.organizer;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (isOrganizer) const _OrganizerTip(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final Widget content;
    if (_errorMessage != null) {
      content = _StateMessage(
        icon: Icons.cloud_off,
        iconColor: AppTheme.error,
        message: _errorMessage!,
        action: OutlinedButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      );
    } else if (_registrations.isEmpty) {
      final onBrowse = widget.onBrowseTournaments;
      content = _StateMessage(
        icon: Icons.qr_code_2,
        iconColor: AppTheme.primary,
        title: 'No QR Passes Yet',
        message: 'Register for a tournament to generate your single-use '
            'check-in pass.',
        action: onBrowse == null
            ? null
            : FilledButton.icon(
                onPressed: onBrowse,
                icon: const Icon(Icons.emoji_events_outlined),
                label: const Text('Browse Tournaments'),
              ),
      );
    } else {
      content = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _registrations.length,
        itemBuilder: (context, index) {
          final reg = _registrations[index];
          return _PassCard(
            key: ValueKey(reg.id),
            registration: reg,
            onEnlarge: () => _enlargePass(reg),
            onCopy: () => _copyToken(reg),
          );
        },
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: content,
    );
  }
}

class _PassCard extends StatelessWidget {
  const _PassCard({
    super.key,
    required this.registration,
    required this.onEnlarge,
    required this.onCopy,
  });

  final Registration registration;
  final VoidCallback onEnlarge;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final reg = registration;
    final textTheme = Theme.of(context).textTheme;
    final checkedInAt = reg.checkedInAt;
    final (label, color) = switch (reg.status) {
      RegistrationStatus.registered => ('Registered', AppTheme.primary),
      RegistrationStatus.checkedIn => ('Checked In', AppTheme.success),
      RegistrationStatus.cancelled => ('Cancelled', AppTheme.error),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  reg.tournamentTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              StatusBadge(label: label, color: color),
            ],
          ),
          const SizedBox(height: 10),
          _InfoRow(icon: Icons.person_outline, text: reg.playerDisplayName),
          const SizedBox(height: 4),
          _InfoRow(
            icon: Icons.event_available_outlined,
            text: 'Registered ${formatDateTime(reg.registeredAt)}',
          ),
          if (reg.status == RegistrationStatus.checkedIn &&
              checkedInAt != null) ...[
            const SizedBox(height: 4),
            _InfoRow(
              icon: Icons.verified_outlined,
              text: 'Checked in ${formatDateTime(checkedInAt)}',
              color: AppTheme.success,
            ),
          ],
          const SizedBox(height: 18),
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppTheme.radius),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // QR stays visible after check-in so it can be re-scanned
                  // on purpose to test the "Already checked in" result.
                  if (reg.status == RegistrationStatus.checkedIn) ...[
                    const _CheckedInCaption(),
                    const SizedBox(height: 10),
                  ],
                  QrImageView(
                    data: reg.qrToken,
                    version: QrVersions.auto,
                    size: 200,
                    backgroundColor: Colors.white,
                    gapless: true,
                    semanticsLabel:
                        'QR check-in pass for ${reg.tournamentTitle}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEnlarge,
                  icon: const Icon(Icons.open_in_full, size: 18),
                  label: const Text('Enlarge Pass'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy Token'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              _tokenPreview(reg.qrToken),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: AppTheme.textSecondary,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _tokenPreview(String token) =>
    token.length <= 8 ? token : '${token.substring(0, 8)}…';

class _CheckedInCaption extends StatelessWidget {
  const _CheckedInCaption();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.success,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, size: 16, color: Colors.white),
          SizedBox(width: 6),
          Text(
            'Checked In',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// High-contrast white dialog with a larger QR for scanning at arm's length.
class _EnlargedPassDialog extends StatelessWidget {
  const _EnlargedPassDialog({required this.registration});

  final Registration registration;

  @override
  Widget build(BuildContext context) {
    final reg = registration;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              reg.tournamentTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              reg.playerDisplayName,
              style: const TextStyle(color: Colors.black54),
            ),
            if (reg.status == RegistrationStatus.checkedIn) ...[
              const SizedBox(height: 10),
              const _CheckedInCaption(),
            ],
            const SizedBox(height: 14),
            QrImageView(
              data: reg.qrToken,
              version: QrVersions.auto,
              size: 260,
              backgroundColor: Colors.white,
              gapless: true,
              semanticsLabel: 'QR check-in pass for ${reg.tournamentTitle}',
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: Colors.black87),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrganizerTip extends StatelessWidget {
  const _OrganizerTip();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.5)),
      ),
      child: const Row(
        children: [
          Icon(Icons.qr_code_scanner, color: AppTheme.warning),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Organizer tip: Open any tournament you manage to launch the '
              'QR Pass Scanner.',
              style: TextStyle(color: AppTheme.textPrimary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
    this.color = AppTheme.textSecondary,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: TextStyle(color: color, fontSize: 13)),
        ),
      ],
    );
  }
}

/// Scrollable centered message so pull-to-refresh still works when empty.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.iconColor,
    required this.message,
    this.title,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final String message;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: iconColor.withValues(alpha: 0.12),
                    ),
                    child: Icon(icon, size: 40, color: iconColor),
                  ),
                  const SizedBox(height: 18),
                  if (title != null) ...[
                    Text(
                      title!,
                      textAlign: TextAlign.center,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: 20),
                    action!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
