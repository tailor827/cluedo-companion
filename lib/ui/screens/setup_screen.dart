import 'package:flutter/material.dart';

import '../../models/cluedo_card.dart';
import '../../models/game_models.dart';
import '../../state/game_controller.dart';
import '../theme/app_theme.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late CluedoEdition _edition;
  late List<TextEditingController> _nameControllers;
  late List<int> _handSizes;
  int _meIndex = 0;
  final Set<String> _myCardIds = {};
  final Set<String> _publicCardIds = {};
  bool _showPublicSection = false;

  @override
  void initState() {
    super.initState();
    _edition = CluedoEdition.modern2023;
    final defaultNames = ['You', 'Alice', 'Bob', 'Carol'];
    _nameControllers = defaultNames
        .map((n) => TextEditingController(text: n))
        .toList();
    _handSizes = distributeHandSizes(
      CluedoEditionData.defaultDealtCards,
      _nameControllers.length,
    );
  }

  @override
  void dispose() {
    for (final c in _nameControllers) {
      c.dispose();
    }
    super.dispose();
  }

  int get _playerCount => _nameControllers.length;
  int get _sumHands => _handSizes.fold<int>(0, (a, b) => a + b);
  int get _expectedPublic => CluedoEditionData.defaultDealtCards - _sumHands;
  int get _myTargetHandSize => _handSizes[_meIndex];

  void _setPlayerCount(int count) {
    if (count == _playerCount || count < 3 || count > 6) return;
    setState(() {
      const defaults = ['You', 'Alice', 'Bob', 'Carol', 'Dave', 'Eve'];
      while (_nameControllers.length < count) {
        final idx = _nameControllers.length;
        _nameControllers.add(TextEditingController(text: defaults[idx]));
      }
      while (_nameControllers.length > count) {
        _nameControllers.removeLast().dispose();
      }
      if (_meIndex >= count) {
        _meIndex = 0;
      }
      _handSizes = distributeHandSizes(
        CluedoEditionData.defaultDealtCards,
        count,
      );
      _publicCardIds.clear();
      _showPublicSection = false;
      _trimMyCardsIfNeeded();
    });
  }

  void _adjustHandSize(int index, int delta) {
    final next = _handSizes[index] + delta;
    if (next < 1 || next > 9) return;
    final newSum = _sumHands + delta;
    if (newSum > CluedoEditionData.defaultDealtCards) return;
    setState(() {
      _handSizes[index] = next;
      _trimPublicCardsIfNeeded();
      if (_expectedPublic > 0) {
        _showPublicSection = true;
      }
      if (index == _meIndex) {
        _trimMyCardsIfNeeded();
      }
    });
  }

  void _trimMyCardsIfNeeded() {
    while (_myCardIds.length > _myTargetHandSize) {
      _myCardIds.remove(_myCardIds.last);
    }
  }

  void _trimPublicCardsIfNeeded() {
    final target = _expectedPublic < 0 ? 0 : _expectedPublic;
    while (_publicCardIds.length > target) {
      _publicCardIds.remove(_publicCardIds.last);
    }
    if (target == 0) {
      _showPublicSection = false;
    }
  }

  void _onEditionChanged(CluedoEdition edition) {
    setState(() {
      _edition = edition;
      final validIds = CluedoEditionData.cardsFor(
        edition,
      ).map((c) => c.id).toSet();
      _myCardIds.removeWhere((id) => !validIds.contains(id));
      _publicCardIds.removeWhere((id) => !validIds.contains(id));
    });
  }

  void _toggleMyCard(String cardId) {
    setState(() {
      if (_myCardIds.contains(cardId)) {
        _myCardIds.remove(cardId);
      } else if (_myCardIds.length < _myTargetHandSize) {
        _publicCardIds.remove(cardId);
        _myCardIds.add(cardId);
      }
    });
  }

  void _togglePublicCard(String cardId) {
    setState(() {
      if (_publicCardIds.contains(cardId)) {
        _publicCardIds.remove(cardId);
      } else if (_publicCardIds.length < _expectedPublic) {
        _myCardIds.remove(cardId);
        _publicCardIds.add(cardId);
      }
    });
  }

  String? get _validationError {
    if (_expectedPublic < 0) {
      return 'Total cards in hands exceed 18.';
    }
    if (_publicCardIds.length != _expectedPublic) {
      return 'Select $_expectedPublic face-up public card${_expectedPublic == 1 ? '' : 's'} (or adjust hand sizes to total 18).';
    }
    if (_myCardIds.length > _myTargetHandSize) {
      return 'Too many cards selected for your hand.';
    }
    return null;
  }

  void _startGame() {
    final error = _validationError;
    if (error != null) return;

    final players = <PlayerConfig>[];
    for (int i = 0; i < _playerCount; i++) {
      final raw = _nameControllers[i].text.trim();
      players.add(
        PlayerConfig(
          id: 'p${i + 1}',
          name: raw.isEmpty ? 'Player ${i + 1}' : raw,
          handSize: _handSizes[i],
          isMe: i == _meIndex,
        ),
      );
    }

    widget.controller.startNewGame(
      GameState(
        edition: _edition,
        players: players,
        myCardIds: Set<String>.from(_myCardIds),
        publicCardIds: Set<String>.from(_publicCardIds),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = _validationError;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Icon(
                    Icons.search,
                    color: theme.colorScheme.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cluedo Case Tracker',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Track clues and compute exact probabilities for the murderer, weapon, and room.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: widget.controller.isDarkMode
                      ? 'Switch to light mode'
                      : 'Switch to dark mode',
                  onPressed: widget.controller.toggleTheme,
                  icon: Icon(
                    widget.controller.isDarkMode
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: widget.controller.loadDemoGame,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                side: BorderSide(color: theme.colorScheme.primary),
              ),
              icon: const Icon(Icons.auto_awesome),
              label: const Text(
                'Try Demo Case',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Board Edition',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final ed in CluedoEdition.values)
                  ChoiceChip(
                    label: Text(ed.label),
                    selected: _edition == ed,
                    onSelected: (_) => _onEditionChanged(ed),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Players ($_playerCount)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (int n = 3; n <= 6; n++)
                      ChoiceChip(
                        label: Text('$n'),
                        selected: _playerCount == n,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => _setPlayerCount(n),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (int i = 0; i < _playerCount; i++) ...[
                      Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () {
                              setState(() {
                                _meIndex = i;
                                _trimMyCardsIfNeeded();
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _meIndex == i
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.2,
                                      )
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _meIndex == i
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.outline,
                                ),
                              ),
                              child: Text(
                                _meIndex == i ? 'Me' : 'P${i + 1}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _meIndex == i
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _nameControllers[i],
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _adjustHandSize(i, -1),
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              size: 20,
                            ),
                          ),
                          Text(
                            '${_handSizes[i]}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _adjustHandSize(i, 1),
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      if (i < _playerCount - 1) const SizedBox(height: 8),
                    ],
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Card distribution',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '$_sumHands hands + $_expectedPublic public + 3 case = 21',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _expectedPublic >= 0
                                ? theme.colorScheme.onSurface
                                : theme.colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Your Hand (${_myCardIds.length}/$_myTargetHandSize)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_myCardIds.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(_myCardIds.clear),
                    child: const Text('Clear'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Optional: select the cards dealt to you so they are eliminated immediately.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            for (final cat in CardCategory.values) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 6),
                child: Row(
                  children: [
                    Icon(
                      AppTheme.categoryIcon(cat),
                      size: 16,
                      color: AppTheme.categoryColor(cat, theme.brightness),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      cat.pluralLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.categoryColor(cat, theme.brightness),
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final card in CluedoEditionData.cardsByCategory(
                    _edition,
                    cat,
                  ))
                    FilterChip(
                      label: Text(card.name),
                      selected: _myCardIds.contains(card.id),
                      onSelected: (_) => _toggleMyCard(card.id),
                    ),
                ],
              ),
            ],
            if (_showPublicSection || _expectedPublic > 0) ...[
              const SizedBox(height: 22),
              Text(
                'Face-Up / Public Cards (${_publicCardIds.length}/$_expectedPublic)',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final card in CluedoEditionData.cardsFor(_edition))
                    if (!_myCardIds.contains(card.id))
                      FilterChip(
                        label: Text(card.name),
                        selected: _publicCardIds.contains(card.id),
                        onSelected: (_) => _togglePublicCard(card.id),
                      ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            if (error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  error,
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
            FilledButton.icon(
              onPressed: error == null ? _startGame : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text(
                'Start Investigation',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
