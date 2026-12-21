import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/loading_button.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../../models/registration.dart';
import '../../models/tournament.dart';
import '../scanner/qr_scanner_screen.dart';
import 'tournament_form_screen.dart';

/// Organizer id used by seeded tournaments (any organizer may manage them).
const String _seedOrganizerId = 'seed-organizer';

bool canManageTournament(Tournament t, AuthSession session) =>
    session.role == UserRole.organizer &&
    (t.organizerId == session.userId || t.organizerId == _seedOrganizerId);

/// Game badge shared by the tournament list and detail screens.
class GameBadge extends StatelessWidget {
  const GameBadge({super.key, required this.game});

  /// A [GameProvider] `.name` as stored on [Tournament.game].
  final String game;

  @override
  Widget build(BuildContext context) {
    final provider = game.toEnumOr(GameProvider.values, GameProvider.riotLol);
    final isRiot = provider == GameProvider.riotLol;
    return StatusBadge(
      label: isRiot ? 'League of Legends' : 'Dota 2',
      color: isRiot ? AppTheme.primary : const Color(0xFFE8804A),
    );
  }
}

/// Subtle, display-only tournament format chip.
class FormatChip extends StatelessWidget {
  const FormatChip({super.key, required this.format});

  final TournamentFormat format;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.account_tree_outlined,
            size: 13,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(width: 5),
          Text(
            format.label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class TournamentDetailScreen extends StatefulWidget {
  const TournamentDetailScreen({
    super.key,
    required this.tournamentId,
    required this.session,
    this.onChanged,
  });

  final String tournamentId;
  final AuthSession session;
  final VoidCallback? onChanged;

  @override
  State<TournamentDetailScreen> createState() => _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends State<TournamentDetailScreen> {
  Tournament? _tournament;
  List<Registration> _registrations = const [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _isRegistering = false;
  bool _isDeleting = false;
  bool _didInitialLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitialLoad) {
      _didInitialLoad = true;
      _load(showSpinner: false); // _isLoading already starts true.
    }
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    final repo = RepositoriesScope.of(context).tournaments;
    try {
      final tournament = await repo.getTournamentById(widget.tournamentId);
      final registrations =
          await repo.getTournamentRegistrations(widget.tournamentId);
      if (!mounted) return;
      setState(() {
        _tournament = tournament;
        _registrations = registrations;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e is AppException
            ? e.message
            : 'Could not load tournament. Please try again.';
      });
    }
  }

  Registration? get _myRegistration {
    for (final r in _registrations) {
      if (r.userId == widget.session.userId &&
          r.status != RegistrationStatus.cancelled) {
        return r;
      }
    }
    return null;
  }

  Future<void> _register() async {
    setState(() => _isRegistering = true);
    final repo = RepositoriesScope.of(context).tournaments;
    try {
      await repo.registerForTournament(widget.tournamentId);
      if (!mounted) return;
      await _load(showSpinner: false);
      if (!mounted) return;
      setState(() => _isRegistering = false);
      widget.onChanged?.call();
      _showSnack('Registered! Your QR pass is in the My Pass tab.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isRegistering = false);
      _showError(e);
    }
  }

  Future<void> _openScanner(Tournament tournament) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => QrScannerScreen(
          tournamentId: tournament.id,
          tournamentTitle: tournament.title,
        ),
      ),
    );
    if (!mounted) return;
    // Always refresh: a check-in may have happened even if the scanner was
    // closed with system back.
    await _load(showSpinner: false);
    if (!mounted) return;
    widget.onChanged?.call();
  }

  Future<void> _copyToken(String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (!mounted) return;
    _showSnack('Pass token copied');
  }

