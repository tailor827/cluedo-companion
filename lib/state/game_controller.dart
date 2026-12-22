import 'package:flutter/foundation.dart';

import '../engine/cluedo_solver.dart';
import '../models/cluedo_card.dart';
import '../models/game_models.dart';

class GameController extends ChangeNotifier {
  GameController({GameState? initialState, bool startInGame = false})
    : _solver = const CluedoSolver(),
      _hasActiveGame = startInGame && initialState != null,
      _state = initialState ?? _createEmptyState() {
    _result = _solver.solve(_state);
  }

  final CluedoSolver _solver;
  GameState _state;
  late SolverResult _result;
  bool _hasActiveGame;
  bool _isDarkMode = true;
  final List<GameState> _undoStack = [];
  String? _lastDeductionBanner;
  int _bannerVersion = 0;
  int _idCounter = 100;

  GameState get state => _state;
  SolverResult get result => _result;
  bool get hasActiveGame => _hasActiveGame;
  bool get isDarkMode => _isDarkMode;
  bool get canUndo => _undoStack.isNotEmpty;
  String? get lastDeductionBanner => _lastDeductionBanner;
  int get bannerVersion => _bannerVersion;

  String nextId(String prefix) => '${prefix}_${_idCounter++}';

  int get suggestedNextPlayerIndex {
    final n = _state.players.length;
    if (n == 0) return 0;
    final start = _state.clues.isEmpty
        ? 0
        : (_state.clues.last.suggesterIndex + 1) % n;
    final eliminated = _state.failedAccusations
        .map((a) => a.accuserIndex)
        .toSet();
    for (int offset = 0; offset < n; offset++) {
      final candidate = (start + offset) % n;
      if (!eliminated.contains(candidate)) return candidate;
    }
    return start;
  }

  bool isCellLockedByEvidence(int ownerIndex, String cardId) {
    final key = markKey(ownerIndex, cardId);
    if (_state.manualMarks.containsKey(key)) return false;
    if (_state.publicCardIds.isNotEmpty &&
        ownerIndex == _state.publicOwnerIndex) {
      return true;
    }
    if (ownerIndex == _state.myOwnerIndex &&
        _state.myCardIds.contains(cardId)) {
      return true;
    }
    return _result.directHasKeys.contains(key) ||
        _result.directNotKeys.contains(key);
  }

  void _setBanner(String? message) {
    _lastDeductionBanner = message;
    if (message != null) {
      _bannerVersion++;
    }
  }

  static GameState _createEmptyState() {
    return GameState(
      edition: CluedoEdition.modern2023,
      players: const [
        PlayerConfig(id: 'p1', name: 'You', handSize: 5, isMe: true),
        PlayerConfig(id: 'p2', name: 'Alice', handSize: 5),
        PlayerConfig(id: 'p3', name: 'Bob', handSize: 4),
        PlayerConfig(id: 'p4', name: 'Carol', handSize: 4),
      ],
    );
  }

