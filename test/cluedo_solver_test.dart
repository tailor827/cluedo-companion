import 'package:flutter_test/flutter_test.dart';

import 'package:clues/engine/cluedo_solver.dart';
import 'package:clues/models/cluedo_card.dart';
import 'package:clues/models/game_models.dart';
import 'package:clues/state/game_controller.dart';

GameState _baseFourPlayerState({
  Set<String> myCardIds = const {},
  List<ClueEvent> clues = const [],
  List<ClueCardEvent> clueCardEvents = const [],
  List<AccusationEvent> failedAccusations = const [],
  Map<String, ManualMarkType> manualMarks = const {},
}) {
  return GameState(
    edition: CluedoEdition.classicUk,
    players: const [
      PlayerConfig(id: 'p1', name: 'You', handSize: 5, isMe: true),
      PlayerConfig(id: 'p2', name: 'Alice', handSize: 5),
      PlayerConfig(id: 'p3', name: 'Bob', handSize: 4),
      PlayerConfig(id: 'p4', name: 'Carol', handSize: 4),
    ],
    myCardIds: myCardIds,
    clues: clues,
    clueCardEvents: clueCardEvents,
    failedAccusations: failedAccusations,
    manualMarks: manualMarks,
  );
}

void main() {
  const solver = CluedoSolver();

  group('CluedoSolver', () {
    test('1. Initial uniform priors with known player hand', () {
      final state = _baseFourPlayerState(
        myCardIds: {'white', 'candlestick', 'kitchen', 'hall', 'ballroom'},
      );
      final result = solver.solve(state);

      expect(result.hasContradiction, isFalse);
      expect(result.isExact, isTrue);

      // Own cards have 0% envelope probability.
      for (final cid in state.myCardIds) {
        expect(result.envelopeProbabilities[cid], 0.0);
      }

      // Remaining counts: 5 suspects, 5 weapons, 6 rooms.
      expect(result.envelopeProbabilities['scarlett'], closeTo(1 / 5, 1e-9));
      expect(result.envelopeProbabilities['dagger'], closeTo(1 / 5, 1e-9));
      expect(result.envelopeProbabilities['study'], closeTo(1 / 6, 1e-9));

      // Each category sums to 1.0.
      for (final cat in CardCategory.values) {
        final cards = CluedoEditionData.cardsByCategory(state.edition, cat);
        final sum = cards.fold<double>(
          0.0,
          (acc, c) => acc + (result.envelopeProbabilities[c.id] ?? 0.0),
        );
        expect(sum, closeTo(1.0, 1e-9));
      }
    });

    test('2. Passed-player elimination solves Case File when all pass', () {
      final state = _baseFourPlayerState(
        myCardIds: {'white', 'candlestick', 'kitchen', 'hall', 'ballroom'},
        clues: const [
          ClueEvent(
            id: 'c1',
            suggesterIndex: 0,
            suspectId: 'scarlett',
            weaponId: 'dagger',
            roomId: 'study',
            passedPlayerIndices: [1, 2, 3],
            responderIndex: null,
          ),
        ],
      );
      final result = solver.solve(state);

      expect(result.hasContradiction, isFalse);
      expect(result.isFullySolved, isTrue);
      expect(result.envelopeProbabilities['scarlett'], closeTo(1.0, 1e-9));
      expect(result.envelopeProbabilities['dagger'], closeTo(1.0, 1e-9));
      expect(result.envelopeProbabilities['study'], closeTo(1.0, 1e-9));
      expect(result.topTriples.first.probability, closeTo(1.0, 1e-9));
      expect(result.topTriples.first.suspectId, 'scarlett');
      expect(result.topTriples.first.weaponId, 'dagger');
      expect(result.topTriples.first.roomId, 'study');
    });

    test('3. Disjunctive clause deduction resolves single remaining card', () {
      // Bob (index 2, owner 3) disproves (scarlett, rope, kitchen).
      // You hold scarlett & rope -> Bob MUST hold kitchen!
      final state = _baseFourPlayerState(
        myCardIds: {'scarlett', 'rope', 'hall', 'ballroom', 'candlestick'},
        clues: const [
          ClueEvent(
            id: 'c1',
            suggesterIndex: 1,
            suspectId: 'scarlett',
            weaponId: 'rope',
            roomId: 'kitchen',
            passedPlayerIndices: [],
            responderIndex: 2,
            shownCardId: null,
          ),
        ],
      );
      final result = solver.solve(state);

      expect(result.hasContradiction, isFalse);
      expect(
        result.ownerProbabilities[playerOwnerIndex(2)]!['kitchen'],
        closeTo(1.0, 1e-9),
      );
      expect(result.envelopeProbabilities['kitchen'], closeTo(0.0, 1e-9));
      expect(
        result.deducedHasKeys.contains(markKey(playerOwnerIndex(2), 'kitchen')),
        isTrue,
      );
    });

    test('4. Hand-size saturation eliminates player from all other cards', () {
      // Carol (index 3, owner 4) has handSize 4; she explicitly holds 4 cards.
      final state = _baseFourPlayerState(
        myCardIds: {'white', 'candlestick', 'kitchen', 'hall', 'ballroom'},
        manualMarks: {
          markKey(playerOwnerIndex(3), 'mustard'): ManualMarkType.has,
          markKey(playerOwnerIndex(3), 'rope'): ManualMarkType.has,
          markKey(playerOwnerIndex(3), 'library'): ManualMarkType.has,
          markKey(playerOwnerIndex(3), 'study'): ManualMarkType.has,
        },
      );
      final result = solver.solve(state);

      expect(result.hasContradiction, isFalse);
      final carolProbs = result.ownerProbabilities[playerOwnerIndex(3)]!;
      expect(carolProbs['mustard'], 1.0);
      expect(carolProbs['rope'], 1.0);
      expect(carolProbs['library'], 1.0);
      expect(carolProbs['study'], 1.0);
      expect(carolProbs['scarlett'], 0.0);
      expect(carolProbs['dagger'], 0.0);
      expect(carolProbs['lounge'], 0.0);
    });

    test('5. Failed accusation rules out exact triple', () {
      // Narrow down to 2 suspects, 1 weapon, 1 room, then rule out one triple.
      final state = _baseFourPlayerState(
        myCardIds: {'white', 'green', 'peacock', 'plum', 'candlestick'},
        manualMarks: {
          markKey(playerOwnerIndex(1), 'dagger'): ManualMarkType.has,
          markKey(playerOwnerIndex(1), 'lead_pipe'): ManualMarkType.has,
          markKey(playerOwnerIndex(1), 'revolver'): ManualMarkType.has,
          markKey(playerOwnerIndex(1), 'rope'): ManualMarkType.has,
          markKey(playerOwnerIndex(1), 'kitchen'): ManualMarkType.has,
          markKey(playerOwnerIndex(2), 'ballroom'): ManualMarkType.has,
          markKey(playerOwnerIndex(2), 'conservatory'): ManualMarkType.has,
          markKey(playerOwnerIndex(2), 'billiard_room'): ManualMarkType.has,
          markKey(playerOwnerIndex(2), 'library'): ManualMarkType.has,
          markKey(playerOwnerIndex(3), 'study'): ManualMarkType.has,
          markKey(playerOwnerIndex(3), 'hall'): ManualMarkType.has,
          markKey(playerOwnerIndex(3), 'lounge'): ManualMarkType.has,
        },
        failedAccusations: const [
          AccusationEvent(
            id: 'a1',
            accuserIndex: 0,
            suspectId: 'scarlett',
            weaponId: 'spanner',
            roomId: 'dining_room',
          ),
        ],
      );
      final result = solver.solve(state);

      expect(result.hasContradiction, isFalse);
      expect(result.envelopeProbabilities['scarlett'], 0.0);
      expect(result.envelopeProbabilities['mustard'], 1.0);
      expect(result.envelopeProbabilities['spanner'], 1.0);
      expect(result.envelopeProbabilities['dining_room'], 1.0);
    });

    test(
      '6. SIS normalization invariants on 6-player board with secret clues',
      () {
        final state = GameState(
          edition: CluedoEdition.classicUk,
          players: const [
            PlayerConfig(id: 'p1', name: 'You', handSize: 3, isMe: true),
            PlayerConfig(id: 'p2', name: 'Alice', handSize: 3),
            PlayerConfig(id: 'p3', name: 'Bob', handSize: 3),
            PlayerConfig(id: 'p4', name: 'Carol', handSize: 3),
            PlayerConfig(id: 'p5', name: 'Dave', handSize: 3),
            PlayerConfig(id: 'p6', name: 'Eve', handSize: 3),
          ],
          myCardIds: const {'white', 'rope', 'kitchen'},
          clues: const [
            ClueEvent(
              id: 'c1',
              suggesterIndex: 1,
              suspectId: 'scarlett',
              weaponId: 'dagger',
              roomId: 'study',
              passedPlayerIndices: [2],
              responderIndex: 3,
            ),
            ClueEvent(
              id: 'c2',
              suggesterIndex: 2,
              suspectId: 'mustard',
              weaponId: 'revolver',
              roomId: 'library',
              passedPlayerIndices: [3, 4],
              responderIndex: 5,
            ),
            ClueEvent(
              id: 'c3',
              suggesterIndex: 4,
              suspectId: 'green',
              weaponId: 'lead_pipe',
              roomId: 'hall',
              passedPlayerIndices: [5, 0],
              responderIndex: 1,
            ),
          ],
        );

        final result = solver.solve(state);
        expect(result.hasContradiction, isFalse);
        expect(result.samplesEvaluated, greaterThan(0));

        // Envelope sums to 1.0 per category.
        for (final cat in CardCategory.values) {
          final cards = CluedoEditionData.cardsByCategory(state.edition, cat);
          final sum = cards.fold<double>(
            0.0,
            (acc, c) => acc + (result.envelopeProbabilities[c.id] ?? 0.0),
          );
          expect(sum, closeTo(1.0, 1e-6));
        }

        // Owner probs sum to 1.0 per card.
        for (final card in state.cards) {
          double sum = 0.0;
          for (int o = 0; o <= state.players.length; o++) {
            sum += result.ownerProbabilities[o]?[card.id] ?? 0.0;
          }
          expect(sum, closeTo(1.0, 1e-6));
        }

        // Player probs sum to handSize per player.
        for (int p = 0; p < state.players.length; p++) {
          final o = playerOwnerIndex(p);
          double sum = 0.0;
          for (final card in state.cards) {
            sum += result.ownerProbabilities[o]?[card.id] ?? 0.0;
          }
          expect(sum, closeTo(state.players[p].handSize.toDouble(), 1e-6));
        }
      },
    );

    test('7. Contradiction detection on conflicting marks', () {
      final state = _baseFourPlayerState(
        myCardIds: {'scarlett'},
        manualMarks: {
          markKey(kEnvelopeOwnerIndex, 'scarlett'): ManualMarkType.has,
        },
      );
      final result = solver.solve(state);

      expect(result.hasContradiction, isTrue);
      expect(result.contradictionReason, isNotNull);
      expect(result.contradictionReason, isNotEmpty);
    });

    test('8. GameState JSON serialization round-trip', () {
      final demo = GameController.createDemoGame();
      final json = demo.toJson();
      final restored = GameState.fromJson(json);

      expect(restored.edition, demo.edition);
      expect(restored.players.length, demo.players.length);
      expect(restored.myCardIds, demo.myCardIds);
      expect(restored.clues.length, demo.clues.length);
      expect(restored.failedAccusations.length, demo.failedAccusations.length);

      final demoRes = solver.solve(demo);
      final restoredRes = solver.solve(restored);
      expect(restoredRes.hasContradiction, isFalse);
      expect(restoredRes.topTriples.first.key, demoRes.topTriples.first.key);
    });

    test('9. Demo game solves cleanly without contradiction', () {
      final demo = GameController.createDemoGame();
      final result = solver.solve(demo);

      expect(result.hasContradiction, isFalse);
      expect(result.topTriples, isNotEmpty);
      expect(result.topTriples.first.probability, greaterThan(0.0));
      // Carol passed on dagger in demo_6, narrowing demo_2 (mustard/dagger/study)
      expect(
        result.ownerProbabilities[playerOwnerIndex(3)]!['dagger'],
        closeTo(0.0, 1e-6),
      );
    });

    test('10. 2023 Cluedo edition contains the expected 21 cards', () {
      final cards = CluedoEditionData.cardsFor(CluedoEdition.modern2023);
      final names = cards.map((c) => c.name).toSet();

      expect(cards.length, 21);
      expect(names, contains('Chef White'));
      expect(names, contains('Mayor Green'));
      expect(names, contains('Solicitor Peacock'));
      expect(names, contains('Colonel Mustard'));
      expect(names, contains('Professor Plum'));
      expect(names, contains('Miss Scarlett'));
      expect(names, contains('Wrench'));
    });

    test(
      '11. ClueCardEvent cardRevealed handles player reveal and Case File',
      () {
        final playerReveal = _baseFourPlayerState(
          clueCardEvents: const [
            ClueCardEvent(
              id: 'cc1',
              type: ClueCardEventType.cardRevealed,
              ownerIndex: 2, // Alice
              cardId: 'rope',
            ),
          ],
        );
        final res1 = solver.solve(playerReveal);
        expect(res1.hasContradiction, isFalse);
        expect(res1.ownerProbabilities[2]!['rope'], closeTo(1.0, 1e-9));
        expect(res1.envelopeProbabilities['rope'], closeTo(0.0, 1e-9));

        final envelopeReveal = _baseFourPlayerState(
          clueCardEvents: const [
            ClueCardEvent(
              id: 'cc2',
              type: ClueCardEventType.cardRevealed,
              ownerIndex: kEnvelopeOwnerIndex,
              cardId: 'rope',
            ),
          ],
        );
        final res2 = solver.solve(envelopeReveal);
        expect(res2.hasContradiction, isFalse);
        expect(res2.envelopeProbabilities['rope'], closeTo(1.0, 1e-9));
        expect(res2.envelopeProbabilities['dagger'], closeTo(0.0, 1e-9));
      },
    );

    test(
      '12. ClueCardEvent category elimination and secret reveal deduce cards',
      () {
        final noWeapons = _baseFourPlayerState(
          clueCardEvents: const [
            ClueCardEvent(
              id: 'cc1',
              type: ClueCardEventType.noCardsInCategory,
              ownerIndex: 3, // Bob
              category: CardCategory.weapon,
            ),
          ],
        );
        final resNo = solver.solve(noWeapons);
        expect(resNo.hasContradiction, isFalse);
        for (final w in CluedoEditionData.cardsByCategory(
          CluedoEdition.classicUk,
          CardCategory.weapon,
        )) {
          expect(resNo.ownerProbabilities[3]![w.id], closeTo(0.0, 1e-9));
        }

        // Alice secretly holds a weapon; you hold 4 weapons and Alice does not
        // have revolver -> forces Alice to hold rope (leaving revolver for Case File).
        final secretWeapon = _baseFourPlayerState(
          myCardIds: {'candlestick', 'dagger', 'lead_pipe', 'spanner'},
          clueCardEvents: const [
            ClueCardEvent(
              id: 'cc2',
              type: ClueCardEventType.hasCardInCategory,
              ownerIndex: 2, // Alice
              category: CardCategory.weapon,
            ),
            ClueCardEvent(
              id: 'cc3',
              type: ClueCardEventType.cardNotHeld,
              ownerIndex: 2, // Alice
              cardId: 'revolver',
            ),
          ],
        );
        final resSecret = solver.solve(secretWeapon);
        expect(resSecret.hasContradiction, isFalse);
        expect(resSecret.ownerProbabilities[2]!['rope'], closeTo(1.0, 1e-9));
        expect(resSecret.envelopeProbabilities['rope'], closeTo(0.0, 1e-9));
        expect(resSecret.envelopeProbabilities['revolver'], closeTo(1.0, 1e-9));
      },
    );

    test('13. JSON round-trip preserves clueCardEvents', () {
      final state = _baseFourPlayerState(
        clueCardEvents: const [
          ClueCardEvent(
            id: 'cc_rt',
            type: ClueCardEventType.hasCardInCategory,
            ownerIndex: 2,
            category: CardCategory.suspect,
            note: 'From magnifying glass',
          ),
        ],
      );
      final restored = GameState.fromJson(state.toJson());
      expect(restored.clueCardEvents.length, 1);
      expect(
        restored.clueCardEvents.first.type,
        ClueCardEventType.hasCardInCategory,
      );
      expect(restored.clueCardEvents.first.ownerIndex, 2);
      expect(restored.clueCardEvents.first.category, CardCategory.suspect);
      expect(restored.clueCardEvents.first.note, 'From magnifying glass');
    });

    test(
      '14. Failed accusation propagates in Stage 2 when 2 cards are locked',
      () {
        final state = _baseFourPlayerState(
          clueCardEvents: const [
            ClueCardEvent(
              id: 'cc_s',
              type: ClueCardEventType.cardRevealed,
              ownerIndex: kEnvelopeOwnerIndex,
              cardId: 'scarlett',
            ),
            ClueCardEvent(
              id: 'cc_w',
              type: ClueCardEventType.cardRevealed,
              ownerIndex: kEnvelopeOwnerIndex,
              cardId: 'dagger',
            ),
          ],
          failedAccusations: const [
            AccusationEvent(
              id: 'a1',
              accuserIndex: 1,
              suspectId: 'scarlett',
              weaponId: 'dagger',
              roomId: 'study',
            ),
          ],
        );
        final result = solver.solve(state);
        expect(result.hasContradiction, isFalse);
        final studyProb = result.rankedByCategory[CardCategory.room]!
            .firstWhere((cp) => cp.card.id == 'study');
        expect(studyProb.probability, closeTo(0.0, 1e-9));
        expect(studyProb.isProvenNotInEnvelope, isTrue);
        expect(
          result.deducedNotKeys.contains(markKey(kEnvelopeOwnerIndex, 'study')),
          isTrue,
        );
      },
    );

    test('15. Clause intersection deduces single card when remSlots == 1', () {
      // Alice (owner 2, handSize 5) already holds 4 known cards -> remSlots == 1.
      // Two overlapping clauses reduce to {scarlett, rope} & {rope, study}
      // (both length 2, neither forced by Rule 4) -> Rule 5 intersection proves
      // Alice MUST hold rope!
      final state = _baseFourPlayerState(
        myCardIds: {'library', 'hall', 'white', 'candlestick', 'kitchen'},
        manualMarks: {
          markKey(2, 'mustard'): ManualMarkType.has,
          markKey(2, 'green'): ManualMarkType.has,
          markKey(2, 'peacock'): ManualMarkType.has,
          markKey(2, 'ballroom'): ManualMarkType.has,
        },
        clues: const [
          ClueEvent(
            id: 'c1',
            suggesterIndex: 0,
            suspectId: 'scarlett',
            weaponId: 'rope',
            roomId: 'library',
            passedPlayerIndices: [],
            responderIndex: 1,
          ),
          ClueEvent(
            id: 'c2',
            suggesterIndex: 0,
            suspectId: 'white',
            weaponId: 'rope',
            roomId: 'study',
            passedPlayerIndices: [],
            responderIndex: 1,
          ),
        ],
      );
      final result = solver.solve(state);
      expect(result.hasContradiction, isFalse);
      expect(result.ownerProbabilities[2]!['rope'], closeTo(1.0, 1e-9));
      expect(result.deducedHasKeys.contains(markKey(2, 'rope')), isTrue);
    });

    test(
      '15b. Rule 4 locking last slot satisfies sibling clause before Rule 5',
      () {
        final state = _baseFourPlayerState(
          myCardIds: {'library', 'hall', 'white', 'candlestick', 'kitchen'},
          manualMarks: {
            markKey(2, 'mustard'): ManualMarkType.has,
            markKey(2, 'green'): ManualMarkType.has,
            markKey(2, 'peacock'): ManualMarkType.has,
            markKey(2, 'plum'): ManualMarkType.has,
          },
          clues: const [
            ClueEvent(
              id: 'c1',
              suggesterIndex: 0,
              suspectId: 'scarlett',
              weaponId: 'rope',
              roomId: 'library',
              passedPlayerIndices: [],
              responderIndex: 1,
            ),
            ClueEvent(
              id: 'c2',
              suggesterIndex: 0,
              suspectId: 'white',
              weaponId: 'rope',
              roomId: 'study',
              passedPlayerIndices: [],
              responderIndex: 1,
            ),
          ],
        );
        final result = solver.solve(state);
        expect(result.hasContradiction, isFalse);
        expect(result.ownerProbabilities[2]!['rope'], closeTo(1.0, 1e-9));
        expect(result.envelopeProbabilities['scarlett'], closeTo(1.0, 1e-9));
      },
    );

    test('16. Exact max disjoint subset catches contradiction greedy misses', () {
      // Alice (owner 2, handSize 5) has 3 known cards -> remSlots == 2.
      // c1 reduces to {scarlett, rope} (len 2 -> greedy picks FIRST, blocking c2 & c3).
      // c2 = {scarlett, candlestick, kitchen} (len 3).
      // c3 = {mustard, rope, study} (len 3).
      // c4 = {plum, lead_pipe, hall} (len 3).
      // Exact disjoint set = {c2, c3, c4} (size 3 > remSlots 2) -> contradiction!
      final exactTrapState = _baseFourPlayerState(
        myCardIds: {'library'},
        manualMarks: {
          markKey(2, 'white'): ManualMarkType.has,
          markKey(2, 'green'): ManualMarkType.has,
          markKey(2, 'peacock'): ManualMarkType.has,
        },
        clues: const [
          ClueEvent(
            id: 'c1',
            suggesterIndex: 0,
            suspectId: 'scarlett',
            weaponId: 'rope',
            roomId: 'library',
            passedPlayerIndices: [],
            responderIndex: 1,
          ),
          ClueEvent(
            id: 'c2',
            suggesterIndex: 0,
            suspectId: 'scarlett',
            weaponId: 'candlestick',
            roomId: 'kitchen',
            passedPlayerIndices: [],
            responderIndex: 1,
          ),
          ClueEvent(
            id: 'c3',
            suggesterIndex: 0,
            suspectId: 'mustard',
            weaponId: 'rope',
            roomId: 'study',
            passedPlayerIndices: [],
            responderIndex: 1,
          ),
          ClueEvent(
            id: 'c4',
            suggesterIndex: 0,
            suspectId: 'plum',
            weaponId: 'lead_pipe',
            roomId: 'hall',
            passedPlayerIndices: [],
            responderIndex: 1,
          ),
        ],
      );
      final result = solver.solve(exactTrapState);
      expect(result.hasContradiction, isTrue);
    });

    test('17. Solved category recommendation never picks opponent card', () {
      // Weapon is solved (rope in Case File). You hold NO weapons.
      // Recommendation MUST pick 'rope' (Case File card), not an opponent's weapon.
      final state = _baseFourPlayerState(
        myCardIds: {'white', 'kitchen', 'hall', 'ballroom', 'library'},
        clueCardEvents: const [
          ClueCardEvent(
            id: 'cc1',
            type: ClueCardEventType.cardRevealed,
            ownerIndex: kEnvelopeOwnerIndex,
            cardId: 'rope',
          ),
          ClueCardEvent(
            id: 'cc2',
            type: ClueCardEventType.cardRevealed,
            ownerIndex: 2,
            cardId: 'candlestick',
          ),
        ],
      );
      final result = solver.solve(state);
      expect(result.hasContradiction, isFalse);
      expect(result.recommendedSuggestion, isNotNull);
      expect(result.recommendedSuggestion!.weapon.cardId, 'rope');
      expect(
        result.recommendedSuggestion!.weapon.reason,
        contains('Case File'),
      );
    });

    test('18. Input validation and Clue Card contradiction wording', () {
      // Invalid shownCardId not part of suggested triple.
      final badShown = _baseFourPlayerState(
        clues: const [
          ClueEvent(
            id: 'c1',
            suggesterIndex: 0,
            suspectId: 'scarlett',
            weaponId: 'rope',
            roomId: 'kitchen',
            responderIndex: 1,
            shownCardId: 'candlestick',
          ),
        ],
      );
      expect(solver.solve(badShown).hasContradiction, isTrue);

      // Invalid publicCardId not in deck.
      final badPublic = const GameState(
        edition: CluedoEdition.classicUk,
        players: [
          PlayerConfig(id: 'p1', name: 'You', handSize: 6, isMe: true),
          PlayerConfig(id: 'p2', name: 'Alice', handSize: 6),
          PlayerConfig(id: 'p3', name: 'Bob', handSize: 5),
        ],
        publicCardIds: {'nonexistent_card'},
      );
      expect(solver.solve(badPublic).hasContradiction, isTrue);

      // Unsatisfiable Clue Card wording references Clue Card.
      final badClueCard = _baseFourPlayerState(
        clueCardEvents: const [
          ClueCardEvent(
            id: 'cc1',
            type: ClueCardEventType.noCardsInCategory,
            ownerIndex: 2,
            category: CardCategory.weapon,
          ),
          ClueCardEvent(
            id: 'cc2',
            type: ClueCardEventType.hasCardInCategory,
            ownerIndex: 2,
            category: CardCategory.weapon,
          ),
        ],
      );
      final resCC = solver.solve(badClueCard);
      expect(resCC.hasContradiction, isTrue);
      expect(resCC.contradictionReason, contains('Clue Card'));
    });

    test(
      '19. SIS estimates do not mark unproven cards as deduced or solved',
      () {
        final state = GameState(
          edition: CluedoEdition.classicUk,
          players: const [
            PlayerConfig(id: 'p1', name: 'You', handSize: 3, isMe: true),
            PlayerConfig(id: 'p2', name: 'Alice', handSize: 3),
            PlayerConfig(id: 'p3', name: 'Bob', handSize: 3),
            PlayerConfig(id: 'p4', name: 'Carol', handSize: 3),
            PlayerConfig(id: 'p5', name: 'Dave', handSize: 3),
            PlayerConfig(id: 'p6', name: 'Eve', handSize: 3),
          ],
          myCardIds: const {'white', 'rope', 'kitchen'},
          clues: const [
            ClueEvent(
              id: 'c1',
              suggesterIndex: 1,
              suspectId: 'scarlett',
              weaponId: 'dagger',
              roomId: 'study',
              passedPlayerIndices: [2],
              responderIndex: 3,
            ),
            ClueEvent(
              id: 'c2',
              suggesterIndex: 2,
              suspectId: 'mustard',
              weaponId: 'revolver',
              roomId: 'library',
              passedPlayerIndices: [3, 4],
              responderIndex: 5,
            ),
            ClueEvent(
              id: 'c3',
              suggesterIndex: 4,
              suspectId: 'green',
              weaponId: 'lead_pipe',
              roomId: 'hall',
              passedPlayerIndices: [5, 0],
              responderIndex: 1,
            ),
          ],
        );
        final result = solver.solve(state);
        expect(result.hasContradiction, isFalse);
        expect(result.isExact, isFalse);
        // No suspect or weapon is logically proven in the Case File here.
        expect(result.isFullySolved, isFalse);
        expect(
          result
              .rankedByCategory[CardCategory.suspect]!
              .first
              .isSolvedInEnvelope,
          isFalse,
        );
        expect(
          result
              .rankedByCategory[CardCategory.weapon]!
              .first
              .isSolvedInEnvelope,
          isFalse,
        );
      },
    );

    test('20. suggestedNextPlayerIndex skips eliminated accusers', () {
      final controller = GameController(
        initialState: _baseFourPlayerState(
          clues: const [
            ClueEvent(
              id: 'c1',
              suggesterIndex: 0,
              suspectId: 'scarlett',
              weaponId: 'rope',
              roomId: 'kitchen',
              responderIndex: 1,
            ),
          ],
          failedAccusations: const [
            AccusationEvent(
              id: 'a1',
              accuserIndex: 1, // Alice eliminated
              suspectId: 'mustard',
              weaponId: 'dagger',
              roomId: 'study',
            ),
          ],
        ),
        startInGame: true,
      );
      expect(controller.suggestedNextPlayerIndex, 2); // Skips Alice to Bob!
    });
  });
}
