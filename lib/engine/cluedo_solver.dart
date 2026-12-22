import 'dart:math' as math;

import '../models/cluedo_card.dart';
import '../models/game_models.dart';

class CardProbability {
  const CardProbability({
    required this.card,
    required this.probability,
    required this.lockedOwnerIndex,
    required this.isProvenNotInEnvelope,
  });

  final CluedoCard card;
  final double probability;
  final int? lockedOwnerIndex;
  final bool isProvenNotInEnvelope;

  bool get isSolvedInEnvelope => lockedOwnerIndex == kEnvelopeOwnerIndex;

  bool get isEliminated =>
      isProvenNotInEnvelope ||
      (lockedOwnerIndex != null && lockedOwnerIndex != kEnvelopeOwnerIndex);
}

class SolutionTriple {
  const SolutionTriple({
    required this.suspectId,
    required this.weaponId,
    required this.roomId,
    required this.probability,
  });

  final String suspectId;
  final String weaponId;
  final String roomId;
  final double probability;

  String get key => '$suspectId|$weaponId|$roomId';
}

class CategorySuggestion {
  const CategorySuggestion({required this.cardId, required this.reason});

  final String cardId;
  final String reason;
}

class SuggestionRecommendation {
  const SuggestionRecommendation({
    required this.suspect,
    required this.weapon,
    required this.room,
  });

  final CategorySuggestion suspect;
  final CategorySuggestion weapon;
  final CategorySuggestion room;
}

class SolverResult {
  const SolverResult({
    required this.envelopeProbabilities,
    required this.ownerProbabilities,
    required this.topTriples,
    required this.rankedByCategory,
    required this.directHasKeys,
    required this.directNotKeys,
    required this.deducedHasKeys,
    required this.deducedNotKeys,
    required this.recommendedSuggestion,
    required this.isExact,
    required this.samplesEvaluated,
    required this.hasContradiction,
    this.contradictionReason,
    this.isInconclusive = false,
    this.inconclusiveReason,
  });

  final Map<String, double> envelopeProbabilities;
  final Map<int, Map<String, double>> ownerProbabilities;
  final List<SolutionTriple> topTriples;
  final Map<CardCategory, List<CardProbability>> rankedByCategory;
  final Set<String> directHasKeys;
  final Set<String> directNotKeys;
  final Set<String> deducedHasKeys;
  final Set<String> deducedNotKeys;
  final SuggestionRecommendation? recommendedSuggestion;
  final bool isExact;
  final int samplesEvaluated;
  final bool hasContradiction;
  final String? contradictionReason;
  final bool isInconclusive;
  final String? inconclusiveReason;

  bool get isFullySolved {
    if (hasContradiction || isInconclusive) return false;
    return CardCategory.values.every((cat) {
      final list = rankedByCategory[cat];
      if (list == null || list.isEmpty) return false;
      return list.first.isSolvedInEnvelope;
    });
  }

  CardProbability? topCardFor(CardCategory category) {
    final list = rankedByCategory[category];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  int? definiteOwnerOf(String cardId, int maxOwnerIndex) {
    for (int owner = 0; owner <= maxOwnerIndex; owner++) {
      final key = markKey(owner, cardId);
      if (directHasKeys.contains(key) || deducedHasKeys.contains(key)) {
        return owner;
      }
    }
    return null;
  }
}

class _Clause {
  _Clause({
    required this.owner,
    required this.cardIndices,
    this.isClueCard = false,
  });

  final int owner;
  final List<int> cardIndices;
  final bool isClueCard;
}

enum _SatStatus { satisfiable, unsatisfiable, unknown }

class _WeightedWorld {
  _WeightedWorld({
    required this.tripleKey,
    required this.owners,
    required this.logWeight,
  });

  final String tripleKey;
  final List<int> owners;
  final double logWeight;
}

class CluedoSolver {
  const CluedoSolver();

  static const int _exactNodeBudget = 30000;
  static const int _satNodeBudget = 100000;
  static const int _disjointNodeBudget = 2000;
  static const int _sisTargetSamples = 3500;
  static const int _sisMaxAttempts = 12000;
  static const double _probZeroTol = 1e-9;
  static const double _probOneTol = 1.0 - 1e-9;

