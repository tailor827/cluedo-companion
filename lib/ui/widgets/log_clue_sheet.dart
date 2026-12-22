import 'package:flutter/material.dart';

import '../../models/cluedo_card.dart';
import '../../models/game_models.dart';
import '../../state/game_controller.dart';
import '../theme/app_theme.dart';

Future<bool?> showLogClueSheet({
  required BuildContext context,
  required GameController controller,
  ClueEvent? editingClue,
  int? prefillActorIndex,
  String? prefillSuspectId,
  String? prefillWeaponId,
  String? prefillRoomId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _LogClueSheetBody(
      controller: controller,
      editingClue: editingClue,
      prefillActorIndex: prefillActorIndex,
      prefillSuspectId: prefillSuspectId,
      prefillWeaponId: prefillWeaponId,
      prefillRoomId: prefillRoomId,
    ),
  );
}

enum _LogMode { suggestion, clueCard, failedAccusation }

class _LogClueSheetBody extends StatefulWidget {
  const _LogClueSheetBody({
    required this.controller,
    this.editingClue,
    this.prefillActorIndex,
    this.prefillSuspectId,
    this.prefillWeaponId,
    this.prefillRoomId,
  });

  final GameController controller;
  final ClueEvent? editingClue;
  final int? prefillActorIndex;
  final String? prefillSuspectId;
  final String? prefillWeaponId;
  final String? prefillRoomId;

  @override
  State<_LogClueSheetBody> createState() => _LogClueSheetBodyState();
}

class _LogClueSheetBodyState extends State<_LogClueSheetBody> {
  late _LogMode _mode;
  late int _actorIndex;
  late String _suspectId;
  late String _weaponId;
  late String _roomId;
  int? _responderIndex;
  late Set<int> _passedIndices;
  String? _shownCardId;
  ClueCardEventType _clueCardType = ClueCardEventType.cardRevealed;
  int _clueCardOwnerIndex = playerOwnerIndex(0);
  late String _clueCardId;
  CardCategory _clueCardCategory = CardCategory.weapon;
  late final TextEditingController _noteController;

  List<CluedoCard> get _suspects => CluedoEditionData.cardsByCategory(
    widget.controller.state.edition,
    CardCategory.suspect,
  );

  List<CluedoCard> get _weapons => CluedoEditionData.cardsByCategory(
    widget.controller.state.edition,
    CardCategory.weapon,
  );

  List<CluedoCard> get _rooms => CluedoEditionData.cardsByCategory(
    widget.controller.state.edition,
    CardCategory.room,
  );

