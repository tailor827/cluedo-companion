import 'package:flutter/material.dart';

import '../../engine/cluedo_solver.dart';
import '../../models/cluedo_card.dart';
import '../../state/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/card_inspector_sheet.dart';
import '../widgets/log_clue_sheet.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onJumpToClueLog,
  });

  final GameController controller;
  final VoidCallback onJumpToClueLog;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _showTopTriples = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final result = widget.controller.result;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final cardMap = state.cardMap;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        if (result.hasContradiction) ...[
          _ContradictionBanner(
            reason: result.contradictionReason ?? 'Conflicting clues detected.',
            onInspectLog: widget.onJumpToClueLog,
          ),
          const SizedBox(height: 14),
        ] else if (result.isInconclusive) ...[
          _InconclusiveBanner(
            reason:
                result.inconclusiveReason ??
                'Too tightly constrained for quick probability estimation; proven deductions are still shown.',
          ),
          const SizedBox(height: 14),
        ],
        _CaseFileHeroCard(
          controller: widget.controller,
          showTopTriples: _showTopTriples,
          onToggleTriples: () =>
              setState(() => _showTopTriples = !_showTopTriples),
        ),
        if (!result.hasContradiction &&
            result.recommendedSuggestion != null) ...[
          const SizedBox(height: 14),
          _RecommendationCard(
            recommendation: result.recommendedSuggestion!,
            cardMap: cardMap,
            onLogSuggestion: () {
              final rec = result.recommendedSuggestion!;
              showLogClueSheet(
                context: context,
                controller: widget.controller,
                prefillActorIndex: state.myPlayerIndex >= 0
                    ? state.myPlayerIndex
                    : null,
                prefillSuspectId: rec.suspect.cardId,
                prefillWeaponId: rec.weapon.cardId,
                prefillRoomId: rec.room.cardId,
              );
            },
          ),
        ],
        const SizedBox(height: 18),
        for (final cat in CardCategory.values) ...[
          _CategoryBreakdownCard(
            category: cat,
            items: result.rankedByCategory[cat] ?? const [],
            controller: widget.controller,
            accentColor: AppTheme.categoryColor(cat, brightness),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _InconclusiveBanner extends StatelessWidget {
  const _InconclusiveBanner({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.tertiary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Estimate Inconclusive',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(reason, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContradictionBanner extends StatelessWidget {
  const _ContradictionBanner({
    required this.reason,
    required this.onInspectLog,
  });

  final String reason;
  final VoidCallback onInspectLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.error.withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contradiction Found',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(reason, style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onInspectLog,
                  child: const Text('Review Clue Log'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CaseFileHeroCard extends StatelessWidget {
  const _CaseFileHeroCard({
    required this.controller,
    required this.showTopTriples,
    required this.onToggleTriples,
  });

  final GameController controller;
  final bool showTopTriples;
  final VoidCallback onToggleTriples;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final result = controller.result;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final solvedColor = AppTheme.solvedColor(brightness);
    final cardMap = state.cardMap;

    final topTriple = result.topTriples.isNotEmpty
        ? result.topTriples.first
        : null;
    final isSolved = result.isFullySolved;

    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: brightness == Brightness.dark
                ? [
                    isSolved
                        ? const Color(0xFF132E23)
                        : const Color(0xFF262116),
                    AppColors.darkSurface,
                  ]
                : [
                    isSolved
                        ? const Color(0xFFE5F4EC)
                        : const Color(0xFFF6ECDD),
                    AppColors.lightSurface,
                  ],
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isSolved ? Icons.verified : Icons.folder_special,
                  color: isSolved ? solvedColor : theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isSolved ? 'CASE SOLVED' : 'Confidential Case File',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: isSolved ? 0.6 : 0,
                      color: isSolved
                          ? solvedColor
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                if (!result.hasContradiction)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      result.isExact ? 'Exact' : 'Bayesian Est.',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final cat in CardCategory.values) ...[
                  Expanded(
                    child: _TopPickTile(
                      category: cat,
                      pick: result.topCardFor(cat),
                      controller: controller,
                    ),
                  ),
                  if (cat != CardCategory.room) const SizedBox(width: 8),
                ],
              ],
            ),
            if (topTriple != null) ...[
              const SizedBox(height: 14),
              InkWell(
                onTap: onToggleTriples,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Top combination: '
                          '${AppTheme.formatPercentPrecise(topTriple.probability)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        showTopTriples ? 'Hide top 5' : 'Show top 5',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        showTopTriples
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
              if (showTopTriples) ...[
                const SizedBox(height: 10),
                for (int i = 0; i < result.topTriples.length; i++) ...[
                  Builder(
                    builder: (_) {
                      final t = result.topTriples[i];
                      final s = cardMap[t.suspectId]?.name ?? t.suspectId;
                      final w = cardMap[t.weaponId]?.name ?? t.weaponId;
                      final r = cardMap[t.roomId]?.name ?? t.roomId;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 22,
                              child: Text(
                                '#${i + 1}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '$s · $w · $r',
                                style: theme.textTheme.bodySmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppTheme.formatPercentPrecise(t.probability),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: i == 0
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _TopPickTile extends StatelessWidget {
  const _TopPickTile({
    required this.category,
    required this.pick,
    required this.controller,
  });

  final CardCategory category;
  final CardProbability? pick;
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final solvedColor = AppTheme.solvedColor(brightness);
    final catColor = AppTheme.categoryColor(category, brightness);
    final isSolved = pick?.isSolvedInEnvelope ?? false;
    final tileAccent = isSolved ? solvedColor : catColor;

    return InkWell(
      onTap: pick == null
          ? null
          : () => showCardInspectorSheet(
              context: context,
              controller: controller,
              card: pick!.card,
            ),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: tileAccent.withValues(alpha: isSolved ? 0.75 : 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  AppTheme.categoryIcon(category),
                  size: 13,
                  color: tileAccent,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    category.roleLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              pick?.card.name ?? '—',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            if (isSolved)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: solvedColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'SOLVED',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: solvedColor,
                  ),
                ),
              )
            else
              Text(
                pick == null
                    ? '—'
                    : AppTheme.formatPercentPrecise(
                        pick!.probability,
                        isProvenZero: pick!.isEliminated,
                        isProvenOne: pick!.isSolvedInEnvelope,
                      ),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: tileAccent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.cardMap,
    required this.onLogSuggestion,
  });

  final SuggestionRecommendation recommendation;
  final Map<String, CluedoCard> cardMap;
  final VoidCallback onLogSuggestion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sName =
        cardMap[recommendation.suspect.cardId]?.name ??
        recommendation.suspect.cardId;
    final wName =
        cardMap[recommendation.weapon.cardId]?.name ??
        recommendation.weapon.cardId;
    final rName =
        cardMap[recommendation.room.cardId]?.name ?? recommendation.room.cardId;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.lightbulb_outline,
                color: theme.colorScheme.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Suggested Next Test',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$sName · $wName · $rName',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${recommendation.suspect.reason} · '
                    '${recommendation.weapon.reason} · '
                    '${recommendation.room.reason}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: onLogSuggestion,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                minimumSize: const Size(0, 36),
              ),
              child: const Text(
                'Log This',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({
    required this.category,
    required this.items,
    required this.controller,
    required this.accentColor,
  });

  final CardCategory category;
  final List<CardProbability> items;
  final GameController controller;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = controller.state;
    final solvedColor = AppTheme.solvedColor(theme.brightness);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  AppTheme.categoryIcon(category),
                  size: 18,
                  color: accentColor,
                ),
                const SizedBox(width: 8),
                Text(
                  category.pluralLabel,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '${items.where((i) => !i.isEliminated).length} remaining',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final cp in items) ...[
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => showCardInspectorSheet(
                  context: context,
                  controller: controller,
                  card: cp.card,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: cp.isEliminated
                                  ? theme.colorScheme.outline
                                  : cp.card.accentColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              cp.card.name,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: cp.isSolvedInEnvelope
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: cp.isEliminated
                                    ? theme.colorScheme.onSurfaceVariant
                                    : theme.colorScheme.onSurface,
                                decoration: cp.isEliminated
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          if (cp.lockedOwnerIndex != null &&
                              cp.lockedOwnerIndex != 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(
                                state.ownerName(cp.lockedOwnerIndex!),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          Text(
                            AppTheme.formatPercentPrecise(
                              cp.probability,
                              isProvenZero: cp.isEliminated,
                              isProvenOne: cp.isSolvedInEnvelope,
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cp.isSolvedInEnvelope
                                  ? solvedColor
                                  : cp.isEliminated
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: 0,
                          end: cp.probability.clamp(0.0, 1.0),
                        ),
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: value,
                              minHeight: 6,
                              backgroundColor: theme.colorScheme.outline
                                  .withValues(alpha: 0.3),
                              color: cp.isSolvedInEnvelope
                                  ? solvedColor
                                  : accentColor,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
