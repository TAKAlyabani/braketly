import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/enums.dart';
import '../../models/player_card.dart';

/// Reusable Riot (LoL) / Valve (Dota 2) player card.
class PlayerCardWidget extends StatelessWidget {
  const PlayerCardWidget({
    super.key,
    required this.card,
    this.isRefreshing = false,
    this.onRefresh,
    this.footer,
  });

  final PlayerCard card;
  final bool isRefreshing;
  final VoidCallback? onRefresh;
  final Widget? footer;

  static const Color _valveColor = Color(0xFFE8804A);

  bool get _isRiot => card.provider == GameProvider.riotLol;

  String get _initials {
    final parts = card.displayName
        .split(RegExp(r'[\s_\-.#]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final p = parts.first;
      return p.substring(0, p.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  String get _winRateText {
    final rate = card.winRate;
    return rate == null ? '—' : '${(rate * 100).toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = _isRiot ? AppTheme.primary : _valveColor;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: avatar + names + provider badge
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: accent.withValues(alpha: 0.18),
                  child: Text(
                    _initials,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.displayName,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        card.inGameTag,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: _isRiot ? 'Riot · LoL' : 'Valve · Dota 2',
                  color: accent,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Rank readout
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(AppTheme.radius - 4),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.military_tech, color: accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      card.rankLabel.isEmpty ? 'Unranked' : card.rankLabel,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Stats
            Row(
              children: [
                _Stat(label: 'Wins', value: card.wins?.toString() ?? '—'),
                _Stat(label: 'Losses', value: card.losses?.toString() ?? '—'),
                _Stat(label: 'Win Rate', value: _winRateText),
              ],
            ),
            const SizedBox(height: 12),

            // Fair play + self-reported info
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (card.isVacBanned != null)
                  StatusBadge(
                    label: card.isVacBanned! ? 'VAC Ban Detected' : 'VAC Clean',
                    color: card.isVacBanned! ? AppTheme.error : AppTheme.success,
                  ),
                _InfoChip(
                  icon: Icons.cake_outlined,
                  text: 'Age ${card.age?.toString() ?? '—'}',
                ),
                _InfoChip(
                  icon: Icons.public,
                  text: (card.country == null || card.country!.isEmpty)
                      ? 'Not set'
                      : card.country!,
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Sync metadata
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Synced: ${formatRelativeSync(card.lastSyncedAt)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                if (onRefresh != null || isRefreshing)
                  IconButton(
                    tooltip: 'Refresh card',
                    visualDensity: VisualDensity.compact,
                    onPressed: isRefreshing ? null : onRefresh,
                    icon: isRefreshing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh, size: 20),
                  ),
              ],
            ),

            if (footer != null) ...[
              const Divider(height: 16),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: footer!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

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
          Icon(icon, size: 14, color: AppTheme.textSecondary),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
