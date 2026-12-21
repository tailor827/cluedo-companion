import 'package:flutter/material.dart';

enum CardCategory {
  suspect,
  weapon,
  room;

  String get label => switch (this) {
    CardCategory.suspect => 'Suspect',
    CardCategory.weapon => 'Weapon',
    CardCategory.room => 'Room',
  };

  String get pluralLabel => switch (this) {
    CardCategory.suspect => 'Suspects',
    CardCategory.weapon => 'Weapons',
    CardCategory.room => 'Rooms',
  };

  String get roleLabel => switch (this) {
    CardCategory.suspect => 'Murderer',
    CardCategory.weapon => 'Weapon',
    CardCategory.room => 'Location',
  };

  IconData get icon => switch (this) {
    CardCategory.suspect => Icons.person_outline,
    CardCategory.weapon => Icons.construction_outlined,
    CardCategory.room => Icons.meeting_room_outlined,
  };
}

class CluedoCard {
  const CluedoCard({
    required this.id,
    required this.name,
    required this.category,
    required this.accentColorValue,
  });

  final String id;
  final String name;
  final CardCategory category;
  final int accentColorValue;

  Color get accentColor => Color(accentColorValue);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CluedoCard &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          category == other.category;

  @override
  int get hashCode => Object.hash(id, category);
}

enum CluedoEdition {
  modern2023,
  classicUk,
  classicUs,
  modern;

  String get label => switch (this) {
    CluedoEdition.modern2023 => '2023',
    CluedoEdition.classicUk => 'Classic UK',
    CluedoEdition.classicUs => 'Classic US',
    CluedoEdition.modern => '2016 (Orchid)',
  };

  String get shortLabel => switch (this) {
    CluedoEdition.modern2023 => '2023',
    CluedoEdition.classicUk => 'UK',
    CluedoEdition.classicUs => 'US',
    CluedoEdition.modern => '2016',
  };
}

class CluedoEditionData {
  CluedoEditionData._();

  static const int totalCards = 21;
  static const int envelopeSize = 3;
  static const int defaultDealtCards = totalCards - envelopeSize;

  static const List<CluedoCard> _classicRooms = [
    CluedoCard(
      id: 'kitchen',
      name: 'Kitchen',
      category: CardCategory.room,
      accentColorValue: 0xFF4A90A4,
    ),
    CluedoCard(
      id: 'ballroom',
      name: 'Ballroom',
      category: CardCategory.room,
      accentColorValue: 0xFF5A9E8F,
    ),
    CluedoCard(
      id: 'conservatory',
      name: 'Conservatory',
      category: CardCategory.room,
      accentColorValue: 0xFF4A9F6F,
    ),
    CluedoCard(
      id: 'billiard_room',
      name: 'Billiard Room',
      category: CardCategory.room,
      accentColorValue: 0xFF3E8E68,
    ),
    CluedoCard(
      id: 'library',
      name: 'Library',
      category: CardCategory.room,
      accentColorValue: 0xFF7B6BA4,
    ),
    CluedoCard(
      id: 'study',
      name: 'Study',
      category: CardCategory.room,
      accentColorValue: 0xFF6B7BA4,
    ),
    CluedoCard(
      id: 'hall',
      name: 'Hall',
      category: CardCategory.room,
      accentColorValue: 0xFFA48B4A,
    ),
    CluedoCard(
      id: 'lounge',
      name: 'Lounge',
      category: CardCategory.room,
      accentColorValue: 0xFFA46B5A,
    ),
    CluedoCard(
      id: 'dining_room',
      name: 'Dining Room',
      category: CardCategory.room,
      accentColorValue: 0xFF9E6F4A,
    ),
  ];

