import 'package:flutter/material.dart';

import '../../models/cluedo_card.dart';
import '../../models/game_models.dart';
import '../../state/game_controller.dart';
import '../theme/app_theme.dart';

Future<void> showCardInspectorSheet({
  required BuildContext context,
  required GameController controller,
  required CluedoCard card,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _CardInspectorBody(controller: controller, card: card),
  );
}

class _CardInspectorBody extends StatelessWidget {
  const _CardInspectorBody({required this.controller, required this.card});

  final GameController controller;
  final CluedoCard card;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final result = controller.result;
        final theme = Theme.of(context);
        final brightness = theme.brightness;
        final catColor = AppTheme.categoryColor(card.category, brightness);
        final hasPublic = state.publicCardIds.isNotEmpty;
        final maxOwner = hasPublic
            ? state.publicOwnerIndex
            : state.players.length;
        final definiteOwner = result.definiteOwnerOf(card.id, maxOwner);

        String statusLabel;
        Color statusColor;
        if (result.hasContradiction) {
          statusLabel = 'Contradiction';
          statusColor = theme.colorScheme.error;
        } else if (definiteOwner == kEnvelopeOwnerIndex) {
          statusLabel = 'IN CASE FILE';
          statusColor = AppTheme.solvedColor(brightness);
        } else if (definiteOwner != null) {
          statusLabel = 'Held by ${state.ownerName(definiteOwner)}';
          statusColor = theme.colorScheme.onSurfaceVariant;
        } else {
          final envKey = markKey(kEnvelopeOwnerIndex, card.id);
          final envProvenZero =
              result.directNotKeys.contains(envKey) ||
              result.deducedNotKeys.contains(envKey);
          final envP = result.envelopeProbabilities[card.id] ?? 0.0;
          statusLabel =
              '${AppTheme.formatPercentPrecise(envP, isProvenZero: envProvenZero, isProvenOne: false)} Case File chance';
          statusColor = catColor;
        }

        final owners = List<int>.generate(maxOwner + 1, (i) => i);

        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: card.accentColor.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: card.accentColor.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Icon(
                          AppTheme.categoryIcon(card.category),
                          color: card.accentColor,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              card.name,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  card.category.label,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Location Probabilities & Quick Override',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final owner in owners) ...[
                    _OwnerProbabilityRow(
                      label: owner == kEnvelopeOwnerIndex
                          ? 'Case File (Envelope)'
                          : state.ownerName(owner),
                      isEnvelope: owner == kEnvelopeOwnerIndex,
                      probability:
                          result.ownerProbabilities[owner]?[card.id] ?? 0.0,
                      manualMark: state.manualMarks[markKey(owner, card.id)],
                      isDirectHas: result.directHasKeys.contains(
                        markKey(owner, card.id),
                      ),
                      isDirectNot: result.directNotKeys.contains(
                        markKey(owner, card.id),
                      ),
                      isDeducedHas: result.deducedHasKeys.contains(
                        markKey(owner, card.id),
                      ),
                      isDeducedNot: result.deducedNotKeys.contains(
                        markKey(owner, card.id),
                      ),
                      accentColor: owner == kEnvelopeOwnerIndex
                          ? AppTheme.solvedColor(brightness)
                          : catColor,
                      onSetMark: (mark) =>
                          controller.setManualMark(owner, card.id, mark),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Tap Has / No to override manually. Tap the active button again to clear.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OwnerProbabilityRow extends StatelessWidget {
  const _OwnerProbabilityRow({
    required this.label,
    required this.isEnvelope,
    required this.probability,
    required this.manualMark,
    required this.isDirectHas,
    required this.isDirectNot,
    required this.isDeducedHas,
    required this.isDeducedNot,
    required this.accentColor,
    required this.onSetMark,
  });

  final String label;
  final bool isEnvelope;
  final double probability;
  final ManualMarkType? manualMark;
  final bool isDirectHas;
  final bool isDirectNot;
  final bool isDeducedHas;
  final bool isDeducedNot;
  final Color accentColor;
  final ValueChanged<ManualMarkType?> onSetMark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasSelected = manualMark == ManualMarkType.has;
    final notSelected = manualMark == ManualMarkType.doesNotHave;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isEnvelope
            ? accentColor.withValues(alpha: 0.08)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isEnvelope
              ? accentColor.withValues(alpha: 0.4)
              : theme.colorScheme.outline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isEnvelope) ...[
                Icon(Icons.folder_special, size: 16, color: accentColor),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: isEnvelope ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              if (isDeducedHas && !hasSelected)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    'Deduced',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ),
              Text(
                AppTheme.formatPercentPrecise(
                  probability,
                  isProvenZero: isDirectNot || isDeducedNot || notSelected,
                  isProvenOne: isDirectHas || isDeducedHas || hasSelected,
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: (isDirectHas || isDeducedHas || hasSelected)
                      ? accentColor
                      : theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: probability.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.4),
              color: accentColor,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _OverrideChip(
                label: 'Has',
                icon: Icons.check,
                selected: hasSelected,
                color: AppTheme.solvedColor(theme.brightness),
                onTap: () => onSetMark(hasSelected ? null : ManualMarkType.has),
              ),
              const SizedBox(width: 8),
              _OverrideChip(
                label: 'No',
                icon: Icons.close,
                selected: notSelected,
                color: theme.colorScheme.error,
                onTap: () =>
                    onSetMark(notSelected ? null : ManualMarkType.doesNotHave),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverrideChip extends StatelessWidget {
  const _OverrideChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? color : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? color : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
