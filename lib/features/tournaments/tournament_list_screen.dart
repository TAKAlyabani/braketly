import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../../models/tournament.dart';
import 'tournament_detail_screen.dart';
import 'tournament_form_screen.dart';

class TournamentListScreen extends StatefulWidget {
  const TournamentListScreen({
    super.key,
    required this.session,
    this.refreshSignal = 0,
    this.onRegistrationsChanged,
  });

  final AuthSession session;

  /// Bump from the parent to force a reload.
  final int refreshSignal;

  /// Fired when a pushed detail screen registers, checks players in, or
  /// edits/deletes a tournament, so sibling tabs (My Pass) can refresh.
  final VoidCallback? onRegistrationsChanged;

  @override
  State<TournamentListScreen> createState() => _TournamentListScreenState();
}

class _TournamentListScreenState extends State<TournamentListScreen> {
  List<Tournament> _tournaments = const [];
  Set<String> _myTournamentIds = const {};
  GameProvider? _filter; // null = All
  bool _isLoading = true;
  String? _errorMessage;
  bool _didInitialLoad = false;
  int _requestId = 0;

  bool get _isOrganizer => widget.session.role == UserRole.organizer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitialLoad) {
      _didInitialLoad = true;
      _load(showSpinner: false); // _isLoading already starts true.
    }
  }

  @override
  void didUpdateWidget(covariant TournamentListScreen oldWidget) {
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
      final tournaments = await repo.getTournaments();
      final mine = await repo.getMyRegistrations();
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _tournaments = tournaments;
        _myTournamentIds = {
          for (final r in mine)
            if (r.status != RegistrationStatus.cancelled) r.tournamentId,
        };
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e is AppException
            ? e.message
            : 'Could not load tournaments. Please try again.';
      });
    }
  }

  Future<void> _openDetail(Tournament t) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TournamentDetailScreen(
          tournamentId: t.id,
          session: widget.session,
          onChanged: widget.onRegistrationsChanged,
        ),
      ),
    );
    if (!mounted) return;
    await _load(showSpinner: false);
  }

  Future<void> _openCreate() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const TournamentFormScreen()),
    );
    if (!mounted) return;
    if (created == true) {
      await _load(showSpinner: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Tournament created')));
    }
  }

  List<Tournament> get _visible {
    final filter = _filter;
    if (filter == null) return _tournaments;
    return _tournaments
        .where(
          (t) =>
              t.game.toEnumOr(GameProvider.values, GameProvider.riotLol) ==
              filter,
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: _isOrganizer
          ? FloatingActionButton.extended(
              onPressed: _openCreate,
              icon: const Icon(Icons.add),
              label: const Text('New Tournament'),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  _filterChip('All', null),
                  const SizedBox(width: 8),
                  _filterChip('League of Legends', GameProvider.riotLol),
                  const SizedBox(width: 8),
                  _filterChip('Dota 2', GameProvider.steamDota2),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, GameProvider? value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final visible = _visible;
    Widget content;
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
    } else if (visible.isEmpty) {
      content = _StateMessage(
        icon: Icons.emoji_events_outlined,
        iconColor: AppTheme.textSecondary,
        message: _tournaments.isEmpty
            ? (_isOrganizer
                ? 'No tournaments yet. Tap "New Tournament" to create one.'
                : 'No upcoming tournaments yet. Check back soon!')
            : 'No tournaments for this game yet.',
      );
    } else {
      content = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        // Bottom padding keeps the last card clear of the FAB.
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: visible.length,
        itemBuilder: (context, index) {
          final t = visible[index];
          return _TournamentCard(
            key: ValueKey(t.id),
            tournament: t,
            isRegistered: _myTournamentIds.contains(t.id),
            onTap: () => _openDetail(t),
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

class _TournamentCard extends StatelessWidget {
  const _TournamentCard({
    super.key,
    required this.tournament,
    required this.isRegistered,
    required this.onTap,
  });

  final Tournament tournament;
  final bool isRegistered;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final t = tournament;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  GameBadge(game: t.game),
                  FormatChip(format: t.format),
                  if (isRegistered)
                    const StatusBadge(
                      label: 'Registered',
                      color: AppTheme.success,
                    ),
                  if (t.isFull)
                    const StatusBadge(label: 'Full', color: AppTheme.error),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                t.title,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              _line(Icons.place_outlined, t.venue),
              const SizedBox(height: 4),
              _line(Icons.event, formatDateTime(t.startDate)),
              const SizedBox(height: 4),
              _line(
                Icons.groups_outlined,
                '${t.registeredCount} / ${t.maxPlayers} spots',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppTheme.textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Error / empty message that still supports pull-to-refresh.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.iconColor,
    required this.message,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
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
                  Icon(icon, size: 48, color: iconColor),
                  const SizedBox(height: 14),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: 16),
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