  static const List<CluedoCard> _ukSuspects = [
    CluedoCard(
      id: 'scarlett',
      name: 'Miss Scarlett',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD94654,
    ),
    CluedoCard(
      id: 'mustard',
      name: 'Colonel Mustard',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD9A62E,
    ),
    CluedoCard(
      id: 'white',
      name: 'Mrs. White',
      category: CardCategory.suspect,
      accentColorValue: 0xFFCFD4DE,
    ),
    CluedoCard(
      id: 'green',
      name: 'Reverend Green',
      category: CardCategory.suspect,
      accentColorValue: 0xFF38B27A,
    ),
    CluedoCard(
      id: 'peacock',
      name: 'Mrs. Peacock',
      category: CardCategory.suspect,
      accentColorValue: 0xFF3B82C4,
    ),
    CluedoCard(
      id: 'plum',
      name: 'Professor Plum',
      category: CardCategory.suspect,
      accentColorValue: 0xFF9B59B6,
    ),
  ];

  static const List<CluedoCard> _usSuspects = [
    CluedoCard(
      id: 'scarlett',
      name: 'Miss Scarlet',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD94654,
    ),
    CluedoCard(
      id: 'mustard',
      name: 'Colonel Mustard',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD9A62E,
    ),
    CluedoCard(
      id: 'white',
      name: 'Mrs. White',
      category: CardCategory.suspect,
      accentColorValue: 0xFFCFD4DE,
    ),
    CluedoCard(
      id: 'green',
      name: 'Mr. Green',
      category: CardCategory.suspect,
      accentColorValue: 0xFF38B27A,
    ),
    CluedoCard(
      id: 'peacock',
      name: 'Mrs. Peacock',
      category: CardCategory.suspect,
      accentColorValue: 0xFF3B82C4,
    ),
    CluedoCard(
      id: 'plum',
      name: 'Professor Plum',
      category: CardCategory.suspect,
      accentColorValue: 0xFF9B59B6,
    ),
  ];

  static const List<CluedoCard> _modernSuspects = [
    CluedoCard(
      id: 'scarlett',
      name: 'Miss Scarlett',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD94654,
    ),
    CluedoCard(
      id: 'mustard',
      name: 'Colonel Mustard',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD9A62E,
    ),
    CluedoCard(
      id: 'orchid',
      name: 'Dr. Orchid',
      category: CardCategory.suspect,
      accentColorValue: 0xFFE06C9F,
    ),
    CluedoCard(
      id: 'green',
      name: 'Reverend Green',
      category: CardCategory.suspect,
      accentColorValue: 0xFF38B27A,
    ),
    CluedoCard(
      id: 'peacock',
      name: 'Mrs. Peacock',
      category: CardCategory.suspect,
      accentColorValue: 0xFF3B82C4,
    ),
    CluedoCard(
      id: 'plum',
      name: 'Professor Plum',
      category: CardCategory.suspect,
      accentColorValue: 0xFF9B59B6,
    ),
  ];

  static const List<CluedoCard> _ukWeapons = [
    CluedoCard(
      id: 'candlestick',
      name: 'Candlestick',
      category: CardCategory.weapon,
      accentColorValue: 0xFFE2B74B,
    ),
    CluedoCard(
      id: 'dagger',
      name: 'Dagger',
      category: CardCategory.weapon,
      accentColorValue: 0xFFA5B1C2,
    ),
    CluedoCard(
      id: 'lead_pipe',
      name: 'Lead Pipe',
      category: CardCategory.weapon,
      accentColorValue: 0xFF778CA3,
    ),
    CluedoCard(
      id: 'revolver',
      name: 'Revolver',
      category: CardCategory.weapon,
      accentColorValue: 0xFFB8A99A,
    ),
    CluedoCard(
      id: 'rope',
      name: 'Rope',
      category: CardCategory.weapon,
      accentColorValue: 0xFFC49A6C,
    ),
    CluedoCard(
      id: 'spanner',
      name: 'Spanner',
      category: CardCategory.weapon,
      accentColorValue: 0xFF8C9BAE,
    ),
  ];