  /// Creates a realistic 4-player 2023 Cluedo mid-game scenario where clues
  /// clearly differentiate probabilities and demonstrate disjunctive deduction.
  static GameState createDemoGame() {
    return const GameState(
      edition: CluedoEdition.modern2023,
      players: [
        PlayerConfig(id: 'p1', name: 'You', handSize: 5, isMe: true),
        PlayerConfig(id: 'p2', name: 'Alice', handSize: 5),
        PlayerConfig(id: 'p3', name: 'Bob', handSize: 4),
        PlayerConfig(id: 'p4', name: 'Carol', handSize: 4),
      ],
      myCardIds: {'white', 'candlestick', 'ballroom', 'kitchen', 'hall'},
      clues: [
        ClueEvent(
          id: 'demo_1',
          suggesterIndex: 0,
          suspectId: 'scarlett',
          weaponId: 'rope',
          roomId: 'library',
          passedPlayerIndices: [],
          responderIndex: 1,
          shownCardId: 'rope',
        ),
        ClueEvent(
          id: 'demo_2',
          suggesterIndex: 1,
          suspectId: 'mustard',
          weaponId: 'dagger',
          roomId: 'study',
          passedPlayerIndices: [2],
          responderIndex: 3,
          shownCardId: null,
        ),
        ClueEvent(
          id: 'demo_3',
          suggesterIndex: 2,
          suspectId: 'green',
          weaponId: 'revolver',
          roomId: 'conservatory',
          passedPlayerIndices: [3, 0],
          responderIndex: 1,
          shownCardId: null,
        ),
        ClueEvent(
          id: 'demo_4',
          suggesterIndex: 3,
          suspectId: 'plum',
          weaponId: 'lead_pipe',
          roomId: 'lounge',
          passedPlayerIndices: [0, 1],
          responderIndex: 2,
          shownCardId: null,
        ),
        ClueEvent(
          id: 'demo_5',
          suggesterIndex: 0,
          suspectId: 'peacock',
          weaponId: 'spanner',
          roomId: 'billiard_room',
          passedPlayerIndices: [1, 2],
          responderIndex: 3,
          shownCardId: 'billiard_room',
        ),
        ClueEvent(
          id: 'demo_6',
          suggesterIndex: 2,
          suspectId: 'scarlett',
          weaponId: 'dagger',
          roomId: 'dining_room',
          passedPlayerIndices: [3, 0, 1],
          responderIndex: null,
          shownCardId: null,
        ),
      ],
      failedAccusations: [
        AccusationEvent(
          id: 'demo_acc_1',
          accuserIndex: 2,
          suspectId: 'scarlett',
          weaponId: 'dagger',
          roomId: 'study',
        ),
      ],
    );
  }

  void startNewGame(GameState newState) {
    _undoStack.clear();
    _lastDeductionBanner = null;
    _state = newState;
    _hasActiveGame = true;
    _result = _solver.solve(_state);
    notifyListeners();
  }

  void openSetup() {
    _hasActiveGame = false;
    notifyListeners();
  }

  void loadDemoGame() {
    startNewGame(createDemoGame());
    _setBanner(
      'Loaded demo case — notice how Scarlett, Dagger, and Dining Room spiked!',
    );
    notifyListeners();
  }

  void addClue(ClueEvent clue) {
    final prevResult = _result;
    _pushUndo();
    _state = _state.copyWith(clues: [..._state.clues, clue]);
    _result = _solver.solve(_state);
    _setBanner(_detectNewDeduction(prevResult, _result));
    notifyListeners();
  }

  void updateClue(ClueEvent updated) {
    final idx = _state.clues.indexWhere((c) => c.id == updated.id);
    if (idx < 0) return;
    _pushUndo();
    final updatedList = List<ClueEvent>.from(_state.clues);
    updatedList[idx] = updated;
    _state = _state.copyWith(clues: updatedList);
    _result = _solver.solve(_state);
    _setBanner(null);
    notifyListeners();
  }

  void removeClue(String id) {
    _pushUndo();
    _state = _state.copyWith(
      clues: _state.clues.where((c) => c.id != id).toList(growable: false),
    );
    _result = _solver.solve(_state);
    _setBanner(null);
    notifyListeners();
  }

  void addClueCardEvent(ClueCardEvent event) {
    final prevResult = _result;
    _pushUndo();
    _state = _state.copyWith(clueCardEvents: [..._state.clueCardEvents, event]);
    _result = _solver.solve(_state);
    _setBanner(_detectNewDeduction(prevResult, _result));
    notifyListeners();
  }

  void removeClueCardEvent(String id) {
    _pushUndo();
    _state = _state.copyWith(
      clueCardEvents: _state.clueCardEvents
          .where((e) => e.id != id)
          .toList(growable: false),
    );
    _result = _solver.solve(_state);
    _setBanner(null);
    notifyListeners();
  }