  Future<void> _edit(Tournament tournament) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TournamentFormScreen(existingTournament: tournament),
      ),
    );
    if (!mounted) return;
    if (changed == true) {
      await _load(showSpinner: false);
      if (!mounted) return;
      widget.onChanged?.call();
      _showSnack('Tournament updated');
    }
  }

  Future<void> _delete(Tournament tournament) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete tournament?'),
        content: Text(
          '"${tournament.title}" and all of its registrations will be '
          'permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _isDeleting = true);
    final repo = RepositoriesScope.of(context).tournaments;
    try {
      await repo.deleteTournament(tournament.id);
      if (!mounted) return;
      widget.onChanged?.call();
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      _showError(e);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppTheme.error : null,
        ),
      );
  }

  void _showError(Object e) => _showSnack(
        e is AppException ? e.message : 'Something went wrong. Please try again.',
        isError: true,
      );

  @override
  Widget build(BuildContext context) {
    final tournament = _tournament;
    final canManage =
        tournament != null && canManageTournament(tournament, widget.session);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tournament'),
        actions: [
          if (canManage) ...[
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _isDeleting ? null : () => _edit(tournament),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: _isDeleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.error,
                      ),
                    )
                  : const Icon(Icons.delete_outline, color: AppTheme.error),
              onPressed: _isDeleting ? null : () => _delete(tournament),
            ),
          ],
        ],
      ),
      body: _buildBody(canManage),
    );
  }

  Widget _buildBody(bool canManage) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final tournament = _tournament;
    if (_errorMessage != null || tournament == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppTheme.error),
              const SizedBox(height: 14),
              Text(
                _errorMessage ?? 'Tournament not found.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _HeaderCard(tournament: tournament),
          const SizedBox(height: 16),
          _buildRegistrationSection(tournament),
          if (canManage) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _isDeleting ? null : () => _openScanner(tournament),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text(
                  'Scan Passes',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _buildRoster(),
          ],
        ],
      ),
    );
  }

  Widget _buildRegistrationSection(Tournament tournament) {
    final mine = _myRegistration;
    if (mine != null) {
      final token = mine.qrToken;
      final preview = token.length > 8 ? '${token.substring(0, 8)}…' : token;
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.success.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(color: AppTheme.success.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified, color: AppTheme.success),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "You're registered · Open the My Pass tab to view your "
                    'QR pass',
                    style: TextStyle(
                      color: AppTheme.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pass token: $preview',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Copy Token',
              icon: const Icon(Icons.copy, size: 20),
              color: AppTheme.success,
              onPressed: () => _copyToken(token),
            ),
          ],
        ),
      );
    }

    if (tournament.isFull) {
      return const LoadingButton(label: 'Tournament Full', onPressed: null);
    }

    return LoadingButton(
      label: 'Register Now',
      isLoading: _isRegistering,
      onPressed: _isDeleting ? null : _register,
    );
  }

  Widget _buildRoster() {
    final textTheme = Theme.of(context).textTheme;
    final roster = _registrations
        .where((r) => r.status != RegistrationStatus.cancelled)
        .toList();
    final checkedIn =
        roster.where((r) => r.status == RegistrationStatus.checkedIn).length;
    final attendance = roster.isEmpty ? 0.0 : checkedIn / roster.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Attendee Roster',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(
              label: '${roster.length}',
              color: AppTheme.textSecondary,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.how_to_reg, size: 16, color: AppTheme.success),
            const SizedBox(width: 6),
            Text(
              'Checked In: $checkedIn / ${roster.length}',
              style: textTheme.bodyMedium?.copyWith(
                color: AppTheme.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: attendance,
            minHeight: 6,
            backgroundColor: AppTheme.border,
            color: AppTheme.success,
          ),
        ),
        const SizedBox(height: 12),
        if (roster.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'No players registered yet.',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < roster.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(roster[i].playerDisplayName),
                    subtitle: Text(
                      'Registered ${formatDateTime(roster[i].registeredAt)}',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    trailing: roster[i].status == RegistrationStatus.checkedIn
                        ? const StatusBadge(
                            label: 'Checked In',
                            color: AppTheme.success,
                          )
                        : const StatusBadge(
                            label: 'Registered',
                            color: AppTheme.primary,
                          ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.tournament});

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final max = tournament.maxPlayers;
    final progress =
        max > 0 ? (tournament.registeredCount / max).clamp(0.0, 1.0) : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                GameBadge(game: tournament.game),
                FormatChip(format: tournament.format),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tournament.title,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            _IconLine(icon: Icons.place_outlined, text: tournament.venue),
            const SizedBox(height: 6),
            _IconLine(
              icon: Icons.event,
              text: formatDateTime(tournament.startDate),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  '${tournament.registeredCount} / $max players',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                if (tournament.isFull)
                  const StatusBadge(label: 'Full', color: AppTheme.error),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: AppTheme.border,
                color: tournament.isFull ? AppTheme.error : AppTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      ],
    );
  }
}
