import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clues/main.dart';
import 'package:clues/models/cluedo_card.dart';
import 'package:clues/models/game_models.dart';
import 'package:clues/state/game_controller.dart';
import 'package:clues/ui/screens/dashboard_screen.dart';

void main() {
  testWidgets(
    'Setup screen renders edition selector and Try Demo Case button',
    (WidgetTester tester) async {
      await tester.pumpWidget(const CluedoApp());

      expect(find.text('Cluedo Case Tracker'), findsOneWidget);
      expect(find.text('Try Demo Case'), findsOneWidget);
      expect(find.text('2023'), findsOneWidget);
      expect(find.text('Classic UK'), findsOneWidget);
      expect(find.text('Classic US'), findsOneWidget);
      expect(find.text('2016 (Orchid)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Start Investigation'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Start Investigation'), findsOneWidget);
    },
  );

  testWidgets('Try Demo Case navigates to Dashboard and shows probabilities', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const CluedoApp());

    await tester.tap(find.text('Try Demo Case'));
    await tester.pumpAndSettle();

    expect(find.text('Confidential Case File'), findsOneWidget);
    expect(find.text('Murderer'), findsOneWidget);
    expect(find.text('Weapon'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Suspects'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Weapons'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Weapons'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Rooms'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Rooms'), findsOneWidget);
  });

  testWidgets('Switching to Detective Sheet and Clue Log renders cleanly', (
    WidgetTester tester,
  ) async {
    final controller = GameController(
      initialState: GameController.createDemoGame(),
      startInGame: true,
    );
    await tester.pumpWidget(CluedoApp(initialController: controller));
    await tester.pumpAndSettle();

    // Switch to Sheet tab.
    await tester.tap(find.text('Sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Tap any cell to cycle mark'), findsOneWidget);
    expect(find.text('SUSPECTS'), findsOneWidget);

    // Switch to Clue Log tab.
    await tester.tap(find.text('Clue Log'));
    await tester.pumpAndSettle();
    expect(find.text('Suggestions (Newest First)'), findsOneWidget);
    expect(find.text('Failed Accusations'), findsOneWidget);
  });

  testWidgets(
    'Logging a clue updates Clue Log and recalculates probabilities',
    (WidgetTester tester) async {
      final controller = GameController(
        initialState: GameController.createDemoGame(),
        startInGame: true,
      );
      await tester.pumpWidget(CluedoApp(initialController: controller));
      await tester.pumpAndSettle();

      final initialClues = controller.state.clues.length;

      await tester.tap(find.text('Log Clue'));
      await tester.pumpAndSettle();

      expect(find.text('Log Turn Evidence'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Log Suggestion'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Log Suggestion'));
      await tester.pumpAndSettle();

      expect(controller.state.clues.length, initialClues + 1);
    },
  );

  testWidgets('Tapping a Detective Sheet cell cycles manual mark', (
    WidgetTester tester,
  ) async {
    final controller = GameController(
      initialState: GameController.createDemoGame(),
      startInGame: true,
    );
    await tester.pumpWidget(CluedoApp(initialController: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sheet'));
    await tester.pumpAndSettle();

    final targetKey = markKey(playerOwnerIndex(1), 'mustard');
    expect(controller.state.manualMarks[targetKey], isNull);

    final cellFinder = find.byKey(const ValueKey('sheet_2_mustard'));
    await tester.tap(cellFinder);
    await tester.pumpAndSettle();
    expect(controller.state.manualMarks[targetKey], ManualMarkType.has);

    await tester.tap(cellFinder);
    await tester.pumpAndSettle();
    expect(controller.state.manualMarks[targetKey], ManualMarkType.doesNotHave);

    await tester.tap(cellFinder);
    await tester.pumpAndSettle();
    expect(controller.state.manualMarks[targetKey], isNull);
  });

  testWidgets('LogClueSheet respects Android bottom navigation bar inset', (
    WidgetTester tester,
  ) async {
    final dpr = tester.view.devicePixelRatio;
    tester.view.padding = FakeViewPadding(top: 24 * dpr, bottom: 48 * dpr);
    tester.view.viewPadding = FakeViewPadding(top: 24 * dpr, bottom: 48 * dpr);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    final controller = GameController(
      initialState: GameController.createDemoGame(),
      startInGame: true,
    );
    await tester.pumpWidget(CluedoApp(initialController: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log Clue'));
    await tester.pumpAndSettle();

    final submitFinder = find.text('Log Suggestion');
    await tester.scrollUntilVisible(
      submitFinder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();

    final screenHeight = tester.view.physicalSize.height / dpr;
    final bottomEdge = tester.getBottomLeft(submitFinder).dy;
    expect(bottomEdge, lessThanOrEqualTo(screenHeight - 48));
  });

  testWidgets('HomeShell respects landscape right-side navigation bar inset', (
    WidgetTester tester,
  ) async {
    final dpr = tester.view.devicePixelRatio;
    tester.view.padding = FakeViewPadding(right: 48 * dpr);
    tester.view.viewPadding = FakeViewPadding(right: 48 * dpr);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    final controller = GameController(
      initialState: GameController.createDemoGame(),
      startInGame: true,
    );
    await tester.pumpWidget(CluedoApp(initialController: controller));
    await tester.pumpAndSettle();

    final screenWidth = tester.view.physicalSize.width / dpr;
    final dashboardRight = tester
        .getBottomRight(find.byType(DashboardScreen))
        .dx;
    expect(dashboardRight, lessThanOrEqualTo(screenWidth - 48));
  });

  testWidgets('Logging a Clue Card with Nobody solves that card in Case File', (
    WidgetTester tester,
  ) async {
    final controller = GameController(
      initialState: const GameState(
        edition: CluedoEdition.modern2023,
        players: [
          PlayerConfig(id: 'p1', name: 'You', handSize: 5, isMe: true),
          PlayerConfig(id: 'p2', name: 'Alice', handSize: 5),
          PlayerConfig(id: 'p3', name: 'Bob', handSize: 4),
          PlayerConfig(id: 'p4', name: 'Carol', handSize: 4),
        ],
      ),
      startInGame: true,
    );
    await tester.pumpWidget(CluedoApp(initialController: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log Clue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clue Card'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nobody (Case File!)'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Log Clue Card'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Log Clue Card'));
    await tester.pumpAndSettle();

    expect(controller.state.clueCardEvents.length, 1);
    final event = controller.state.clueCardEvents.first;
    expect(event.ownerIndex, kEnvelopeOwnerIndex);
    expect(controller.result.envelopeProbabilities[event.cardId!], 1.0);
  });
}
