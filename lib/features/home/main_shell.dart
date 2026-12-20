import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../player_card/player_search_screen.dart';
import '../profile/profile_screen.dart';
import '../tournaments/tournament_list_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.session,
    required this.onSessionUpdated,
    required this.onLogout,
  });

  final AuthSession session;
  final ValueChanged<AuthSession> onSessionUpdated;
  final VoidCallback onLogout;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _titles = ['Tournaments', 'Players', 'My Pass', 'Profile'];

  int _index = 0;

  // Counter signals: bumping one makes that tab reload even while it is
  // hidden inside the IndexedStack.
  int _profileRefreshSignal = 0;
  int _playersRefreshSignal = 0;
  int _tournamentsRefreshSignal = 0;
  int _passRefreshSignal = 0;

  void _onTabSelected(int index) {
    setState(() {
      // Registrations can change on pushed detail screens, so refresh the
      // tournament-related tabs whenever they are opened.
      if (index == 0 && _index != 0) _tournamentsRefreshSignal++;
      if (index == 2 && _index != 2) _passRefreshSignal++;
      _index = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final isOrganizer = session.role == UserRole.organizer;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_index],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (AppConfig.useMockBackend) ...[
            const StatusBadge(label: 'MOCK', color: AppTheme.textSecondary),
            const SizedBox(width: 8),
          ],
          StatusBadge(
            label: isOrganizer ? 'Organizer' : 'Player',
            color: isOrganizer ? AppTheme.warning : AppTheme.primary,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          TournamentListScreen(
            session: session,
            refreshSignal: _tournamentsRefreshSignal,
          ),
          PlayerSearchScreen(
            session: session,
            refreshSignal: _playersRefreshSignal,
            onLinkedCardChanged: () => setState(() => _profileRefreshSignal++),
          ),
          _MyPassPlaceholder(refreshSignal: _passRefreshSignal),
          ProfileScreen(
            session: session,
            onSessionUpdated: widget.onSessionUpdated,
            onLogout: widget.onLogout,
            refreshSignal: _profileRefreshSignal,
            onLinkedCardChanged: () => setState(() => _playersRefreshSignal++),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _onTabSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'Tournaments',
          ),
          NavigationDestination(
            icon: Icon(Icons.badge_outlined),
            selectedIcon: Icon(Icons.badge),
            label: 'Players',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_2),
            label: 'My Pass',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// Day 3 placeholder for the QR pass + scanner, with a live registration count.
class _MyPassPlaceholder extends StatefulWidget {
  const _MyPassPlaceholder({required this.refreshSignal});

  final int refreshSignal;

  @override
  State<_MyPassPlaceholder> createState() => _MyPassPlaceholderState();
}

class _MyPassPlaceholderState extends State<_MyPassPlaceholder> {
  int? _registeredCount;
  bool _didInitialLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitialLoad) {
      _didInitialLoad = true;
      _loadCount();
    }
  }

  @override
  void didUpdateWidget(covariant _MyPassPlaceholder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != oldWidget.refreshSignal) _loadCount();
  }

  Future<void> _loadCount() async {
    final repo = RepositoriesScope.of(context).tournaments;
    try {
      final regs = await repo.getMyRegistrations();
      if (!mounted) return;
      setState(() {
        _registeredCount =
            regs.where((r) => r.status != RegistrationStatus.cancelled).length;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _registeredCount = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final count = _registeredCount;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.primary.withValues(alpha: 0.12),
                    ),
                    child: const Icon(
                      Icons.qr_code_2,
                      size: 40,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Single-use QR pass & camera scanner check-in unlock on Day 3.',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(height: 16),
                    StatusBadge(
                      label: count == 1
                          ? 'Registered for 1 tournament'
                          : 'Registered for $count tournaments',
                      color: count > 0 ? AppTheme.success : AppTheme.textSecondary,
                    ),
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