  SolverResult solve(GameState state) {
    final cards = state.cards;
    final numCards = cards.length;
    final numPlayers = state.players.length;
    final hasPublic = state.publicCardIds.isNotEmpty;
    final publicOwner = state.publicOwnerIndex;
    final maxOwner = hasPublic ? publicOwner : numPlayers;
    final allOwnersMask = (1 << (maxOwner + 1)) - 1;

    final cardIndexById = <String, int>{
      for (int i = 0; i < numCards; i++) cards[i].id: i,
    };

    final categoryIndices = <CardCategory, List<int>>{
      for (final cat in CardCategory.values) cat: <int>[],
    };
    for (int i = 0; i < numCards; i++) {
      categoryIndices[cards[i].category]!.add(i);
    }

    final expectedPublic = state.publicCardIds.length;
    if (state.publicCardIds.any((id) => !cardIndexById.containsKey(id))) {
      return _contradictionResult(
        state,
        maxOwner,
        'Invalid public card ID in game setup.',
        const {},
        const {},
      );
    }
    final totalHands = state.totalPlayerCards;
    if (totalHands + expectedPublic + CluedoEditionData.envelopeSize !=
        numCards) {
      return _contradictionResult(
        state,
        maxOwner,
        'Card counts do not add up to $numCards '
        '($totalHands in hands + $expectedPublic public + 3 Case File).',
        const {},
        const {},
      );
    }

    final directHasKeys = <String>{};
    final directNotKeys = <String>{};
    final possibleOwners = List<int>.filled(numCards, allOwnersMask);
    final handSizes = List<int>.filled(maxOwner + 1, 0);
    handSizes[kEnvelopeOwnerIndex] = CluedoEditionData.envelopeSize;
    for (int p = 0; p < numPlayers; p++) {
      handSizes[playerOwnerIndex(p)] = state.players[p].handSize;
    }
    if (hasPublic) {
      handSizes[publicOwner] = expectedPublic;
    }

    // Track contradiction during Stage 1 initialization.
    String? initError;

    void lockCard(int cardIdx, int owner, {required bool isDirect}) {
      if (initError != null) return;
      final mask = 1 << owner;
      if ((possibleOwners[cardIdx] & mask) == 0) {
        initError =
            'Conflict on ${cards[cardIdx].name}: cannot belong to ${state.ownerName(owner)}.';
        return;
      }
      possibleOwners[cardIdx] = mask;
      if (isDirect) {
        final cid = cards[cardIdx].id;
        directHasKeys.add(markKey(owner, cid));
        for (int other = 0; other <= maxOwner; other++) {
          if (other != owner) {
            directNotKeys.add(markKey(other, cid));
          }
        }
      }
    }

    void forbidCard(int cardIdx, int owner, {required bool isDirect}) {
      if (initError != null) return;
      possibleOwners[cardIdx] &= ~(1 << owner);
      if (isDirect) {
        directNotKeys.add(markKey(owner, cards[cardIdx].id));
      }
      if (possibleOwners[cardIdx] == 0) {
        initError =
            'Conflict on ${cards[cardIdx].name}: eliminated from every owner.';
      }
    }

    // 1. Public cards.
    if (hasPublic) {
      final publicSet = state.publicCardIds;
      for (int i = 0; i < numCards; i++) {
        if (publicSet.contains(cards[i].id)) {
          lockCard(i, publicOwner, isDirect: true);
        } else {
          forbidCard(i, publicOwner, isDirect: true);
        }
      }
    }

    // 2. My hand cards (if a "Me" player is designated).
    final myOwner = state.myOwnerIndex;
    if (myOwner != null && myOwner >= 1 && myOwner <= numPlayers) {
      for (final cardId in state.myCardIds) {
        final idx = cardIndexById[cardId];
        if (idx != null) {
          lockCard(idx, myOwner, isDirect: true);
        }
      }
    }

    // 3. Manual marks.
    for (final entry in state.manualMarks.entries) {
      final sep = entry.key.indexOf(':');
      if (sep <= 0) continue;
      final owner = int.tryParse(entry.key.substring(0, sep));
      final cardId = entry.key.substring(sep + 1);
      final idx = cardIndexById[cardId];
      if (owner == null || idx == null || owner < 0 || owner > maxOwner) {
        continue;
      }
      if (entry.value == ManualMarkType.has) {
        lockCard(idx, owner, isDirect: true);
      } else {
        forbidCard(idx, owner, isDirect: true);
      }
    }

    // 4. Clue events.
    final clauses = <_Clause>[];
    for (final clue in state.clues) {
      final sIdx = cardIndexById[clue.suspectId];
      final wIdx = cardIndexById[clue.weaponId];
      final rIdx = cardIndexById[clue.roomId];
      if (sIdx == null || wIdx == null || rIdx == null) continue;
      final triple = [sIdx, wIdx, rIdx];

      for (final p in clue.passedPlayerIndices) {
        if (p < 0 || p >= numPlayers) continue;
        final owner = playerOwnerIndex(p);
        for (final cIdx in triple) {
          forbidCard(cIdx, owner, isDirect: true);
        }
      }

      if (clue.responderIndex != null &&
          clue.responderIndex! >= 0 &&
          clue.responderIndex! < numPlayers) {
        final respOwner = playerOwnerIndex(clue.responderIndex!);
        if (clue.shownCardId != null) {
          if (clue.shownCardId != clue.suspectId &&
              clue.shownCardId != clue.weaponId &&
              clue.shownCardId != clue.roomId) {
            initError ??=
                'Conflict: shown card is not part of the suggested cards.';
            continue;
          }
          final shownIdx = cardIndexById[clue.shownCardId!];
          if (shownIdx != null) {
            lockCard(shownIdx, respOwner, isDirect: true);
          }
        } else {
          clauses.add(_Clause(owner: respOwner, cardIndices: triple));
        }
      }
    }

    // 5. Clue Card events (2023 / modern bonus cards).
    for (final event in state.clueCardEvents) {
      switch (event.type) {
        case ClueCardEventType.cardRevealed:
          final idx = event.cardId != null
              ? cardIndexById[event.cardId!]
              : null;
          if (idx != null &&
              event.ownerIndex >= 0 &&
              event.ownerIndex <= maxOwner) {
            lockCard(idx, event.ownerIndex, isDirect: true);
          }
        case ClueCardEventType.cardNotHeld:
          final idx = event.cardId != null
              ? cardIndexById[event.cardId!]
              : null;
          if (idx != null &&
              event.ownerIndex >= 0 &&
              event.ownerIndex <= maxOwner) {
            forbidCard(idx, event.ownerIndex, isDirect: true);
          }
        case ClueCardEventType.noCardsInCategory:
          final cat = event.category;
          if (cat != null &&
              event.ownerIndex >= 1 &&
              event.ownerIndex <= numPlayers) {
            for (final cIdx in categoryIndices[cat]!) {
              forbidCard(cIdx, event.ownerIndex, isDirect: true);
            }
          }
        case ClueCardEventType.hasCardInCategory:
          final cat = event.category;
          if (cat != null &&
              event.ownerIndex >= 1 &&
              event.ownerIndex <= numPlayers) {
            clauses.add(
              _Clause(
                owner: event.ownerIndex,
                cardIndices: List<int>.from(categoryIndices[cat]!),
                isClueCard: true,
              ),
            );
          }
      }
    }

    if (initError != null) {
      return _contradictionResult(
        state,
        maxOwner,
        initError!,
        directHasKeys,
        directNotKeys,
      );
    }

    final failedTripleKeys = <String>{};
    final failedTripleIndices = <List<int>>[];
    for (final acc in state.failedAccusations) {
      final sIdx = cardIndexById[acc.suspectId];
      final wIdx = cardIndexById[acc.weaponId];
      final rIdx = cardIndexById[acc.roomId];
      if (sIdx == null || wIdx == null || rIdx == null) continue;
      failedTripleKeys.add(acc.tripleKey);
      failedTripleIndices.add([sIdx, wIdx, rIdx]);
    }

    // Stage 2: Fixed-point constraint propagation.
    final propError = _propagateConstraints(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      handSizes: handSizes,
      clauses: clauses,
      failedTripleIndices: failedTripleIndices,
      maxOwner: maxOwner,
    );
    if (propError != null) {
      return _contradictionResult(
        state,
        maxOwner,
        propError,
        directHasKeys,
        directNotKeys,
      );
    }

    // Check if there is an exact symmetric closed-form solution when there
    // are no unsatisfied clauses, no failed accusations, and all remaining
    // undecided cards share the same possible non-envelope owner mask.
    final closedForm = _tryClosedFormSolution(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      handSizes: handSizes,
      clauses: clauses,
      failedTripleKeys: failedTripleKeys,
      maxOwner: maxOwner,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
    );
    if (closedForm != null) {
      return closedForm;
    }

    // Stage 3a: Try Exact DFS within node budget.
    final exactResult = _solveExactDfs(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      handSizes: handSizes,
      clauses: clauses,
      failedTripleKeys: failedTripleKeys,
      maxOwner: maxOwner,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
    );
    if (exactResult != null) {
      return exactResult;
    }

    // Stage 3b: Unbiased Sequential Importance Sampling fallback.
    return _solveWithSis(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      handSizes: handSizes,
      clauses: clauses,
      failedTripleKeys: failedTripleKeys,
      maxOwner: maxOwner,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
    );
  }

