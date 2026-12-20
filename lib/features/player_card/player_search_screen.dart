import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/repositories_scope.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/enums.dart';
import '../../models/player_card.dart';
import 'player_card_widget.dart';

class PlayerSearchScreen extends StatefulWidget {
  const PlayerSearchScreen({
    super.key,
    required this.session,
    this.refreshSignal = 0,
    this.onLinkedCardChanged,
  });

  final AuthSession session;

  /// Bump from the parent to force a reload (e.g. after a Profile edit).
  final int refreshSignal;
  final VoidCallback? onLinkedCardChanged;

  @override
  State<PlayerSearchScreen> createState() => _PlayerSearchScreenState();
}

class _PlayerSearchScreenState extends State<PlayerSearchScreen> {
  static const _debounce = Duration(milliseconds: 250);

  final _searchController = TextEditingController();
  Timer? _debounceTimer;

  GameProvider _provider = GameProvider.riotLol;
  List<PlayerCard> _results = const [];
  bool _isLoading = true;
  String? _errorMessage;
  final Set<String> _refreshingIds = {};
  String? _linkingId;

  // Ignores responses from searches that were superseded by a newer one.
  int _requestId = 0;
  bool _didInitialLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // RepositoriesScope is only reachable once dependencies are available.
    if (!_didInitialLoad) {
      _didInitialLoad = true;
      // _isLoading already starts true, so no setState is needed here.
      _load(showSpinner: false);
    }
  }

  @override
  void didUpdateWidget(covariant PlayerSearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldS = oldWidget.session;
    final newS = widget.session;
    final sessionChanged = !identical(oldS, newS) &&
        (oldS.userId != newS.userId ||
            oldS.age != newS.age ||
            oldS.country != newS.country);
    if (widget.refreshSignal != oldWidget.refreshSignal || sessionChanged) {
      _load(showSpinner: false);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool showSpinner = true}) async {
    final requestId = ++_requestId;
    if (showSpinner) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    final repo = RepositoriesScope.of(context).playerCards;
    try {
      final results = await repo.searchPlayers(
        provider: _provider,
        query: _searchController.text,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _results = results;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e is AppException
            ? e.message
            : 'Could not load player cards. Please try again.';
      });
    }
  }

  void _onQueryChanged(String _) {
    setState(() {}); // Toggle the clear button.
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounce, () {
      if (!mounted) return;
      _load();
    });
  }

  void _clearQuery() {
    _debounceTimer?.cancel();
    _searchController.clear();
    _load();
  }

  void _onProviderChanged(GameProvider provider) {
    if (provider == _provider) return;
    _debounceTimer?.cancel();
    setState(() => _provider = provider);
    _load();
  }

  Future<void> _link(PlayerCard card) async {
    setState(() => _linkingId = card.id);
    final repo = RepositoriesScope.of(context).playerCards;
    try {
      final linked = await repo.linkAndRefresh(
        provider: card.provider,
        query: card.inGameTag,
      );
      if (!mounted) return;
      setState(() => _linkingId = null);
      widget.onLinkedCardChanged?.call();
      _showSnack('${linked.inGameTag} linked to your profile');
      // Reload: linking may also have unlinked the user's previous card.
      await _load(showSpinner: false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _linkingId = null);
      _showError(e);
    }
  }

  Future<void> _refresh(PlayerCard card) async {
    setState(() => _refreshingIds.add(card.id));
    final repo = RepositoriesScope.of(context).playerCards;
    try {
      final updated = await repo.refreshCard(card.id);
      if (!mounted) return;
      setState(() {
        _refreshingIds.remove(card.id);
        _results = [
          for (final c in _results) c.id == updated.id ? updated : c,
        ];
      });
      _showSnack('Card synced');
    } catch (e) {
      if (!mounted) return;
      setState(() => _refreshingIds.remove(card.id));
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

  void _showError(Object e) {
    _showSnack(
      e is AppException ? e.message : 'Something went wrong. Please try again.',
      isError: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRiot = _provider == GameProvider.riotLol;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<GameProvider>(
                    segments: const [
                      ButtonSegment(
                        value: GameProvider.riotLol,
                        label: Text('League of Legends'),
                      ),
                      ButtonSegment(
                        value: GameProvider.steamDota2,
                        label: Text('Dota 2 / Steam'),
                      ),
                    ],
                    selected: {_provider},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => _onProviderChanged(s.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    onChanged: _onQueryChanged,
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: isRiot
                          ? 'Search Riot ID (e.g., Zaid#EUNE)'
                          : 'Search Steam tag or name',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: _clearQuery,
                            ),
                    ),
                  ),
                ],
              ),
            ),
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

    if (_errorMessage != null) {
      return _CenteredMessage(
        icon: Icons.cloud_off,
        iconColor: AppTheme.error,
        message: _errorMessage!,
        action: OutlinedButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      );
    }

    if (_results.isEmpty) {
      final q = _searchController.text.trim();
      return _CenteredMessage(
        icon: Icons.person_search,
        iconColor: AppTheme.textSecondary,
        message: q.isEmpty
            ? 'No player cards available for this game yet.'
            : "No player card found matching '$q'",
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final card = _results[index];
        return PlayerCardWidget(
          key: ValueKey(card.id),
          card: card,
          isRefreshing: _refreshingIds.contains(card.id),
          onRefresh: () => _refresh(card),
          footer: _buildFooter(card),
        );
      },
    );
  }

  Widget _buildFooter(PlayerCard card) {
    if (card.userId == widget.session.userId) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: StatusBadge(label: 'Linked to You', color: AppTheme.success),
      );
    }

    if (card.userId != null) {
      return const Row(
        children: [
          Icon(Icons.lock_outline, size: 16, color: AppTheme.textSecondary),
          SizedBox(width: 6),
          Text(
            'Linked to another player',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ],
      );
    }

    final isLinking = _linkingId == card.id;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _linkingId == null ? () => _link(card) : null,
        icon: isLinking
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.link),
        label: const Text('Link to My Profile'),
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({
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
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: iconColor),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
