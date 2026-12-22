import 'package:flutter/material.dart';

import '../../models/cluedo_card.dart';
import '../../models/game_models.dart';
import '../../state/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/card_inspector_sheet.dart';

class DetectiveSheetScreen extends StatelessWidget {
  const DetectiveSheetScreen({
    super.key,
    required this.controller,
    required this.onJumpToClueLog,
  });

  final GameController controller;
  final VoidCallback onJumpToClueLog;

  static const double _cardColWidth = 136;
  static const double _cellColWidth = 68;
  static const double _rowHeight = 40;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final result = controller.result;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final hasPublic = state.publicCardIds.isNotEmpty;
    final maxOwner = hasPublic ? state.publicOwnerIndex : state.players.length;
    final owners = List<int>.generate(maxOwner + 1, (i) => i);

    final cards = state.cards;

    int certainCountFor(int owner) {
      int count = 0;
      for (final card in cards) {
        final key = markKey(owner, card.id);
        if (result.directHasKeys.contains(key) ||
            result.deducedHasKeys.contains(key)) {
          count++;
        }
      }
      return count;
    }

    int targetCountFor(int owner) {
      if (owner == kEnvelopeOwnerIndex) return CluedoEditionData.envelopeSize;
      if (hasPublic && owner == state.publicOwnerIndex) {
        return state.publicCardIds.length;
      }
      return state.players[owner - 1].handSize;
    }