  String? _propagateConstraints({
    required GameState state,
    required List<CluedoCard> cards,
    required Map<CardCategory, List<int>> categoryIndices,
    required List<int> possibleOwners,
    required List<int> handSizes,
    required List<_Clause> clauses,
    required List<List<int>> failedTripleIndices,
    required int maxOwner,
  }) {
    final numCards = cards.length;
    bool changed = true;

    while (changed) {
      changed = false;

      // 1. Every card must have at least one possible owner.
      for (int c = 0; c < numCards; c++) {
        if (possibleOwners[c] == 0) {
          return 'Conflict on ${cards[c].name}: no valid owner remains.';
        }
      }

      // 2. Envelope uniqueness per category.
      for (final cat in CardCategory.values) {
        final indices = categoryIndices[cat]!;
        int lockedCount = 0;
        int possibleCount = 0;
        int lastPossible = -1;
        for (final c in indices) {
          if (possibleOwners[c] == 1) {
            lockedCount++;
          }
          if ((possibleOwners[c] & 1) != 0) {
            possibleCount++;
            lastPossible = c;
          }
        }
        if (lockedCount > 1) {
          return 'Conflict in ${cat.pluralLabel}: multiple cards locked to the Case File.';
        }
        if (possibleCount == 0) {
          return 'Conflict in ${cat.pluralLabel}: no card can be in the Case File.';
        }
        if (lockedCount == 1) {
          for (final c in indices) {
            if (possibleOwners[c] != 1 && (possibleOwners[c] & 1) != 0) {
              possibleOwners[c] &= ~1;
              changed = true;
            }
          }
        } else if (possibleCount == 1) {
          if (possibleOwners[lastPossible] != 1) {
            possibleOwners[lastPossible] = 1;
            changed = true;
          }
        }
      }

      // 2b. Failed accusation unit propagation.
      for (final triple in failedTripleIndices) {
        int lockedInEnv = 0;
        int unlockedCard = -1;
        for (final c in triple) {
          if (possibleOwners[c] == 1) {
            lockedInEnv++;
          } else {
            unlockedCard = c;
          }
        }
        if (lockedInEnv == 3) {
          return 'Conflict: all 3 cards of a failed accusation are locked to the Case File.';
        }
        if (lockedInEnv == 2 &&
            unlockedCard != -1 &&
            (possibleOwners[unlockedCard] & 1) != 0) {
          possibleOwners[unlockedCard] &= ~1;
          changed = true;
        }
      }

      // 3. Player (and public) hand capacity.
      for (int o = 1; o <= maxOwner; o++) {
        final bit = 1 << o;
        int certain = 0;
        int possible = 0;
        for (int c = 0; c < numCards; c++) {
          if (possibleOwners[c] == bit) certain++;
          if ((possibleOwners[c] & bit) != 0) possible++;
        }
        final cap = handSizes[o];
        if (certain > cap) {
          return 'Conflict for ${state.ownerName(o)}: assigned $certain cards, hand size is $cap.';
        }
        if (possible < cap) {
          return 'Conflict for ${state.ownerName(o)}: only $possible possible cards for hand size $cap.';
        }
        if (certain == cap) {
          for (int c = 0; c < numCards; c++) {
            if (possibleOwners[c] != bit && (possibleOwners[c] & bit) != 0) {
              possibleOwners[c] &= ~bit;
              changed = true;
            }
          }
        } else if (possible == cap) {
          for (int c = 0; c < numCards; c++) {
            if ((possibleOwners[c] & bit) != 0 && possibleOwners[c] != bit) {
              possibleOwners[c] = bit;
              changed = true;
            }
          }
        }
      }

      // 4. Disjunctive clause reduction.
      bool lockedInRule4 = false;
      for (int i = clauses.length - 1; i >= 0; i--) {
        final clause = clauses[i];
        final bit = 1 << clause.owner;
        bool satisfied = false;
        final filtered = <int>[];
        for (final c in clause.cardIndices) {
          if (possibleOwners[c] == bit) {
            satisfied = true;
            break;
          }
          if ((possibleOwners[c] & bit) != 0) {
            if (!filtered.contains(c)) {
              filtered.add(c);
            }
          }
        }
        if (satisfied) {
          clauses.removeAt(i);
          changed = true;
          continue;
        }
        if (filtered.isEmpty) {
          return clause.isClueCard
              ? 'Conflict for ${state.ownerName(clause.owner)}: '
                    'cannot hold any card matching a Clue Card reveal.'
              : 'Conflict for ${state.ownerName(clause.owner)}: '
                    'cannot hold any card from a clue they disproved.';
        }
        if (filtered.length != clause.cardIndices.length) {
          clause.cardIndices
            ..clear()
            ..addAll(filtered);
          changed = true;
        }
        if (filtered.length == 1) {
          final onlyCard = filtered.first;
          if (possibleOwners[onlyCard] != bit) {
            possibleOwners[onlyCard] = bit;
            changed = true;
            lockedInRule4 = true;
          }
          clauses.removeAt(i);
        }
      }
      if (lockedInRule4) {
        // Re-run reduction so newly locked cards satisfy remaining clauses
        // before Rule 5 checks remaining hand slots.
        continue;
      }

      // 5. Clause capacity & intersection saturation per player.
      for (int o = 1; o <= state.players.length; o++) {
        final bit = 1 << o;
        final playerClauses = clauses
            .where((cl) => cl.owner == o)
            .toList(growable: false);
        if (playerClauses.isEmpty) continue;

        int certain = 0;
        for (int c = 0; c < numCards; c++) {
          if (possibleOwners[c] == bit) certain++;
        }
        final remSlots = handSizes[o] - certain;
        if (remSlots <= 0) {
          final allClueCards = playerClauses.every((cl) => cl.isClueCard);
          return allClueCards
              ? 'Conflict for ${state.ownerName(o)}: hand is full but a Clue Card reveal remains unsatisfied.'
              : 'Conflict for ${state.ownerName(o)}: hand is full but a clue remains unsatisfied.';
        }

        if (remSlots == 1) {
          // Exact intersection deduction when only 1 unknown card slot remains.
          int intersectionMask = playerClauses.first.cardIndices.fold<int>(
            0,
            (mask, c) => mask | (1 << c),
          );
          for (int i = 1; i < playerClauses.length; i++) {
            final clMask = playerClauses[i].cardIndices.fold<int>(
              0,
              (mask, c) => mask | (1 << c),
            );
            intersectionMask &= clMask;
          }
          if (intersectionMask == 0) {
            return 'Conflict for ${state.ownerName(o)}: remaining clues share no card for the last slot.';
          }
          if ((intersectionMask & (intersectionMask - 1)) == 0) {
            final onlyCard = _singleBitIndex(intersectionMask);
            if (possibleOwners[onlyCard] != bit) {
              possibleOwners[onlyCard] = bit;
              changed = true;
            }
          }
          for (int c = 0; c < numCards; c++) {
            if (possibleOwners[c] != bit &&
                (possibleOwners[c] & bit) != 0 &&
                (intersectionMask & (1 << c)) == 0) {
              possibleOwners[c] &= ~bit;
              changed = true;
            }
          }
          continue;
        }

        // Exact maximum-disjoint-subset search (bounded) for remSlots >= 2.
        final rawMasks = <int>{};
        for (final cl in playerClauses) {
          int mask = 0;
          for (final c in cl.cardIndices) {
            mask |= 1 << c;
          }
          if (mask != 0) rawMasks.add(mask);
        }
        final sortedMasks = rawMasks.toList()
          ..sort((a, b) => _bitCount(a).compareTo(_bitCount(b)));
        // Drop strict supersets (subsumed clauses).
        final minimalMasks = <int>[];
        for (final m in sortedMasks) {
          if (minimalMasks.any((kept) => (kept & m) == kept)) continue;
          minimalMasks.add(m);
        }

        int bestCount = 0;
        int allowedMask =
            -1; // Bitwise AND of unions of all remSlots-sized disjoint sets.
        int nodes = 0;
        bool aborted = false;

        void searchDisjoint(int startIdx, int count, int usedMask) {
          if (aborted || bestCount > remSlots) return;
          nodes++;
          if (nodes > _disjointNodeBudget) {
            aborted = true;
            return;
          }
          if (count > bestCount) {
            bestCount = count;
          }
          if (count > remSlots) return;
          if (count == remSlots) {
            allowedMask = allowedMask == -1
                ? usedMask
                : (allowedMask & usedMask);
          }
          if (count + (minimalMasks.length - startIdx) < bestCount &&
              bestCount >= remSlots) {
            return;
          }
          for (int i = startIdx; i < minimalMasks.length; i++) {
            final m = minimalMasks[i];
            if ((usedMask & m) != 0) continue;
            searchDisjoint(i + 1, count + 1, usedMask | m);
            if (aborted || bestCount > remSlots) return;
          }
        }

        searchDisjoint(0, 0, 0);

        if (bestCount > remSlots) {
          return 'Conflict for ${state.ownerName(o)}: too many separate clues for $remSlots remaining cards.';
        }
        if (!aborted && bestCount == remSlots && allowedMask != -1) {
          for (int c = 0; c < numCards; c++) {
            if (possibleOwners[c] != bit &&
                (possibleOwners[c] & bit) != 0 &&
                (allowedMask & (1 << c)) == 0) {
              possibleOwners[c] &= ~bit;
              changed = true;
            }
          }
        }
      }
    }

    return null;
  }