  void addFailedAccusation(AccusationEvent accusation) {
    final prevResult = _result;
    _pushUndo();
    _state = _state.copyWith(
      failedAccusations: [..._state.failedAccusations, accusation],
    );
    _result = _solver.solve(_state);
    _setBanner(_detectNewDeduction(prevResult, _result));
    notifyListeners();
  }

  void removeFailedAccusation(String id) {
    _pushUndo();
    _state = _state.copyWith(
      failedAccusations: _state.failedAccusations
          .where((a) => a.id != id)
          .toList(growable: false),
    );
    _result = _solver.solve(_state);
    _setBanner(null);
    notifyListeners();
  }

  /// Cycles manual mark on `(ownerIndex, cardId)`:
  /// `Auto -> Has -> DoesNotHave -> Auto`.
  void cycleManualMark(int ownerIndex, String cardId) {
    final prevResult = _result;
    _pushUndo();
    final key = markKey(ownerIndex, cardId);
    final updated = Map<String, ManualMarkType>.from(_state.manualMarks);
    final current = updated[key];
    if (current == null) {
      updated[key] = ManualMarkType.has;
    } else if (current == ManualMarkType.has) {
      updated[key] = ManualMarkType.doesNotHave;
    } else {
      updated.remove(key);
    }
    _state = _state.copyWith(manualMarks: updated);
    _result = _solver.solve(_state);
    _setBanner(_detectNewDeduction(prevResult, _result));
    notifyListeners();
  }

  void setManualMark(int ownerIndex, String cardId, ManualMarkType? mark) {
    final prevResult = _result;
    _pushUndo();
    final key = markKey(ownerIndex, cardId);
    final updated = Map<String, ManualMarkType>.from(_state.manualMarks);
    if (mark == null) {
      updated.remove(key);
    } else {
      updated[key] = mark;
    }
    _state = _state.copyWith(manualMarks: updated);
    _result = _solver.solve(_state);
    _setBanner(_detectNewDeduction(prevResult, _result));
    notifyListeners();
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    _state = _undoStack.removeLast();
    _result = _solver.solve(_state);
    _setBanner(null);
    notifyListeners();
  }

  void clearBanner() {
    _lastDeductionBanner = null;
  }

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  void _pushUndo() {
    _undoStack.add(_state);
    if (_undoStack.length > 30) {
      _undoStack.removeAt(0);
    }
  }

  String? _detectNewDeduction(SolverResult before, SolverResult after) {
    if (after.hasContradiction) {
      return 'Contradiction detected! Check your Clue Log.';
    }
    if (after.isInconclusive && !before.isInconclusive) {
      return 'Probabilities inconclusive; proven deductions are still shown.';
    }
    final cardMap = _state.cardMap;

    // Prioritize newly solved Case File categories (proven only).
    final newlySolvedEnv = <String>[];
    for (final cat in CardCategory.values) {
      final beforeTop = before.topCardFor(cat);
      final afterTop = after.topCardFor(cat);
      if (afterTop != null &&
          afterTop.isSolvedInEnvelope &&
          !(beforeTop?.isSolvedInEnvelope ?? false)) {
        newlySolvedEnv.add('${afterTop.card.name} (${cat.roleLabel})');
      }
    }
    if (newlySolvedEnv.isNotEmpty) {
      return 'Solved: ${newlySolvedEnv.join(', ')}!';
    }

    // Next report newly deduced player ownership.
    final newDeduced = after.deducedHasKeys.difference(before.deducedHasKeys);
    if (newDeduced.isNotEmpty) {
      final first = newDeduced.first;
      final sep = first.indexOf(':');
      if (sep > 0) {
        final owner = int.tryParse(first.substring(0, sep));
        final cardId = first.substring(sep + 1);
        final card = cardMap[cardId];
        if (owner != null && card != null) {
          final extra = newDeduced.length > 1
              ? ' (+${newDeduced.length - 1} more)'
              : '';
          return 'Deduced: ${_state.ownerName(owner)} holds ${card.name}$extra';
        }
      }
    }
    return null;
  }
}
