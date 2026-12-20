import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/loading_button.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../../models/player_card.dart';
import '../auth/login_screen.dart' show AuthErrorBanner;
import '../auth/signup_screen.dart' show braketlyCountries, validateOptionalAge;
import '../player_card/player_card_widget.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.session,
    required this.onSessionUpdated,
    required this.onLogout,
    this.refreshSignal = 0,
    this.onLinkedCardChanged,
  });

  final AuthSession session;
  final ValueChanged<AuthSession> onSessionUpdated;
  final VoidCallback onLogout;

  /// Bump from the parent to reload the linked card (e.g. linked on Players).
  final int refreshSignal;

  /// Fired after the linked card (or the profile data shown on it) changes.
  final VoidCallback? onLinkedCardChanged;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ageController = TextEditingController();
  final _tagController = TextEditingController();

  String? _country;
  // Bumped whenever the session is re-synced so the dropdown rebuilds with
  // its new initialValue.
  int _syncVersion = 0;
  bool _isSaving = false;
  bool _isLoggingOut = false;

  // Linked game account
  PlayerCard? _linkedCard;
  bool _isCardLoading = true;
  String? _cardLoadError;
  bool _isRefreshingCard = false;
  bool _isUnlinking = false;
  bool _isLinking = false;
  String? _linkError;
  GameProvider _linkProvider = GameProvider.riotLol;
  int _cardRequestId = 0;
  bool _didInitialLoad = false;

  bool get _busy => _isSaving || _isLoggingOut;

  @override
  void initState() {
    super.initState();
    _syncFromSession(widget.session);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitialLoad) {
      _didInitialLoad = true;
      _loadLinkedCard(showSpinner: false); // _isCardLoading starts true.
    }
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldS = oldWidget.session;
    final newS = widget.session;
    final sessionChanged = oldS.userId != newS.userId ||
        oldS.age != newS.age ||
        oldS.country != newS.country;
    if (sessionChanged) {
      _syncFromSession(newS);
      _syncVersion++;
    }
    if (sessionChanged || widget.refreshSignal != oldWidget.refreshSignal) {
      _loadLinkedCard(showSpinner: oldS.userId != newS.userId);
    }
  }

  void _syncFromSession(AuthSession session) {
    _ageController.text = session.age?.toString() ?? '';
    _country = session.country;
  }

  @override
  void dispose() {
    _ageController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  String get _initials {
    final parts = widget.session.displayName
        .split(RegExp(r'[\s_\-.]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final p = parts.first;
      return p.substring(0, p.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  // ---------------------------------------------------------------------------
  // Profile details
  // ---------------------------------------------------------------------------

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final auth = RepositoriesScope.of(context).auth;
    final ageText = _ageController.text.trim();
    try {
      // Always send BOTH current values: null clears (PUT semantics).
      final updated = await auth.updateProfileDetails(
        age: ageText.isEmpty ? null : int.parse(ageText),
        country: _country,
      );
      if (!mounted) return;
      setState(() => _isSaving = false);
      widget.onSessionUpdated(updated);
      _showSnack('Profile saved');
      // The linked card overlays age/country, so refresh it everywhere.
      widget.onLinkedCardChanged?.call();
      await _loadLinkedCard(showSpinner: false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showError(e, fallback: 'Could not save profile. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // Linked game account
  // ---------------------------------------------------------------------------

  Future<void> _loadLinkedCard({bool showSpinner = true}) async {
    final requestId = ++_cardRequestId;
    if (showSpinner) {
      setState(() {
        _isCardLoading = true;
        _cardLoadError = null;
      });
    }
    final repo = RepositoriesScope.of(context).playerCards;
    try {
      final card = await repo.getLinkedCard(widget.session.userId);
      if (!mounted || requestId != _cardRequestId) return;
      setState(() {
        _linkedCard = card;
        _isCardLoading = false;
        _cardLoadError = null;
      });
    } catch (e) {
      if (!mounted || requestId != _cardRequestId) return;
      setState(() {
        _isCardLoading = false;
        _cardLoadError = e is AppException
            ? e.message
            : 'Could not load your linked account.';
      });
    }
  }

  Future<void> _link() async {
    FocusScope.of(context).unfocus();
    final tag = _tagController.text.trim();
    if (tag.isEmpty) {
      setState(() => _linkError = 'Enter your game tag to link.');
      return;
    }
    setState(() {
      _isLinking = true;
      _linkError = null;
    });
    final repo = RepositoriesScope.of(context).playerCards;
    try {
      final card = await repo.linkAndRefresh(
        provider: _linkProvider,
        query: tag,
      );
      if (!mounted) return;
      _cardRequestId++; // Discard any in-flight reload.
      setState(() {
        _isLinking = false;
        _linkedCard = card;
        _isCardLoading = false;
        _cardLoadError = null;
        _tagController.clear();
      });
      widget.onLinkedCardChanged?.call();
      _showSnack('${card.inGameTag} linked to your profile');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLinking = false;
        _linkError = e is AppException
            ? e.message
            : 'Could not link this account. Please try again.';
      });
    }
  }

  Future<void> _refreshCard(PlayerCard card) async {
    setState(() => _isRefreshingCard = true);
    final repo = RepositoriesScope.of(context).playerCards;
    try {
      final updated = await repo.refreshCard(card.id);
      if (!mounted) return;
      setState(() {
        _isRefreshingCard = false;
        _linkedCard = updated;
      });
      _showSnack('Card synced');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isRefreshingCard = false);
      _showError(e);
    }
  }

  Future<void> _confirmUnlink(PlayerCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Unlink game account?'),
        content: Text(
          '${card.inGameTag} will no longer be linked to your Braketly '
          'profile. You can link it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.error),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _isUnlinking = true);
    final repo = RepositoriesScope.of(context).playerCards;
    try {
      await repo.unlinkCard();
      if (!mounted) return;
      setState(() => _isUnlinking = false);
      await _loadLinkedCard(showSpinner: false);
      if (!mounted) return;
      widget.onLinkedCardChanged?.call();
      _showSnack('Game account unlinked');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUnlinking = false);
      _showError(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Logout
  // ---------------------------------------------------------------------------

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to continue.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.error),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) return;

    setState(() => _isLoggingOut = true);
    final auth = RepositoriesScope.of(context).auth;
    try {
      await auth.logout();
      if (!mounted) return;
      widget.onLogout();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoggingOut = false);
      _showSnack('Could not log out. Please try again.', isError: true);
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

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

  void _showError(
    Object e, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    _showSnack(e is AppException ? e.message : fallback, isError: true);
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final textTheme = Theme.of(context).textTheme;
    final isOrganizer = session.role == UserRole.organizer;

    // Keep an unknown stored country selectable instead of breaking the
    // dropdown's value assertion.
    final countryOptions = [
      ...braketlyCountries,
      if (_country != null && !braketlyCountries.contains(_country)) _country!,
    ];

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor:
                              AppTheme.primary.withValues(alpha: 0.18),
                          child: Text(
                            _initials,
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                session.displayName,
                                style: textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                session.email,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppTheme.textSecondary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              StatusBadge(
                                label: isOrganizer ? 'Organizer' : 'Player',
                                color: isOrganizer
                                    ? AppTheme.warning
                                    : AppTheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Profile Details',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _ageController,
                  keyboardType: TextInputType.number,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Age',
                    prefixIcon: Icon(Icons.cake_outlined),
                  ),
                  validator: validateOptionalAge,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('country-$_syncVersion'),
                  initialValue: _country,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Country',
                    prefixIcon: Icon(Icons.public),
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('Not specified'),
                    ),
                    for (final c in countryOptions)
                      DropdownMenuItem<String>(value: c, child: Text(c)),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _country = value),
                ),
                const SizedBox(height: 20),
                LoadingButton(
                  label: 'Save Profile',
                  isLoading: _isSaving,
                  onPressed: _isLoggingOut ? null : _save,
                ),
                const SizedBox(height: 28),
                Text(
                  'Linked Game Account',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _buildLinkedSection(),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _confirmLogout,
                  icon: _isLoggingOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.error,
                          ),
                        )
                      : const Icon(Icons.logout),
                  label: const Text('Log Out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.error,
                    backgroundColor: AppTheme.error.withValues(alpha: 0.08),
                    side: BorderSide(
                      color: AppTheme.error.withValues(alpha: 0.7),
                    ),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radius),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLinkedSection() {
    if (_isCardLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_cardLoadError != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const Icon(Icons.error_outline, color: AppTheme.error),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _cardLoadError!,
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              ),
              TextButton(
                onPressed: _loadLinkedCard,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final card = _linkedCard;
    if (card != null) {
      return PlayerCardWidget(
        card: card,
        isRefreshing: _isRefreshingCard,
        onRefresh: _isUnlinking ? null : () => _refreshCard(card),
        footer: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: (_isUnlinking || _isRefreshingCard)
                ? null
                : () => _confirmUnlink(card),
            icon: _isUnlinking
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.link_off),
            label: const Text('Unlink Account'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.error,
              side: BorderSide(color: AppTheme.error.withValues(alpha: 0.6)),
            ),
          ),
        ),
      );
    }

    final isRiot = _linkProvider == GameProvider.riotLol;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Link your Riot (LoL) or Steam (Dota 2) account to show your '
              'rank and stats on your player card.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 14),
            SegmentedButton<GameProvider>(
              segments: const [
                ButtonSegment(value: GameProvider.riotLol, label: Text('LoL')),
                ButtonSegment(
                  value: GameProvider.steamDota2,
                  label: Text('Dota 2'),
                ),
              ],
              selected: {_linkProvider},
              showSelectedIcon: false,
              onSelectionChanged: _isLinking
                  ? null
                  : (s) => setState(() {
                        _linkProvider = s.first;
                        _linkError = null;
                      }),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tagController,
              enabled: !_isLinking,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _link(),
              decoration: InputDecoration(
                labelText: isRiot ? 'Riot ID' : 'Steam tag or name',
                hintText: isRiot ? 'Try: Zaid#EUNE' : 'Try: Alyabani',
                prefixIcon: const Icon(Icons.sports_esports_outlined),
              ),
            ),
            if (_linkError != null) ...[
              const SizedBox(height: 12),
              AuthErrorBanner(message: _linkError!),
            ],
            const SizedBox(height: 14),
            LoadingButton(
              label: 'Link Game Account',
              isLoading: _isLinking,
              onPressed: _link,
            ),
          ],
        ),
      ),
    );
  }
}