  SolverResult? _tryClosedFormSolution({
    required GameState state,
    required List<CluedoCard> cards,
    required Map<CardCategory, List<int>> categoryIndices,
    required List<int> possibleOwners,
    required List<int> handSizes,
    required List<_Clause> clauses,
    required Set<String> failedTripleKeys,
    required int maxOwner,
    required Set<String> directHasKeys,
    required Set<String> directNotKeys,
  }) {
    if (clauses.isNotEmpty || failedTripleKeys.isNotEmpty) return null;

    final numCards = cards.length;
    final numPlayers = state.players.length;
    final remCap = List<int>.from(handSizes);
    remCap[kEnvelopeOwnerIndex] = 0;

    int sharedNonEnvMask = -1;
    int undecidedCount = 0;
    for (int c = 0; c < numCards; c++) {
      final mask = possibleOwners[c];
      if ((mask & (mask - 1)) == 0) {
        final owner = _singleBitIndex(mask);
        if (owner > 0) remCap[owner]--;
      } else {
        undecidedCount++;
        final nonEnvMask = mask & ~1;
        if (sharedNonEnvMask == -1) {
          sharedNonEnvMask = nonEnvMask;
        } else if (sharedNonEnvMask != nonEnvMask) {
          return null;
        }
      }
    }

    if (undecidedCount == 0) {
      // Completely solved! Handle deterministically.
      final envProbs = <String, double>{};
      final ownerProbs = <int, Map<String, double>>{
        for (int o = 0; o <= maxOwner; o++) o: <String, double>{},
      };
      for (int c = 0; c < numCards; c++) {
        final owner = _singleBitIndex(possibleOwners[c]);
        final cid = cards[c].id;
        envProbs[cid] = owner == kEnvelopeOwnerIndex ? 1.0 : 0.0;
        for (int o = 0; o <= maxOwner; o++) {
          ownerProbs[o]![cid] = owner == o ? 1.0 : 0.0;
        }
      }
      final sId =
          cards[categoryIndices[CardCategory.suspect]!.firstWhere(
                (c) => possibleOwners[c] == 1,
              )]
              .id;
      final wId =
          cards[categoryIndices[CardCategory.weapon]!.firstWhere(
                (c) => possibleOwners[c] == 1,
              )]
              .id;
      final rId =
          cards[categoryIndices[CardCategory.room]!.firstWhere(
                (c) => possibleOwners[c] == 1,
              )]
              .id;
      return _buildResult(
        state: state,
        cards: cards,
        categoryIndices: categoryIndices,
        possibleOwners: possibleOwners,
        maxOwner: maxOwner,
        envProbs: envProbs,
        ownerProbs: ownerProbs,
        topTriples: [
          SolutionTriple(
            suspectId: sId,
            weaponId: wId,
            roomId: rId,
            probability: 1.0,
          ),
        ],
        directHasKeys: directHasKeys,
        directNotKeys: directNotKeys,
        isExact: true,
        samplesEvaluated: 1,
      );
    }

    // Also verify every undecided card either can be in the envelope (bit 0)
    // or all undecided cards in the same category agree on bit 0.
    // Wait: if some cards in a category are eliminated from envelope by
    // manual "doesNotHave envelope" marks, symmetric weights still hold ONLY if
    // the non-envelope mask is identical across ALL undecided cards AND each
    // category has at least 1 envelope candidate (already ensured).
    // Even if one card is only in players (bit 0 cleared), the number of ways
    // to distribute remaining cards after picking an envelope triple is STILL
    // identical for every valid envelope triple because every remaining card
    // has the exact same non-envelope mask `sharedNonEnvMask`!
    final eligibleOwners = <int>[];
    int totalRemCap = 0;
    for (int o = 1; o <= numPlayers; o++) {
      if ((sharedNonEnvMask & (1 << o)) != 0) {
        eligibleOwners.add(o);
        totalRemCap += remCap[o];
      }
    }
    if (totalRemCap <= 0) return null;

    // Sanity check: every player with remCap > 0 must be in sharedNonEnvMask.
    for (int o = 1; o <= numPlayers; o++) {
      if (remCap[o] > 0 && (sharedNonEnvMask & (1 << o)) == 0) {
        return null;
      }
    }

    final envProbs = <String, double>{};
    final ownerProbs = <int, Map<String, double>>{
      for (int o = 0; o <= maxOwner; o++) o: <String, double>{},
    };

    final envCandidates = <CardCategory, List<int>>{};
    for (final cat in CardCategory.values) {
      envCandidates[cat] = categoryIndices[cat]!
          .where((c) => (possibleOwners[c] & 1) != 0)
          .toList(growable: false);
    }

    for (int c = 0; c < numCards; c++) {
      final cid = cards[c].id;
      final mask = possibleOwners[c];
      if ((mask & (mask - 1)) == 0) {
        final owner = _singleBitIndex(mask);
        envProbs[cid] = owner == kEnvelopeOwnerIndex ? 1.0 : 0.0;
        for (int o = 0; o <= maxOwner; o++) {
          ownerProbs[o]![cid] = owner == o ? 1.0 : 0.0;
        }
      } else {
        final catCands = envCandidates[cards[c].category]!;
        final pEnv = ((mask & 1) != 0) ? (1.0 / catCands.length) : 0.0;
        envProbs[cid] = pEnv;
        ownerProbs[kEnvelopeOwnerIndex]![cid] = pEnv;
        final pNonEnv = 1.0 - pEnv;
        for (int o = 1; o <= maxOwner; o++) {
          if (o <= numPlayers && (sharedNonEnvMask & (1 << o)) != 0) {
            ownerProbs[o]![cid] = pNonEnv * (remCap[o] / totalRemCap);
          } else {
            ownerProbs[o]![cid] = 0.0;
          }
        }
      }
    }

    final sCands = envCandidates[CardCategory.suspect]!;
    final wCands = envCandidates[CardCategory.weapon]!;
    final rCands = envCandidates[CardCategory.room]!;
    final tripleProb = 1.0 / (sCands.length * wCands.length * rCands.length);
    final topTriples = <SolutionTriple>[];
    for (final s in sCands) {
      for (final w in wCands) {
        for (final r in rCands) {
          topTriples.add(
            SolutionTriple(
              suspectId: cards[s].id,
              weaponId: cards[w].id,
              roomId: cards[r].id,
              probability: tripleProb,
            ),
          );
          if (topTriples.length >= 5) break;
        }
        if (topTriples.length >= 5) break;
      }
      if (topTriples.length >= 5) break;
    }

    return _buildResult(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      maxOwner: maxOwner,
      envProbs: envProbs,
      ownerProbs: ownerProbs,
      topTriples: topTriples,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
      isExact: true,
      samplesEvaluated: 1,
    );
  }