    return Column(
      children: [
        if (result.hasContradiction)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: theme.colorScheme.errorContainer.withValues(alpha: 0.55),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.contradictionReason ?? 'Conflicting clues detected.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: onJumpToClueLog,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Log'),
                ),
              ],
            ),
          )
        else if (result.isInconclusive)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: theme.colorScheme.tertiary.withValues(alpha: 0.14),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: theme.colorScheme.tertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.inconclusiveReason ??
                        'Estimates inconclusive; proven deductions are still shown.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _LegendItem(
                color: AppTheme.solvedColor(brightness),
                icon: Icons.check,
                label: 'Has',
              ),
              _LegendItem(
                color: theme.colorScheme.error,
                icon: Icons.close,
                label: 'No',
              ),
              _LegendItem(color: theme.colorScheme.primary, label: '% Chance'),
              Text(
                'Tap any cell to cycle mark',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 96),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sticky left card column.
                SizedBox(
                  width: _cardColWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 52,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          border: Border(
                            bottom: BorderSide(
                              color: theme.colorScheme.outline,
                            ),
                            right: BorderSide(color: theme.colorScheme.outline),
                          ),
                        ),
                        child: Text(
                          'Card',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      for (final cat in CardCategory.values) ...[
                        Container(
                          height: 28,
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: AppTheme.categoryColor(
                              cat,
                              brightness,
                            ).withValues(alpha: 0.14),
                            border: Border(
                              bottom: BorderSide(
                                color: theme.colorScheme.outlineVariant,
                              ),
                              right: BorderSide(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                          ),
                          child: Text(
                            cat.pluralLabel.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppTheme.categoryColor(cat, brightness),
                            ),
                          ),
                        ),
                        for (final card in CluedoEditionData.cardsByCategory(
                          state.edition,
                          cat,
                        ))
                          InkWell(
                            onTap: () => showCardInspectorSheet(
                              context: context,
                              controller: controller,
                              card: card,
                            ),
                            child: Container(
                              height: _rowHeight,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                border: Border(
                                  bottom: BorderSide(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                  right: BorderSide(
                                    color: theme.colorScheme.outline,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: card.accentColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      card.name,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                // Horizontally scrollable owner columns.
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            for (final owner in owners)
                              Container(
                                width: _cellColWidth,
                                height: 52,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: owner == kEnvelopeOwnerIndex
                                      ? theme.colorScheme.primary.withValues(
                                          alpha: 0.12,
                                        )
                                      : theme.colorScheme.surface,
                                  border: Border(
                                    bottom: BorderSide(
                                      color: theme.colorScheme.outline,
                                    ),
                                    right: BorderSide(
                                      color: theme.colorScheme.outlineVariant,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      owner == kEnvelopeOwnerIndex
                                          ? 'Case'
                                          : state.ownerName(owner),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: owner == kEnvelopeOwnerIndex
                                                ? theme.colorScheme.primary
                                                : theme.colorScheme.onSurface,
                                          ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${certainCountFor(owner)}/${targetCountFor(owner)}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        for (final cat in CardCategory.values) ...[
                          Container(
                            height: 28,
                            width: owners.length * _cellColWidth,
                            decoration: BoxDecoration(
                              color: AppTheme.categoryColor(
                                cat,
                                brightness,
                              ).withValues(alpha: 0.08),
                              border: Border(
                                bottom: BorderSide(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                            ),
                          ),
                          for (final card in CluedoEditionData.cardsByCategory(
                            state.edition,
                            cat,
                          ))
                            Row(
                              children: [
                                for (final owner in owners)
                                  _SheetCell(
                                    key: ValueKey('sheet_${owner}_${card.id}'),
                                    owner: owner,
                                    cardId: card.id,
                                    controller: controller,
                                    width: _cellColWidth,
                                    height: _rowHeight,
                                  ),
                              ],
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetCell extends StatelessWidget {
  const _SheetCell({
    super.key,
    required this.owner,
    required this.cardId,
    required this.controller,
    required this.width,
    required this.height,
  });

  final int owner;
  final String cardId;
  final GameController controller;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final result = controller.result;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final keyStr = markKey(owner, cardId);
    final manual = state.manualMarks[keyStr];
    final prob = result.ownerProbabilities[owner]?[cardId] ?? 0.0;
    final isDirectHas = result.directHasKeys.contains(keyStr);
    final isDirectNot = result.directNotKeys.contains(keyStr);
    final isDeducedHas = result.deducedHasKeys.contains(keyStr);
    final isDeducedNot = result.deducedNotKeys.contains(keyStr);

    final solvedColor = AppTheme.solvedColor(brightness);
    final errColor = theme.colorScheme.error;

    Color bgColor = Colors.transparent;
    Widget content;

    if (manual == ManualMarkType.has ||
        (!result.hasContradiction && isDirectHas)) {
      bgColor = solvedColor.withValues(alpha: 0.22);
      content = Icon(Icons.check, size: 18, color: solvedColor);
    } else if (!result.hasContradiction && isDeducedHas) {
      bgColor = solvedColor.withValues(alpha: 0.14);
      content = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check, size: 16, color: solvedColor),
          const SizedBox(width: 1),
          Icon(Icons.auto_awesome, size: 9, color: solvedColor),
        ],
      );
    } else if (manual == ManualMarkType.doesNotHave) {
      bgColor = errColor.withValues(alpha: 0.14);
      content = Icon(Icons.close, size: 16, color: errColor);
    } else if (!result.hasContradiction && (isDirectNot || isDeducedNot)) {
      content = Icon(
        Icons.close,
        size: 14,
        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
      );
    } else if (result.hasContradiction) {
      content = Text(
        '—',
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      );
    } else {
      final heatAlpha = (prob * 0.32).clamp(0.03, 0.35);
      final heatColor = owner == kEnvelopeOwnerIndex
          ? theme.colorScheme.primary
          : AppColors.steelBlue;
      bgColor = heatColor.withValues(alpha: heatAlpha);
      content = Text(
        AppTheme.formatPercent(prob, isProvenZero: false, isProvenOne: false),
        style: TextStyle(
          fontSize: 11,
          fontWeight: prob >= 0.3 ? FontWeight.w800 : FontWeight.w500,
          color: theme.colorScheme.onSurface,
        ),
      );
    }

    final isLocked = controller.isCellLockedByEvidence(owner, cardId);

    return InkWell(
      onTap: () {
        if (isLocked) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'Locked by setup or Clue Log — edit the Clue Log or tap the card name to inspect.',
                ),
                behavior: SnackBarBehavior.floating,
                duration: Duration(seconds: 2),
              ),
            );
          return;
        }
        controller.cycleManualMark(owner, cardId);
      },
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(
            bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            right: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: content,
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, this.icon, required this.label});

  final Color color;
  final IconData? icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null)
          Icon(icon, size: 14, color: color)
        else
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: color),
            ),
          ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
