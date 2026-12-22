import 'package:flutter/material.dart';

import '../../models/game_models.dart';
import '../../state/game_controller.dart';
import '../widgets/log_clue_sheet.dart';

String _safePlayerName(GameState state, int index) {
  if (index >= 0 && index < state.players.length) {
    return state.players[index].name;
  }
  return 'Player ${index + 1}';
}

class ClueLogScreen extends StatelessWidget {
  const ClueLogScreen({super.key, required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final clues = state.clues;
    final clueCardEvents = state.clueCardEvents;
    final accusations = state.failedAccusations;
    final theme = Theme.of(context);
    final cardMap = state.cardMap;

    if (clues.isEmpty && clueCardEvents.isEmpty && accusations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_edu_outlined,
                size: 56,
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.5,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'No Clues Logged Yet',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap "+ Log Clue" to record each suggestion, who passed, and who showed a card.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        if (accusations.isNotEmpty) ...[
          Text(
            'Failed Accusations',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final acc in accusations.reversed) ...[
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: theme.colorScheme.errorContainer.withValues(
                    alpha: 0.6,
                  ),
                  child: Icon(
                    Icons.gavel,
                    size: 18,
                    color: theme.colorScheme.error,
                  ),
                ),
                title: Text(
                  '${cardMap[acc.suspectId]?.name ?? acc.suspectId} · '
                  '${cardMap[acc.weaponId]?.name ?? acc.weaponId} · '
                  '${cardMap[acc.roomId]?.name ?? acc.roomId}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  'Ruled out by ${_safePlayerName(state, acc.accuserIndex)}',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: IconButton(
                  tooltip: 'Delete accusation',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => controller.removeFailedAccusation(acc.id),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
        ],
        if (clueCardEvents.isNotEmpty) ...[
          Text(
            'Clue Cards',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final event in clueCardEvents.reversed) ...[
            _ClueCardTile(event: event, controller: controller),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
        ],
        if (clues.isNotEmpty) ...[
          Text(
            'Suggestions (Newest First)',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          for (int i = clues.length - 1; i >= 0; i--) ...[
            _ClueTile(
              turnNumber: i + 1,
              clue: clues[i],
              controller: controller,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _ClueTile extends StatelessWidget {
  const _ClueTile({
    required this.turnNumber,
    required this.clue,
    required this.controller,
  });

  final int turnNumber;
  final ClueEvent clue;
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final theme = Theme.of(context);
    final cardMap = state.cardMap;

    final suggester = _safePlayerName(state, clue.suggesterIndex);
    final sName = cardMap[clue.suspectId]?.name ?? clue.suspectId;
    final wName = cardMap[clue.weaponId]?.name ?? clue.weaponId;
    final rName = cardMap[clue.roomId]?.name ?? clue.roomId;

    final passedNames = clue.passedPlayerIndices
        .where((i) => i >= 0 && i < state.players.length)
        .map((i) => state.players[i].name)
        .toList();

    final responderText = clue.responderIndex == null
        ? 'Nobody disproved'
        : clue.shownCardId != null
        ? '${_safePlayerName(state, clue.responderIndex!)} showed '
              '${cardMap[clue.shownCardId!]?.name ?? clue.shownCardId!}'
        : '${_safePlayerName(state, clue.responderIndex!)} showed a secret card';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '#$turnNumber',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$suggester suggested:',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$sName · $wName · $rName',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    responderText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: clue.responderIndex == null
                          ? theme.colorScheme.primary
                          : theme.colorScheme.secondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (passedNames.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Passed: ${passedNames.join(', ')}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  if (clue.note != null && clue.note!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Note: ${clue.note}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  tooltip: 'Edit clue',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  onPressed: () => showLogClueSheet(
                    context: context,
                    controller: controller,
                    editingClue: clue,
                  ),
                ),
                IconButton(
                  tooltip: 'Delete clue',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline, size: 19),
                  onPressed: () => controller.removeClue(clue.id),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ClueCardTile extends StatelessWidget {
  const _ClueCardTile({required this.event, required this.controller});

  final ClueCardEvent event;
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final theme = Theme.of(context);
    final cardMap = state.cardMap;

    final cardName = event.cardId != null
        ? (cardMap[event.cardId!]?.name ?? event.cardId!)
        : '';
    final ownerName = state.ownerName(event.ownerIndex);
    final catLabel = event.category?.label ?? '';
    final catPlural = event.category?.pluralLabel ?? '';

    final String title;
    final String subtitle;
    switch (event.type) {
      case ClueCardEventType.cardRevealed:
        if (event.ownerIndex == kEnvelopeOwnerIndex) {
          title = '$cardName is in the Case File';
          subtitle = 'Nobody had it when revealed';
        } else {
          title = '$ownerName revealed $cardName';
          subtitle = 'Direct Clue Card reveal';
        }
      case ClueCardEventType.cardNotHeld:
        title = '$ownerName does not have $cardName';
        subtitle = 'Eliminated by Clue Card';
      case ClueCardEventType.noCardsInCategory:
        title = '$ownerName has no $catPlural';
        subtitle = 'Eliminated entire category';
      case ClueCardEventType.hasCardInCategory:
        title = '$ownerName secretly showed a $catLabel';
        subtitle = 'Holds at least one $catLabel';
    }

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.16),
          child: Icon(Icons.search, size: 18, color: theme.colorScheme.primary),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        subtitle: Text(
          event.note != null && event.note!.isNotEmpty
              ? '$subtitle · ${event.note}'
              : subtitle,
          style: theme.textTheme.bodySmall,
        ),
        trailing: IconButton(
          tooltip: 'Delete clue card event',
          icon: const Icon(Icons.delete_outline, size: 20),
          onPressed: () => controller.removeClueCardEvent(event.id),
        ),
      ),
    );
  }
}
