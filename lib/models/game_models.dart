import 'cluedo_card.dart';

/// Owner index convention across the entire app:
/// - `0` = Case File (Confidential Envelope: 1 suspect, 1 weapon, 1 room)
/// - `1..N` = `players[0..N-1]` (`playerOwnerIndex(i) = i + 1`)
/// - `N + 1` = Public / Face-up cards (active only when `publicCardIds.isNotEmpty`)
const int kEnvelopeOwnerIndex = 0;

int playerOwnerIndex(int playerIndex) => playerIndex + 1;

String markKey(int ownerIndex, String cardId) => '$ownerIndex:$cardId';

List<int> distributeHandSizes(int totalCardsToDeal, int playerCount) {
  if (playerCount <= 0) return const [];
  final base = totalCardsToDeal ~/ playerCount;
  final remainder = totalCardsToDeal % playerCount;
  return List<int>.generate(
    playerCount,
    (index) => base + (index < remainder ? 1 : 0),
  );
}

enum ManualMarkType {
  has,
  doesNotHave;

  String toJson() => name;

  static ManualMarkType fromJson(String value) =>
      ManualMarkType.values.firstWhere((e) => e.name == value);
}

class PlayerConfig {
  const PlayerConfig({
    required this.id,
    required this.name,
    required this.handSize,
    this.isMe = false,
  });

  final String id;
  final String name;
  final int handSize;
  final bool isMe;

  PlayerConfig copyWith({
    String? id,
    String? name,
    int? handSize,
    bool? isMe,
  }) => PlayerConfig(
    id: id ?? this.id,
    name: name ?? this.name,
    handSize: handSize ?? this.handSize,
    isMe: isMe ?? this.isMe,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'handSize': handSize,
    'isMe': isMe,
  };

  factory PlayerConfig.fromJson(Map<String, dynamic> json) => PlayerConfig(
    id: json['id'] as String,
    name: json['name'] as String,
    handSize: json['handSize'] as int,
    isMe: json['isMe'] as bool? ?? false,
  );
}

class ClueEvent {
  const ClueEvent({
    required this.id,
    required this.suggesterIndex,
    required this.suspectId,
    required this.weaponId,
    required this.roomId,
    this.passedPlayerIndices = const [],
    this.responderIndex,
    this.shownCardId,
    this.note,
  });

  final String id;
  final int suggesterIndex;
  final String suspectId;
  final String weaponId;
  final String roomId;
  final List<int> passedPlayerIndices;
  final int? responderIndex;
  final String? shownCardId;
  final String? note;

  List<String> get cardIds => [suspectId, weaponId, roomId];

  ClueEvent copyWith({
    String? id,
    int? suggesterIndex,
    String? suspectId,
    String? weaponId,
    String? roomId,
    List<int>? passedPlayerIndices,
    int? responderIndex,
    bool clearResponder = false,
    String? shownCardId,
    bool clearShownCard = false,
    String? note,
    bool clearNote = false,
  }) => ClueEvent(
    id: id ?? this.id,
    suggesterIndex: suggesterIndex ?? this.suggesterIndex,
    suspectId: suspectId ?? this.suspectId,
    weaponId: weaponId ?? this.weaponId,
    roomId: roomId ?? this.roomId,
    passedPlayerIndices: passedPlayerIndices ?? this.passedPlayerIndices,
    responderIndex: clearResponder
        ? null
        : (responderIndex ?? this.responderIndex),
    shownCardId: clearShownCard ? null : (shownCardId ?? this.shownCardId),
    note: clearNote ? null : (note ?? this.note),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'suggesterIndex': suggesterIndex,
    'suspectId': suspectId,
    'weaponId': weaponId,
    'roomId': roomId,
    'passedPlayerIndices': passedPlayerIndices,
    'responderIndex': responderIndex,
    'shownCardId': shownCardId,
    'note': note,
  };

  factory ClueEvent.fromJson(Map<String, dynamic> json) => ClueEvent(
    id: json['id'] as String,
    suggesterIndex: json['suggesterIndex'] as int,
    suspectId: json['suspectId'] as String,
    weaponId: json['weaponId'] as String,
    roomId: json['roomId'] as String,
    passedPlayerIndices:
        (json['passedPlayerIndices'] as List<dynamic>? ?? const [])
            .map((e) => e as int)
            .toList(),
    responderIndex: json['responderIndex'] as int?,
    shownCardId: json['shownCardId'] as String?,
    note: json['note'] as String?,
  );
}

class AccusationEvent {
  const AccusationEvent({
    required this.id,
    required this.accuserIndex,
    required this.suspectId,
    required this.weaponId,
    required this.roomId,
  });

  final String id;
  final int accuserIndex;
  final String suspectId;
  final String weaponId;
  final String roomId;

  String get tripleKey => '$suspectId|$weaponId|$roomId';

  AccusationEvent copyWith({
    String? id,
    int? accuserIndex,
    String? suspectId,
    String? weaponId,
    String? roomId,
  }) => AccusationEvent(
    id: id ?? this.id,
    accuserIndex: accuserIndex ?? this.accuserIndex,
    suspectId: suspectId ?? this.suspectId,
    weaponId: weaponId ?? this.weaponId,
    roomId: roomId ?? this.roomId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'accuserIndex': accuserIndex,
    'suspectId': suspectId,
    'weaponId': weaponId,
    'roomId': roomId,
  };

  factory AccusationEvent.fromJson(Map<String, dynamic> json) =>
      AccusationEvent(
        id: json['id'] as String,
        accuserIndex: json['accuserIndex'] as int,
        suspectId: json['suspectId'] as String,
        weaponId: json['weaponId'] as String,
        roomId: json['roomId'] as String,
      );
}