  static const List<CluedoCard> _usWeapons = [
    CluedoCard(
      id: 'candlestick',
      name: 'Candlestick',
      category: CardCategory.weapon,
      accentColorValue: 0xFFE2B74B,
    ),
    CluedoCard(
      id: 'dagger',
      name: 'Knife',
      category: CardCategory.weapon,
      accentColorValue: 0xFFA5B1C2,
    ),
    CluedoCard(
      id: 'lead_pipe',
      name: 'Lead Pipe',
      category: CardCategory.weapon,
      accentColorValue: 0xFF778CA3,
    ),
    CluedoCard(
      id: 'revolver',
      name: 'Revolver',
      category: CardCategory.weapon,
      accentColorValue: 0xFFB8A99A,
    ),
    CluedoCard(
      id: 'rope',
      name: 'Rope',
      category: CardCategory.weapon,
      accentColorValue: 0xFFC49A6C,
    ),
    CluedoCard(
      id: 'spanner',
      name: 'Wrench',
      category: CardCategory.weapon,
      accentColorValue: 0xFF8C9BAE,
    ),
  ];

  static const List<CluedoCard> _suspects2023 = [
    CluedoCard(
      id: 'scarlett',
      name: 'Miss Scarlett',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD94654,
    ),
    CluedoCard(
      id: 'mustard',
      name: 'Colonel Mustard',
      category: CardCategory.suspect,
      accentColorValue: 0xFFD9A62E,
    ),
    CluedoCard(
      id: 'white',
      name: 'Chef White',
      category: CardCategory.suspect,
      accentColorValue: 0xFFCFD4DE,
    ),
    CluedoCard(
      id: 'green',
      name: 'Mayor Green',
      category: CardCategory.suspect,
      accentColorValue: 0xFF38B27A,
    ),
    CluedoCard(
      id: 'peacock',
      name: 'Solicitor Peacock',
      category: CardCategory.suspect,
      accentColorValue: 0xFF3B82C4,
    ),
    CluedoCard(
      id: 'plum',
      name: 'Professor Plum',
      category: CardCategory.suspect,
      accentColorValue: 0xFF9B59B6,
    ),
  ];

  static const List<CluedoCard> _weapons2023 = [
    CluedoCard(
      id: 'candlestick',
      name: 'Candlestick',
      category: CardCategory.weapon,
      accentColorValue: 0xFFE2B74B,
    ),
    CluedoCard(
      id: 'dagger',
      name: 'Dagger',
      category: CardCategory.weapon,
      accentColorValue: 0xFFA5B1C2,
    ),
    CluedoCard(
      id: 'lead_pipe',
      name: 'Lead Pipe',
      category: CardCategory.weapon,
      accentColorValue: 0xFF778CA3,
    ),
    CluedoCard(
      id: 'revolver',
      name: 'Revolver',
      category: CardCategory.weapon,
      accentColorValue: 0xFFB8A99A,
    ),
    CluedoCard(
      id: 'rope',
      name: 'Rope',
      category: CardCategory.weapon,
      accentColorValue: 0xFFC49A6C,
    ),
    CluedoCard(
      id: 'spanner',
      name: 'Wrench',
      category: CardCategory.weapon,
      accentColorValue: 0xFF8C9BAE,
    ),
  ];

  static List<CluedoCard> cardsFor(CluedoEdition edition) => switch (edition) {
    CluedoEdition.modern2023 => const [
      ..._suspects2023,
      ..._weapons2023,
      ..._classicRooms,
    ],
    CluedoEdition.classicUk => const [
      ..._ukSuspects,
      ..._ukWeapons,
      ..._classicRooms,
    ],
    CluedoEdition.classicUs => const [
      ..._usSuspects,
      ..._usWeapons,
      ..._classicRooms,
    ],
    CluedoEdition.modern => const [
      ..._modernSuspects,
      ..._ukWeapons,
      ..._classicRooms,
    ],
  };

  static List<CluedoCard> cardsByCategory(
    CluedoEdition edition,
    CardCategory category,
  ) => cardsFor(
    edition,
  ).where((c) => c.category == category).toList(growable: false);

  static Map<String, CluedoCard> cardMapFor(CluedoEdition edition) => {
    for (final card in cardsFor(edition)) card.id: card,
  };
}