  SolverResult? _solveExactDfs({
    required GameState state,
    required List<CluedoCard> cards,
    required Map<CardCategory, List<int>> categoryIndices,
    required List<int> possibleOwners,
    required List<int> handSizes,
    required List<_Clause> clauses,
    required Set<String> failedTripleKeys,
    required int maxOwner,
    required Set<String> directHasKeys,
    required Set<String> directNotKeys,
  }) {
    final numCards = cards.length;
    final numPlayers = state.players.length;
    final assigned = List<int>.filled(numCards, -1);
    final remCap = List<int>.from(handSizes);
    remCap[kEnvelopeOwnerIndex] = 0;

    final baseUndecided = <int>[];
    for (int c = 0; c < numCards; c++) {
      final mask = possibleOwners[c];
      if ((mask & (mask - 1)) == 0) {
        final o = _singleBitIndex(mask);
        assigned[c] = o;
        if (o > 0) remCap[o]--;
      } else {
        baseUndecided.add(c);
      }
    }

    final envCands = <CardCategory, List<int>>{
      for (final cat in CardCategory.values)
        cat: categoryIndices[cat]!
            .where((c) => (possibleOwners[c] & 1) != 0)
            .toList(growable: false),
    };

    int nodes = 0;
    int validWorlds = 0;
    bool budgetExceeded = false;

    final envCounts = List<int>.filled(numCards, 0);
    final ownerCounts = List<List<int>>.generate(
      maxOwner + 1,
      (_) => List<int>.filled(numCards, 0),
    );
    final tripleCounts = <String, int>{};

    void dfsAssign(String tripleKey) {
      if (budgetExceeded) return;
      nodes++;
      if (nodes > _exactNodeBudget) {
        budgetExceeded = true;
        return;
      }

      // Check clause consistency and detect any forced single-card clause.
      int forcedCard = -1;
      int forcedOwner = -1;
      for (final cl in clauses) {
        final owner = cl.owner;
        final bit = 1 << owner;
        bool satisfied = false;
        int eligibleCount = 0;
        int lastEligible = -1;
        for (final c in cl.cardIndices) {
          if (assigned[c] == owner) {
            satisfied = true;
            break;
          }
          if (assigned[c] == -1 && (possibleOwners[c] & bit) != 0) {
            eligibleCount++;
            lastEligible = c;
          }
        }
        if (satisfied) continue;
        if (eligibleCount == 0 || remCap[owner] <= 0) return;
        if (eligibleCount == 1 && forcedCard == -1) {
          forcedCard = lastEligible;
          forcedOwner = owner;
        }
      }

      if (forcedCard != -1) {
        assigned[forcedCard] = forcedOwner;
        remCap[forcedOwner]--;
        dfsAssign(tripleKey);
        remCap[forcedOwner]++;
        assigned[forcedCard] = -1;
        return;
      }

      // Select unassigned card via MRV & check capacity feasibility.
      int bestCard = -1;
      int bestCount = 999;
      final eligiblePerPlayer = List<int>.filled(numPlayers + 1, 0);

      for (final c in baseUndecided) {
        if (assigned[c] != -1) continue;
        final mask = possibleOwners[c];
        int count = 0;
        for (int o = 1; o <= numPlayers; o++) {
          if (remCap[o] > 0 && (mask & (1 << o)) != 0) {
            count++;
            eligiblePerPlayer[o]++;
          }
        }
        if (count == 0) return;
        if (count < bestCount) {
          bestCount = count;
          bestCard = c;
        }
      }

      if (bestCard == -1) {
        // Complete valid world!
        validWorlds++;
        tripleCounts[tripleKey] = (tripleCounts[tripleKey] ?? 0) + 1;
        for (int c = 0; c < numCards; c++) {
          final o = assigned[c];
          ownerCounts[o][c]++;
          if (o == kEnvelopeOwnerIndex) envCounts[c]++;
        }
        return;
      }

      for (int o = 1; o <= numPlayers; o++) {
        if (remCap[o] > eligiblePerPlayer[o]) return;
      }

      final mask = possibleOwners[bestCard];
      for (int o = 1; o <= numPlayers; o++) {
        if (remCap[o] > 0 && (mask & (1 << o)) != 0) {
          assigned[bestCard] = o;
          remCap[o]--;
          dfsAssign(tripleKey);
          remCap[o]++;
          assigned[bestCard] = -1;
          if (budgetExceeded) return;
        }
      }
    }

    for (final s in envCands[CardCategory.suspect]!) {
      for (final w in envCands[CardCategory.weapon]!) {
        for (final r in envCands[CardCategory.room]!) {
          final tKey = '${cards[s].id}|${cards[w].id}|${cards[r].id}';
          if (failedTripleKeys.contains(tKey)) continue;

          final prevS = assigned[s];
          final prevW = assigned[w];
          final prevR = assigned[r];
          assigned[s] = kEnvelopeOwnerIndex;
          assigned[w] = kEnvelopeOwnerIndex;
          assigned[r] = kEnvelopeOwnerIndex;

          dfsAssign(tKey);

          assigned[s] = prevS;
          assigned[w] = prevW;
          assigned[r] = prevR;

          if (budgetExceeded) return null;
        }
      }
    }

    if (validWorlds == 0) {
      return _contradictionResult(
        state,
        maxOwner,
        'No consistent card distribution satisfies all clues, hand sizes, and failed accusations.',
        directHasKeys,
        directNotKeys,
      );
    }

    final envProbs = <String, double>{};
    final ownerProbs = <int, Map<String, double>>{
      for (int o = 0; o <= maxOwner; o++) o: <String, double>{},
    };
    for (int c = 0; c < numCards; c++) {
      final cid = cards[c].id;
      envProbs[cid] = envCounts[c] / validWorlds;
      for (int o = 0; o <= maxOwner; o++) {
        ownerProbs[o]![cid] = ownerCounts[o][c] / validWorlds;
      }
    }

    final sortedTriples = tripleCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topTriples = sortedTriples
        .take(5)
        .map((entry) {
          final parts = entry.key.split('|');
          return SolutionTriple(
            suspectId: parts[0],
            weaponId: parts[1],
            roomId: parts[2],
            probability: entry.value / validWorlds,
          );
        })
        .toList(growable: false);

    return _buildResult(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      maxOwner: maxOwner,
      envProbs: envProbs,
      ownerProbs: ownerProbs,
      topTriples: topTriples,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
      isExact: true,
      samplesEvaluated: validWorlds,
    );
  }