  @override
  void initState() {
    super.initState();
    final state = widget.controller.state;
    final editing = widget.editingClue;
    _mode = _LogMode.suggestion;

    if (editing != null) {
      _actorIndex = editing.suggesterIndex;
      _suspectId = editing.suspectId;
      _weaponId = editing.weaponId;
      _roomId = editing.roomId;
      _responderIndex = editing.responderIndex;
      _passedIndices = Set<int>.from(editing.passedPlayerIndices);
      _shownCardId = editing.shownCardId;
      _noteController = TextEditingController(text: editing.note ?? '');
    } else {
      final prefillActor = widget.prefillActorIndex;
      _actorIndex =
          (prefillActor != null &&
              prefillActor >= 0 &&
              prefillActor < state.players.length)
          ? prefillActor
          : widget.controller.suggestedNextPlayerIndex;
      _suspectId = widget.prefillSuspectId ?? _suspects.first.id;
      _weaponId = widget.prefillWeaponId ?? _weapons.first.id;
      _roomId = widget.prefillRoomId ?? _rooms.first.id;
      _responderIndex = null;
      _passedIndices = _defaultPassed(
        playerCount: state.players.length,
        suggester: _actorIndex,
        responder: null,
      );
      _shownCardId = null;
      _noteController = TextEditingController();
    }
    _clueCardId = state.cards.first.id;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  List<int> _clockwiseOthers(int suggester) {
    final n = widget.controller.state.players.length;
    final order = <int>[];
    for (int offset = 1; offset < n; offset++) {
      order.add((suggester + offset) % n);
    }
    return order;
  }

  List<int> _possiblePassers(int suggester, int? responder) {
    final n = widget.controller.state.players.length;
    final passers = <int>[];
    for (int offset = 1; offset < n; offset++) {
      final p = (suggester + offset) % n;
      if (responder != null && p == responder) break;
      passers.add(p);
    }
    return passers;
  }

  Set<int> _defaultPassed({
    required int playerCount,
    required int suggester,
    required int? responder,
  }) => _possiblePassers(suggester, responder).toSet();

  void _onActorChanged(int newActor) {
    final n = widget.controller.state.players.length;
    setState(() {
      _actorIndex = newActor;
      if (_responderIndex == newActor) {
        _responderIndex = null;
        _shownCardId = null;
      }
      _passedIndices = _defaultPassed(
        playerCount: n,
        suggester: _actorIndex,
        responder: _responderIndex,
      );
    });
  }

  void _onResponderChanged(int? responder) {
    final n = widget.controller.state.players.length;
    setState(() {
      _responderIndex = responder;
      if (responder == null) {
        _shownCardId = null;
      }
      _passedIndices = _defaultPassed(
        playerCount: n,
        suggester: _actorIndex,
        responder: responder,
      );
    });
  }

  void _onCardTripleChanged({
    String? suspectId,
    String? weaponId,
    String? roomId,
  }) {
    setState(() {
      if (suspectId != null) _suspectId = suspectId;
      if (weaponId != null) _weaponId = weaponId;
      if (roomId != null) _roomId = roomId;
      if (_shownCardId != null &&
          _shownCardId != _suspectId &&
          _shownCardId != _weaponId &&
          _shownCardId != _roomId) {
        _shownCardId = null;
      }
    });
  }

  void _save() {
    final state = widget.controller.state;
    final note = _noteController.text.trim();

    if (_mode == _LogMode.clueCard) {
      final isCardSpecific =
          _clueCardType == ClueCardEventType.cardRevealed ||
          _clueCardType == ClueCardEventType.cardNotHeld;
      widget.controller.addClueCardEvent(
        ClueCardEvent(
          id: widget.controller.nextId('cc'),
          type: _clueCardType,
          ownerIndex: _clueCardOwnerIndex,
          cardId: isCardSpecific ? _clueCardId : null,
          category: isCardSpecific ? null : _clueCardCategory,
          note: note.isEmpty ? null : note,
        ),
      );
      Navigator.of(context).pop(true);
      return;
    }

    if (_mode == _LogMode.failedAccusation) {
      widget.controller.addFailedAccusation(
        AccusationEvent(
          id: widget.controller.nextId('acc'),
          accuserIndex: _actorIndex,
          suspectId: _suspectId,
          weaponId: _weaponId,
          roomId: _roomId,
        ),
      );
      Navigator.of(context).pop(true);
      return;
    }

    final validPassers = _possiblePassers(_actorIndex, _responderIndex).toSet();
    final cleanPassed = _passedIndices.where(validPassers.contains).toList()
      ..sort();

    final event = ClueEvent(
      id: widget.editingClue?.id ?? widget.controller.nextId('clue'),
      suggesterIndex: _actorIndex,
      suspectId: _suspectId,
      weaponId: _weaponId,
      roomId: _roomId,
      passedPlayerIndices: cleanPassed,
      responderIndex: _responderIndex,
      shownCardId: _responderIndex != null ? _shownCardId : null,
      note: note.isEmpty ? null : note,
    );

    if (widget.editingClue != null) {
      widget.controller.updateClue(event);
    } else {
      widget.controller.addClue(event);
    }
    assert(state.players.isNotEmpty);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final theme = Theme.of(context);
    final cardMap = state.cardMap;
    final isEditing = widget.editingClue != null;
    final clockwise = _clockwiseOthers(_actorIndex);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      Text(
                        isEditing ? 'Edit Clue' : 'Log Turn Evidence',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    children: [
                      if (!isEditing) ...[
                        SegmentedButton<_LogMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: _LogMode.suggestion,
                              label: Text('Suggestion'),
                            ),
                            ButtonSegment(
                              value: _LogMode.clueCard,
                              label: Text('Clue Card'),
                            ),
                            ButtonSegment(
                              value: _LogMode.failedAccusation,
                              label: Text('Accusation'),
                            ),
                          ],
                          selected: {_mode},
                          onSelectionChanged: (sel) {
                            setState(() => _mode = sel.first);
                          },
                        ),
                        const SizedBox(height: 18),
                      ],
                      if (_mode == _LogMode.clueCard) ...[
                        ..._buildClueCardForm(state, theme),
                      ] else ...[
                        Text(
                          _mode == _LogMode.suggestion
                              ? 'Who made the suggestion?'
                              : 'Who made the failed accusation?',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (int i = 0; i < state.players.length; i++)
                              ChoiceChip(
                                label: Text(state.players[i].name),
                                selected: _actorIndex == i,
                                onSelected: (_) => _onActorChanged(i),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _CardDropdown(
                          label: 'Suspect',
                          icon: AppTheme.categoryIcon(CardCategory.suspect),
                          color: AppTheme.categoryColor(
                            CardCategory.suspect,
                            theme.brightness,
                          ),
                          value: _suspectId,
                          cards: _suspects,
                          onChanged: (v) => _onCardTripleChanged(suspectId: v),
                        ),
                        const SizedBox(height: 12),
                        _CardDropdown(
                          label: 'Weapon',
                          icon: AppTheme.categoryIcon(CardCategory.weapon),
                          color: AppTheme.categoryColor(
                            CardCategory.weapon,
                            theme.brightness,
                          ),
                          value: _weaponId,
                          cards: _weapons,
                          onChanged: (v) => _onCardTripleChanged(weaponId: v),
                        ),
                        const SizedBox(height: 12),
                        _CardDropdown(
                          label: 'Room',
                          icon: AppTheme.categoryIcon(CardCategory.room),
                          color: AppTheme.categoryColor(
                            CardCategory.room,
                            theme.brightness,
                          ),
                          value: _roomId,
                          cards: _rooms,
                          onChanged: (v) => _onCardTripleChanged(roomId: v),
                        ),
                        if (_mode == _LogMode.suggestion) ...[
                          const SizedBox(height: 20),
                          Text(
                            'Who disproved (showed a card)?',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Nobody'),
                                selected: _responderIndex == null,
                                onSelected: (_) => _onResponderChanged(null),
                              ),
                              for (final pIdx in clockwise)
                                ChoiceChip(
                                  label: Text(state.players[pIdx].name),
                                  selected: _responderIndex == pIdx,
                                  onSelected: (_) => _onResponderChanged(pIdx),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Players who passed (tap to adjust)',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          Builder(
                            builder: (_) {
                              final possiblePassers = _possiblePassers(
                                _actorIndex,
                                _responderIndex,
                              );
                              if (possiblePassers.isEmpty) {
                                return Text(
                                  'No players between suggester and responder',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                );
                              }
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final pIdx in possiblePassers)
                                    FilterChip(
                                      label: Text(state.players[pIdx].name),
                                      selected: _passedIndices.contains(pIdx),
                                      onSelected: (selected) {
                                        setState(() {
                                          if (selected) {
                                            _passedIndices.add(pIdx);
                                          } else {
                                            _passedIndices.remove(pIdx);
                                          }
                                        });
                                      },
                                    ),
                                ],
                              );
                            },
                          ),
                          if (_responderIndex != null) ...[
                            const SizedBox(height: 18),
                            Text(
                              'Which card did ${state.players[_responderIndex!].name} show?',
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  label: const Text('Unknown (Secret)'),
                                  selected: _shownCardId == null,
                                  onSelected: (_) =>
                                      setState(() => _shownCardId = null),
                                ),
                                for (final cid in [
                                  _suspectId,
                                  _weaponId,
                                  _roomId,
                                ])
                                  ChoiceChip(
                                    label: Text(cardMap[cid]?.name ?? cid),
                                    selected: _shownCardId == cid,
                                    onSelected: (_) =>
                                        setState(() => _shownCardId = cid),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 18),
                          TextField(
                            controller: _noteController,
                            decoration: const InputDecoration(
                              labelText: 'Note (optional)',
                              hintText: 'e.g., Hesitated before passing',
                            ),
                            maxLines: 1,
                          ),
                        ] else ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.errorContainer
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 18,
                                  color: theme.colorScheme.error,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'This exact combination of 3 cards will be ruled out of the Case File.',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _save,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.check),
                        label: Text(
                          isEditing
                              ? 'Save Changes'
                              : switch (_mode) {
                                  _LogMode.suggestion => 'Log Suggestion',
                                  _LogMode.clueCard => 'Log Clue Card',
                                  _LogMode.failedAccusation =>
                                    'Log Failed Accusation',
                                },
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildClueCardForm(GameState state, ThemeData theme) {
    final isCardSpecific =
        _clueCardType == ClueCardEventType.cardRevealed ||
        _clueCardType == ClueCardEventType.cardNotHeld;
    final allowNobody = _clueCardType == ClueCardEventType.cardRevealed;

    return [
      Text(
        'What happened with the Clue Card?',
        style: theme.textTheme.labelLarge,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in const [
            (ClueCardEventType.cardRevealed, 'Card Revealed'),
            (ClueCardEventType.noCardsInCategory, 'No Cards in Category'),
            (ClueCardEventType.hasCardInCategory, 'Secret Category Card'),
            (ClueCardEventType.cardNotHeld, 'Does Not Have Card'),
          ])
            ChoiceChip(
              label: Text(entry.$2),
              selected: _clueCardType == entry.$1,
              onSelected: (_) {
                setState(() {
                  _clueCardType = entry.$1;
                  if (_clueCardType != ClueCardEventType.cardRevealed &&
                      _clueCardOwnerIndex == kEnvelopeOwnerIndex) {
                    _clueCardOwnerIndex = playerOwnerIndex(0);
                  }
                });
              },
            ),
        ],
      ),
      const SizedBox(height: 18),
      Text(
        allowNobody ? 'Who revealed it?' : 'Which player?',
        style: theme.textTheme.labelLarge,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (allowNobody)
            ChoiceChip(
              label: const Text('Nobody (Case File!)'),
              selected: _clueCardOwnerIndex == kEnvelopeOwnerIndex,
              onSelected: (_) =>
                  setState(() => _clueCardOwnerIndex = kEnvelopeOwnerIndex),
            ),
          for (int i = 0; i < state.players.length; i++)
            ChoiceChip(
              label: Text(state.players[i].name),
              selected: _clueCardOwnerIndex == playerOwnerIndex(i),
              onSelected: (_) =>
                  setState(() => _clueCardOwnerIndex = playerOwnerIndex(i)),
            ),
        ],
      ),
      const SizedBox(height: 18),
      if (isCardSpecific)
        DropdownButtonFormField<String>(
          initialValue: _clueCardId,
          decoration: const InputDecoration(
            labelText: 'Card',
            prefixIcon: Icon(Icons.search, size: 20),
          ),
          items: [
            for (final card in state.cards)
              DropdownMenuItem(
                value: card.id,
                child: Text('${card.name} (${card.category.label})'),
              ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _clueCardId = val);
          },
        )
      else ...[
        Text('Category', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in CardCategory.values)
              ChoiceChip(
                label: Text(cat.label),
                selected: _clueCardCategory == cat,
                onSelected: (_) => setState(() => _clueCardCategory = cat),
              ),
          ],
        ),
      ],
      const SizedBox(height: 18),
      TextField(
        controller: _noteController,
        decoration: const InputDecoration(
          labelText: 'Note (optional)',
          hintText: 'e.g., From magnifying glass roll',
        ),
        maxLines: 1,
      ),
    ];
  }
}

class _CardDropdown extends StatelessWidget {
  const _CardDropdown({
    required this.label,
    required this.icon,
    required this.color,
    required this.value,
    required this.cards,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String value;
  final List<CluedoCard> cards;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: color, size: 20),
      ),
      items: [
        for (final card in cards)
          DropdownMenuItem(value: card.id, child: Text(card.name)),
      ],
      onChanged: (val) {
        if (val != null) onChanged(val);
      },
    );
  }
}
