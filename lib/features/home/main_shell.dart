import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../profile/profile_screen.dart';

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
          _PlaceholderView(
            icon: Icons.emoji_events,
            message: 'Browse & register — Day 2',
            note: isOrganizer
                ? 'Organizer mode: Create tournament & QR scan unlocks here'
                : null,
          ),
          const _PlaceholderView(
            icon: Icons.badge,
            message: 'Search Riot LoL & Steam/Dota 2 player cards — Day 2',
          ),
          const _PlaceholderView(
            icon: Icons.qr_code_2,
            message: 'Your single-use QR pass & check-in scanner — Day 3',
          ),
          ProfileScreen(
            session: session,
            onSessionUpdated: widget.onSessionUpdated,
            onLogout: widget.onLogout,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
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

class _PlaceholderView extends StatelessWidget {
  const _PlaceholderView({
    required this.icon,
    required this.message,
    this.note,
  });

  final IconData icon;
  final String message;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
                    child: Icon(icon, size: 40, color: AppTheme.primary),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.warning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppTheme.radius),
                        border: Border.all(
                          color: AppTheme.warning.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        note!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.warning),
                      ),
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