  SolverResult _solveWithSis({
    required GameState state,
    required List<CluedoCard> cards,
    required Map<CardCategory, List<int>> categoryIndices,
    required List<int> possibleOwners,
    required List<int> handSizes,
    required List<_Clause> clauses,
    required Set<String> failedTripleKeys,
    required int maxOwner,
    required Set<String> directHasKeys,
    required Set<String> directNotKeys,
  }) {
    final rng = math.Random(1337);
    final numCards = cards.length;
    final numPlayers = state.players.length;

    final baseAssigned = List<int>.filled(numCards, -1);
    final baseRemCap = List<int>.from(handSizes);
    baseRemCap[kEnvelopeOwnerIndex] = 0;
    final baseUndecided = <int>[];

    for (int c = 0; c < numCards; c++) {
      final mask = possibleOwners[c];
      if ((mask & (mask - 1)) == 0) {
        final o = _singleBitIndex(mask);
        baseAssigned[c] = o;
        if (o > 0) baseRemCap[o]--;
      } else {
        baseUndecided.add(c);
      }
    }

    final sCands = categoryIndices[CardCategory.suspect]!
        .where((c) => (possibleOwners[c] & 1) != 0)
        .toList(growable: false);
    final wCands = categoryIndices[CardCategory.weapon]!
        .where((c) => (possibleOwners[c] & 1) != 0)
        .toList(growable: false);
    final rCands = categoryIndices[CardCategory.room]!
        .where((c) => (possibleOwners[c] & 1) != 0)
        .toList(growable: false);

    final validEnvTriples = <List<int>>[];
    for (final s in sCands) {
      for (final w in wCands) {
        for (final r in rCands) {
          final key = '${cards[s].id}|${cards[w].id}|${cards[r].id}';
          if (!failedTripleKeys.contains(key)) {
            validEnvTriples.add([s, w, r]);
          }
        }
      }
    }

    if (validEnvTriples.isEmpty) {
      return _contradictionResult(
        state,
        maxOwner,
        'Every possible solution triple has been eliminated by failed accusations.',
        directHasKeys,
        directNotKeys,
      );
    }

    final samples = <_WeightedWorld>[];
    final assigned = List<int>.filled(numCards, -1);
    final remCap = List<int>.filled(maxOwner + 1, 0);
    final eligibleOwners = <int>[];
    final eligiblePerPlayer = List<int>.filled(numPlayers + 1, 0);
    final lastEligibleCardForPlayer = List<int>.filled(numPlayers + 1, -1);

    final logEnvTripleCount = math.log(validEnvTriples.length);

    for (
      int attempt = 0;
      attempt < _sisMaxAttempts && samples.length < _sisTargetSamples;
      attempt++
    ) {
      for (int c = 0; c < numCards; c++) {
        assigned[c] = baseAssigned[c];
      }
      for (int o = 0; o <= maxOwner; o++) {
        remCap[o] = baseRemCap[o];
      }

      double logWeight = logEnvTripleCount;
      final envPick = validEnvTriples[rng.nextInt(validEnvTriples.length)];
      assigned[envPick[0]] = kEnvelopeOwnerIndex;
      assigned[envPick[1]] = kEnvelopeOwnerIndex;
      assigned[envPick[2]] = kEnvelopeOwnerIndex;

      bool failed = false;

      while (true) {
        // Check clauses & detect deterministic forced assignment.
        int forcedCard = -1;
        int forcedOwner = -1;
        for (final cl in clauses) {
          final owner = cl.owner;
          final bit = 1 << owner;
          bool satisfied = false;
          int eligibleCount = 0;
          int lastEligible = -1;
          for (final c in cl.cardIndices) {
            if (assigned[c] == owner) {
              satisfied = true;
              break;
            }
            if (assigned[c] == -1 && (possibleOwners[c] & bit) != 0) {
              eligibleCount++;
              lastEligible = c;
            }
          }
          if (satisfied) continue;
          if (eligibleCount == 0 || remCap[owner] <= 0) {
            failed = true;
            break;
          }
          if (eligibleCount == 1 && forcedCard == -1) {
            forcedCard = lastEligible;
            forcedOwner = owner;
          }
        }
        if (failed) break;

        if (forcedCard != -1) {
          assigned[forcedCard] = forcedOwner;
          remCap[forcedOwner]--;
          continue;
        }

        // MRV card selection + capacity feasibility & forced player slots.
        int bestCard = -1;
        int bestCount = 999;
        for (int o = 1; o <= numPlayers; o++) {
          eligiblePerPlayer[o] = 0;
          lastEligibleCardForPlayer[o] = -1;
        }
        for (final c in baseUndecided) {
          if (assigned[c] != -1) continue;
          final mask = possibleOwners[c];
          int count = 0;
          for (int o = 1; o <= numPlayers; o++) {
            if (remCap[o] > 0 && (mask & (1 << o)) != 0) {
              count++;
              eligiblePerPlayer[o]++;
              lastEligibleCardForPlayer[o] = c;
            }
          }
          if (count == 0) {
            failed = true;
            break;
          }
          if (count < bestCount) {
            bestCount = count;
            bestCard = c;
          }
        }
        if (failed || bestCard == -1) break;

        int forcedCapOwner = -1;
        for (int o = 1; o <= numPlayers; o++) {
          if (remCap[o] > eligiblePerPlayer[o]) {
            failed = true;
            break;
          }
          if (remCap[o] > 0 &&
              remCap[o] == eligiblePerPlayer[o] &&
              forcedCapOwner == -1) {
            forcedCapOwner = o;
          }
        }
        if (failed) break;
        if (forcedCapOwner != -1) {
          final forcedC = lastEligibleCardForPlayer[forcedCapOwner];
          assigned[forcedC] = forcedCapOwner;
          remCap[forcedCapOwner]--;
          continue;
        }

        // Weighted sampling proportional to remaining hand capacity.
        eligibleOwners.clear();
        int sumCap = 0;
        final mask = possibleOwners[bestCard];
        for (int o = 1; o <= numPlayers; o++) {
          if (remCap[o] > 0 && (mask & (1 << o)) != 0) {
            eligibleOwners.add(o);
            sumCap += remCap[o];
          }
        }
        if (sumCap <= 0) {
          failed = true;
          break;
        }

        int draw = rng.nextInt(sumCap);
        int chosenOwner = eligibleOwners.last;
        for (final o in eligibleOwners) {
          draw -= remCap[o];
          if (draw < 0) {
            chosenOwner = o;
            break;
          }
        }
        logWeight += math.log(sumCap) - math.log(remCap[chosenOwner]);
        assigned[bestCard] = chosenOwner;
        remCap[chosenOwner]--;
      }

      if (failed) continue;

      // Final verification (all clauses satisfied and capacities exact).
      bool allOk = true;
      for (int o = 1; o <= numPlayers; o++) {
        if (remCap[o] != 0) {
          allOk = false;
          break;
        }
      }
      if (!allOk) continue;

      for (final cl in clauses) {
        if (!cl.cardIndices.any((c) => assigned[c] == cl.owner)) {
          allOk = false;
          break;
        }
      }
      if (!allOk) continue;

      final tripleKey =
          '${cards[envPick[0]].id}|${cards[envPick[1]].id}|${cards[envPick[2]].id}';
      samples.add(
        _WeightedWorld(
          tripleKey: tripleKey,
          owners: List<int>.from(assigned),
          logWeight: logWeight,
        ),
      );
    }

    if (samples.isEmpty) {
      final satStatus = _findAnyValidWorld(
        cards: cards,
        categoryIndices: categoryIndices,
        possibleOwners: possibleOwners,
        handSizes: handSizes,
        clauses: clauses,
        failedTripleKeys: failedTripleKeys,
        numPlayers: numPlayers,
      );
      if (satStatus == _SatStatus.unsatisfiable) {
        return _contradictionResult(
          state,
          maxOwner,
          'No consistent card distribution satisfies all clues, hand sizes, and failed accusations.',
          directHasKeys,
          directNotKeys,
        );
      }
      return _inconclusiveResult(
        state: state,
        cards: cards,
        categoryIndices: categoryIndices,
        possibleOwners: possibleOwners,
        handSizes: handSizes,
        maxOwner: maxOwner,
        directHasKeys: directHasKeys,
        directNotKeys: directNotKeys,
        reason:
            'Too tightly constrained for quick probability estimation; proven deductions are still shown.',
      );
    }

    double maxLogW = samples.first.logWeight;
    for (int i = 1; i < samples.length; i++) {
      if (samples[i].logWeight > maxLogW) maxLogW = samples[i].logWeight;
    }

    double totalW = 0.0;
    final envW = List<double>.filled(numCards, 0.0);
    final ownerW = List<List<double>>.generate(
      maxOwner + 1,
      (_) => List<double>.filled(numCards, 0.0),
    );
    final tripleW = <String, double>{};

    for (final s in samples) {
      final w = math.exp(s.logWeight - maxLogW);
      totalW += w;
      tripleW[s.tripleKey] = (tripleW[s.tripleKey] ?? 0.0) + w;
      for (int c = 0; c < numCards; c++) {
        final o = s.owners[c];
        ownerW[o][c] += w;
        if (o == kEnvelopeOwnerIndex) envW[c] += w;
      }
    }

    final envProbs = <String, double>{};
    final ownerProbs = <int, Map<String, double>>{
      for (int o = 0; o <= maxOwner; o++) o: <String, double>{},
    };
    for (int c = 0; c < numCards; c++) {
      final cid = cards[c].id;
      envProbs[cid] = envW[c] / totalW;
      for (int o = 0; o <= maxOwner; o++) {
        ownerProbs[o]![cid] = ownerW[o][c] / totalW;
      }
    }

    final sortedTriples = tripleW.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topTriples = sortedTriples
        .take(5)
        .map((entry) {
          final parts = entry.key.split('|');
          return SolutionTriple(
            suspectId: parts[0],
            weaponId: parts[1],
            roomId: parts[2],
            probability: entry.value / totalW,
          );
        })
        .toList(growable: false);

    return _buildResult(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      maxOwner: maxOwner,
      envProbs: envProbs,
      ownerProbs: ownerProbs,
      topTriples: topTriples,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
      isExact: false,
      samplesEvaluated: samples.length,
    );
  }

