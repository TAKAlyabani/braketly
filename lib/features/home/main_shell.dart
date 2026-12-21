import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../player_card/player_search_screen.dart';
import '../profile/profile_screen.dart';
import '../tournaments/my_pass_screen.dart';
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

  int _selectedIndex = 0;

  // Counter signals: bumping one makes that tab reload even while it is
  // hidden inside the IndexedStack.
  int _profileRefreshSignal = 0;
  int _playersRefreshSignal = 0;
  int _tournamentsRefreshSignal = 0;
  int _passesRefreshSignal = 0;

  void _onTabSelected(int index) {
    setState(() {
      // Registrations and check-ins can change on pushed screens, so refresh
      // the tournament-related tabs whenever they are opened.
      if (index == 0 && _selectedIndex != 0) _tournamentsRefreshSignal++;
      if (index == 2) _passesRefreshSignal++;
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final isOrganizer = session.role == UserRole.organizer;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_selectedIndex],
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
        index: _selectedIndex,
        children: [
          TournamentListScreen(
            session: session,
            refreshSignal: _tournamentsRefreshSignal,
            onRegistrationsChanged: () =>
                setState(() => _passesRefreshSignal++),
          ),
          PlayerSearchScreen(
            session: session,
            refreshSignal: _playersRefreshSignal,
            onLinkedCardChanged: () => setState(() => _profileRefreshSignal++),
          ),
          MyPassScreen(
            session: session,
            refreshSignal: _passesRefreshSignal,
            onBrowseTournaments: () => setState(() {
              _tournamentsRefreshSignal++;
              _selectedIndex = 0;
            }),
          ),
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
        selectedIndex: _selectedIndex,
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