enum ClueCardEventType {
  cardRevealed,
  cardNotHeld,
  hasCardInCategory,
  noCardsInCategory;

  String toJson() => name;

  static ClueCardEventType fromJson(String value) =>
      ClueCardEventType.values.firstWhere((e) => e.name == value);
}

class ClueCardEvent {
  const ClueCardEvent({
    required this.id,
    required this.type,
    required this.ownerIndex,
    this.cardId,
    this.category,
    this.note,
  });

  final String id;
  final ClueCardEventType type;
  final int ownerIndex;
  final String? cardId;
  final CardCategory? category;
  final String? note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.toJson(),
    'ownerIndex': ownerIndex,
    'cardId': cardId,
    'category': category?.name,
    'note': note,
  };

  factory ClueCardEvent.fromJson(Map<String, dynamic> json) => ClueCardEvent(
    id: json['id'] as String,
    type: ClueCardEventType.fromJson(json['type'] as String),
    ownerIndex: json['ownerIndex'] as int,
    cardId: json['cardId'] as String?,
    category: json['category'] == null
        ? null
        : CardCategory.values.firstWhere(
            (c) => c.name == (json['category'] as String),
          ),
    note: json['note'] as String?,
  );
}

class GameState {
  const GameState({
    required this.edition,
    required this.players,
    this.myCardIds = const {},
    this.publicCardIds = const {},
    this.clues = const [],
    this.clueCardEvents = const [],
    this.failedAccusations = const [],
    this.manualMarks = const {},
  });

  final CluedoEdition edition;
  final List<PlayerConfig> players;
  final Set<String> myCardIds;
  final Set<String> publicCardIds;
  final List<ClueEvent> clues;
  final List<ClueCardEvent> clueCardEvents;
  final List<AccusationEvent> failedAccusations;
  final Map<String, ManualMarkType> manualMarks;

  int get myPlayerIndex => players.indexWhere((p) => p.isMe);

  int? get myOwnerIndex {
    final idx = myPlayerIndex;
    return idx >= 0 ? playerOwnerIndex(idx) : null;
  }

  int get publicOwnerIndex => players.length + 1;

  int get totalPlayerCards =>
      players.fold<int>(0, (sum, player) => sum + player.handSize);

  List<CluedoCard> get cards => CluedoEditionData.cardsFor(edition);

  Map<String, CluedoCard> get cardMap => CluedoEditionData.cardMapFor(edition);

  String ownerName(int ownerIndex) {
    if (ownerIndex == kEnvelopeOwnerIndex) return 'Case File';
    if (ownerIndex == publicOwnerIndex) return 'Public';
    final playerIdx = ownerIndex - 1;
    if (playerIdx >= 0 && playerIdx < players.length) {
      return players[playerIdx].name;
    }
    return 'Unknown';
  }

  GameState copyWith({
    CluedoEdition? edition,
    List<PlayerConfig>? players,
    Set<String>? myCardIds,
    Set<String>? publicCardIds,
    List<ClueEvent>? clues,
    List<ClueCardEvent>? clueCardEvents,
    List<AccusationEvent>? failedAccusations,
    Map<String, ManualMarkType>? manualMarks,
  }) => GameState(
    edition: edition ?? this.edition,
    players: players ?? this.players,
    myCardIds: myCardIds ?? this.myCardIds,
    publicCardIds: publicCardIds ?? this.publicCardIds,
    clues: clues ?? this.clues,
    clueCardEvents: clueCardEvents ?? this.clueCardEvents,
    failedAccusations: failedAccusations ?? this.failedAccusations,
    manualMarks: manualMarks ?? this.manualMarks,
  );

  Map<String, dynamic> toJson() => {
    'edition': edition.name,
    'players': players.map((p) => p.toJson()).toList(),
    'myCardIds': myCardIds.toList(),
    'publicCardIds': publicCardIds.toList(),
    'clues': clues.map((c) => c.toJson()).toList(),
    'clueCardEvents': clueCardEvents.map((e) => e.toJson()).toList(),
    'failedAccusations': failedAccusations.map((a) => a.toJson()).toList(),
    'manualMarks': manualMarks.map((k, v) => MapEntry(k, v.toJson())),
  };

  factory GameState.fromJson(Map<String, dynamic> json) => GameState(
    edition: CluedoEdition.values.firstWhere(
      (e) => e.name == (json['edition'] as String),
      orElse: () => CluedoEdition.modern2023,
    ),
    players: (json['players'] as List<dynamic>)
        .map((e) => PlayerConfig.fromJson(e as Map<String, dynamic>))
        .toList(),
    myCardIds: (json['myCardIds'] as List<dynamic>? ?? const [])
        .map((e) => e as String)
        .toSet(),
    publicCardIds: (json['publicCardIds'] as List<dynamic>? ?? const [])
        .map((e) => e as String)
        .toSet(),
    clues: (json['clues'] as List<dynamic>? ?? const [])
        .map((e) => ClueEvent.fromJson(e as Map<String, dynamic>))
        .toList(),
    clueCardEvents: (json['clueCardEvents'] as List<dynamic>? ?? const [])
        .map((e) => ClueCardEvent.fromJson(e as Map<String, dynamic>))
        .toList(),
    failedAccusations: (json['failedAccusations'] as List<dynamic>? ?? const [])
        .map((e) => AccusationEvent.fromJson(e as Map<String, dynamic>))
        .toList(),
    manualMarks: (json['manualMarks'] as Map<String, dynamic>? ?? const {}).map(
      (key, value) => MapEntry(key, ManualMarkType.fromJson(value as String)),
    ),
  );
}