  _SatStatus _findAnyValidWorld({
    required List<CluedoCard> cards,
    required Map<CardCategory, List<int>> categoryIndices,
    required List<int> possibleOwners,
    required List<int> handSizes,
    required List<_Clause> clauses,
    required Set<String> failedTripleKeys,
    required int numPlayers,
  }) {
    final numCards = cards.length;
    final assigned = List<int>.filled(numCards, -1);
    final remCap = List<int>.from(handSizes);
    remCap[kEnvelopeOwnerIndex] = 0;

    final baseUndecided = <int>[];
    for (int c = 0; c < numCards; c++) {
      final mask = possibleOwners[c];
      if ((mask & (mask - 1)) == 0) {
        final o = _singleBitIndex(mask);
        assigned[c] = o;
        if (o > 0) remCap[o]--;
      } else {
        baseUndecided.add(c);
      }
    }

    final sCands = categoryIndices[CardCategory.suspect]!
        .where((c) => (possibleOwners[c] & 1) != 0)
        .toList(growable: false);
    final wCands = categoryIndices[CardCategory.weapon]!
        .where((c) => (possibleOwners[c] & 1) != 0)
        .toList(growable: false);
    final rCands = categoryIndices[CardCategory.room]!
        .where((c) => (possibleOwners[c] & 1) != 0)
        .toList(growable: false);

    int nodes = 0;
    bool found = false;
    bool budgetExceeded = false;

    void dfs() {
      if (found || budgetExceeded) return;
      nodes++;
      if (nodes > _satNodeBudget) {
        budgetExceeded = true;
        return;
      }

      int forcedCard = -1;
      int forcedOwner = -1;
      for (final cl in clauses) {
        final owner = cl.owner;
        final bit = 1 << owner;
        bool satisfied = false;
        int eligibleCount = 0;
        int lastEligible = -1;
        for (final c in cl.cardIndices) {
          if (assigned[c] == owner) {
            satisfied = true;
            break;
          }
          if (assigned[c] == -1 && (possibleOwners[c] & bit) != 0) {
            eligibleCount++;
            lastEligible = c;
          }
        }
        if (satisfied) continue;
        if (eligibleCount == 0 || remCap[owner] <= 0) return;
        if (eligibleCount == 1 && forcedCard == -1) {
          forcedCard = lastEligible;
          forcedOwner = owner;
        }
      }

      if (forcedCard != -1) {
        assigned[forcedCard] = forcedOwner;
        remCap[forcedOwner]--;
        dfs();
        remCap[forcedOwner]++;
        assigned[forcedCard] = -1;
        return;
      }

      int bestCard = -1;
      int bestCount = 999;
      final eligiblePerPlayer = List<int>.filled(numPlayers + 1, 0);
      final lastForPlayer = List<int>.filled(numPlayers + 1, -1);

      for (final c in baseUndecided) {
        if (assigned[c] != -1) continue;
        final mask = possibleOwners[c];
        int count = 0;
        for (int o = 1; o <= numPlayers; o++) {
          if (remCap[o] > 0 && (mask & (1 << o)) != 0) {
            count++;
            eligiblePerPlayer[o]++;
            lastForPlayer[o] = c;
          }
        }
        if (count == 0) return;
        if (count < bestCount) {
          bestCount = count;
          bestCard = c;
        }
      }

      if (bestCard == -1) {
        found = true;
        return;
      }

      for (int o = 1; o <= numPlayers; o++) {
        if (remCap[o] > eligiblePerPlayer[o]) return;
      }
      for (int o = 1; o <= numPlayers; o++) {
        if (remCap[o] > 0 && remCap[o] == eligiblePerPlayer[o]) {
          final forcedC = lastForPlayer[o];
          assigned[forcedC] = o;
          remCap[o]--;
          dfs();
          remCap[o]++;
          assigned[forcedC] = -1;
          return;
        }
      }

      final mask = possibleOwners[bestCard];
      for (int o = 1; o <= numPlayers; o++) {
        if (remCap[o] > 0 && (mask & (1 << o)) != 0) {
          assigned[bestCard] = o;
          remCap[o]--;
          dfs();
          remCap[o]++;
          assigned[bestCard] = -1;
          if (found || budgetExceeded) return;
        }
      }
    }

    for (final s in sCands) {
      for (final w in wCands) {
        for (final r in rCands) {
          final key = '${cards[s].id}|${cards[w].id}|${cards[r].id}';
          if (failedTripleKeys.contains(key)) continue;

          final prevS = assigned[s];
          final prevW = assigned[w];
          final prevR = assigned[r];
          assigned[s] = kEnvelopeOwnerIndex;
          assigned[w] = kEnvelopeOwnerIndex;
          assigned[r] = kEnvelopeOwnerIndex;

          dfs();

          assigned[s] = prevS;
          assigned[w] = prevW;
          assigned[r] = prevR;

          if (found) return _SatStatus.satisfiable;
          if (budgetExceeded) return _SatStatus.unknown;
        }
      }
    }

    return _SatStatus.unsatisfiable;
  }

  SolverResult _buildResult({
    required GameState state,
    required List<CluedoCard> cards,
    required Map<CardCategory, List<int>> categoryIndices,
    required List<int> possibleOwners,
    required int maxOwner,
    required Map<String, double> envProbs,
    required Map<int, Map<String, double>> ownerProbs,
    required List<SolutionTriple> topTriples,
    required Set<String> directHasKeys,
    required Set<String> directNotKeys,
    required bool isExact,
    required int samplesEvaluated,
    bool isInconclusive = false,
    String? inconclusiveReason,
  }) {
    final deducedHasKeys = <String>{};
    final deducedNotKeys = <String>{};

    bool isProvenHas(int owner, int cardIdx) {
      if (isExact) {
        return (ownerProbs[owner]?[cards[cardIdx].id] ?? 0.0) >= _probOneTol;
      }
      return possibleOwners[cardIdx] == (1 << owner);
    }

    bool isProvenNot(int owner, int cardIdx) {
      if (isExact) {
        return (ownerProbs[owner]?[cards[cardIdx].id] ?? 0.0) <= _probZeroTol;
      }
      return (possibleOwners[cardIdx] & (1 << owner)) == 0;
    }

    for (int cIdx = 0; cIdx < cards.length; cIdx++) {
      final cid = cards[cIdx].id;
      for (int o = 0; o <= maxOwner; o++) {
        final key = markKey(o, cid);
        if (isProvenHas(o, cIdx) && !directHasKeys.contains(key)) {
          deducedHasKeys.add(key);
        } else if (isProvenNot(o, cIdx) && !directNotKeys.contains(key)) {
          deducedNotKeys.add(key);
        }
      }
    }

    final rankedByCategory = <CardCategory, List<CardProbability>>{};
    for (final cat in CardCategory.values) {
      final list =
          categoryIndices[cat]!.map((cIdx) {
            final card = cards[cIdx];
            int? lockedOwner;
            for (int o = 0; o <= maxOwner; o++) {
              if (isProvenHas(o, cIdx)) {
                lockedOwner = o;
                break;
              }
            }
            return CardProbability(
              card: card,
              probability: envProbs[card.id] ?? 0.0,
              lockedOwnerIndex: lockedOwner,
              isProvenNotInEnvelope: isProvenNot(kEnvelopeOwnerIndex, cIdx),
            );
          }).toList()..sort((a, b) {
            final cmp = b.probability.compareTo(a.probability);
            if (cmp != 0) return cmp;
            return a.card.name.compareTo(b.card.name);
          });
      rankedByCategory[cat] = list;
    }

    final recommendation = _buildRecommendation(state, rankedByCategory);

    return SolverResult(
      envelopeProbabilities: envProbs,
      ownerProbabilities: ownerProbs,
      topTriples: topTriples,
      rankedByCategory: rankedByCategory,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
      deducedHasKeys: deducedHasKeys,
      deducedNotKeys: deducedNotKeys,
      recommendedSuggestion: recommendation,
      isExact: isExact,
      samplesEvaluated: samplesEvaluated,
      hasContradiction: false,
      isInconclusive: isInconclusive,
      inconclusiveReason: inconclusiveReason,
    );
  }

  SuggestionRecommendation? _buildRecommendation(
    GameState state,
    Map<CardCategory, List<CardProbability>> rankedByCategory,
  ) {
    final allSolved = CardCategory.values.every(
      (cat) => rankedByCategory[cat]?.first.isSolvedInEnvelope ?? false,
    );
    if (allSolved) return null;

    final myOwner = state.myOwnerIndex;
    final hasPublic = state.publicCardIds.isNotEmpty;
    final publicOwner = state.publicOwnerIndex;

    CategorySuggestion pick(CardCategory cat) {
      final list = rankedByCategory[cat]!;
      final isCatSolved = list.first.isSolvedInEnvelope;
      if (isCatSolved) {
        // 1. Prefer a card held by "Me" (known via setup, clues, or deduction).
        for (final cp in list) {
          if ((myOwner != null && cp.lockedOwnerIndex == myOwner) ||
              state.myCardIds.contains(cp.card.id)) {
            return CategorySuggestion(
              cardId: cp.card.id,
              reason: 'Solved — bluff with your card',
            );
          }
        }
        // 2. Otherwise prefer a face-up public card (no opponent can show it).
        if (hasPublic) {
          for (final cp in list) {
            if (cp.lockedOwnerIndex == publicOwner ||
                state.publicCardIds.contains(cp.card.id)) {
              return CategorySuggestion(
                cardId: cp.card.id,
                reason: 'Solved — use public card',
              );
            }
          }
        }
        // 3. Otherwise suggest the solved Case File card itself.
        return CategorySuggestion(
          cardId: list.first.card.id,
          reason: 'Solved — use Case File card',
        );
      }

      CardProbability? best;
      double bestEntropy = -1.0;
      for (final cp in list) {
        if (cp.isEliminated || cp.isSolvedInEnvelope) continue;
        final p = cp.probability;
        if (p <= _probZeroTol || p >= _probOneTol) continue;
        final entropy = -(p * math.log(p) + (1.0 - p) * math.log(1.0 - p));
        if (entropy > bestEntropy) {
          bestEntropy = entropy;
          best = cp;
        }
      }
      best ??= list.first;
      return CategorySuggestion(
        cardId: best.card.id,
        reason: 'Best split (${(best.probability * 100).round()}%)',
      );
    }

    return SuggestionRecommendation(
      suspect: pick(CardCategory.suspect),
      weapon: pick(CardCategory.weapon),
      room: pick(CardCategory.room),
    );
  }

  SolverResult _inconclusiveResult({
    required GameState state,
    required List<CluedoCard> cards,
    required Map<CardCategory, List<int>> categoryIndices,
    required List<int> possibleOwners,
    required List<int> handSizes,
    required int maxOwner,
    required Set<String> directHasKeys,
    required Set<String> directNotKeys,
    required String reason,
  }) {
    final envProbs = <String, double>{};
    final ownerProbs = <int, Map<String, double>>{
      for (int o = 0; o <= maxOwner; o++) o: <String, double>{},
    };
    final envCandidates = <CardCategory, int>{};
    for (final cat in CardCategory.values) {
      envCandidates[cat] = categoryIndices[cat]!
          .where((c) => (possibleOwners[c] & 1) != 0)
          .length;
    }

    for (int c = 0; c < cards.length; c++) {
      final cid = cards[c].id;
      final mask = possibleOwners[c];
      if ((mask & (mask - 1)) == 0) {
        final owner = _singleBitIndex(mask);
        envProbs[cid] = owner == kEnvelopeOwnerIndex ? 1.0 : 0.0;
        for (int o = 0; o <= maxOwner; o++) {
          ownerProbs[o]![cid] = owner == o ? 1.0 : 0.0;
        }
      } else {
        final catCount = envCandidates[cards[c].category]!;
        final pEnv = ((mask & 1) != 0 && catCount > 0) ? 1.0 / catCount : 0.0;
        envProbs[cid] = pEnv;
        ownerProbs[kEnvelopeOwnerIndex]![cid] = pEnv;
        int ownerCount = 0;
        for (int o = 1; o <= maxOwner; o++) {
          if ((mask & (1 << o)) != 0) ownerCount++;
        }
        for (int o = 1; o <= maxOwner; o++) {
          ownerProbs[o]![cid] = (mask & (1 << o)) != 0 && ownerCount > 0
              ? (1.0 - pEnv) / ownerCount
              : 0.0;
        }
      }
    }

    return _buildResult(
      state: state,
      cards: cards,
      categoryIndices: categoryIndices,
      possibleOwners: possibleOwners,
      maxOwner: maxOwner,
      envProbs: envProbs,
      ownerProbs: ownerProbs,
      topTriples: const [],
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
      isExact: false,
      samplesEvaluated: 0,
      isInconclusive: true,
      inconclusiveReason: reason,
    );
  }

  SolverResult _contradictionResult(
    GameState state,
    int maxOwner,
    String reason,
    Set<String> directHasKeys,
    Set<String> directNotKeys,
  ) {
    final cards = state.cards;
    final envProbs = {for (final c in cards) c.id: 0.0};
    final ownerProbs = {
      for (int o = 0; o <= maxOwner; o++) o: {for (final c in cards) c.id: 0.0},
    };
    final ranked = <CardCategory, List<CardProbability>>{
      for (final cat in CardCategory.values)
        cat: cards
            .where((c) => c.category == cat)
            .map(
              (c) => CardProbability(
                card: c,
                probability: 0.0,
                lockedOwnerIndex: null,
                isProvenNotInEnvelope: false,
              ),
            )
            .toList(growable: false),
    };
    return SolverResult(
      envelopeProbabilities: envProbs,
      ownerProbabilities: ownerProbs,
      topTriples: const [],
      rankedByCategory: ranked,
      directHasKeys: directHasKeys,
      directNotKeys: directNotKeys,
      deducedHasKeys: const {},
      deducedNotKeys: const {},
      recommendedSuggestion: null,
      isExact: false,
      samplesEvaluated: 0,
      hasContradiction: true,
      contradictionReason: reason,
    );
  }

  int _singleBitIndex(int mask) {
    int idx = 0;
    int m = mask;
    while ((m & 1) == 0) {
      m >>= 1;
      idx++;
    }
    return idx;
  }

  int _bitCount(int mask) {
    int count = 0;
    int m = mask;
    while (m != 0) {
      m &= m - 1;
      count++;
    }
    return count;
  }
}
