# Clues — Cluedo Case Tracker

A zero-extra-dependency Flutter companion app for tracking **Cluedo / Clue** games, logging every clue, and calculating the highest-probability **Murderer**, **Weapon**, and **Location**.

## Features

- **4 Board Editions:**
  - **2023 (Default):** Miss Scarlett, Colonel Mustard, Chef White, Mayor Green, Solicitor Peacock, Professor Plum + Wrench & Clue Cards
  - **Classic UK:** Mrs. White, Reverend Green, Mrs. Peacock, Dagger, Spanner
  - **Classic US:** Miss Scarlet, Mr. Green, Knife, Wrench
  - **2016 (Orchid):** Dr. Orchid replacing Mrs. White
- **Bayesian Deduction & Probability Engine:** Computes live envelope probabilities, per-player ownership probabilities, and the **Top 5 joint `(Murderer, Weapon, Location)` combinations**.
- **Suggested Next Test:** Recommends high-information cards (maximum binary entropy) and suggests bluffing with your own card once a category is solved.
- **Interactive Detective Sheet:** Sticky-column matrix displaying manual marks (`✓` / `✗`), auto-deduced marks, and probability heatmaps. Tap any cell to cycle `Auto → Has → No → Auto`.
- **Full Evidence Logging:** Record **Suggestions** (auto-computing clockwise passers with toggleable overrides), **Clue Cards** (public reveal, nobody/Case File reveal, category elimination, secret category reveal), and **Failed Accusations** with edit, delete, undo, and contradiction alerts.
- **Edge-to-Edge Themes:** Noir Detective dark theme and Parchment light theme with Android safe-area support.

## How the Solver Works

1. **Direct Constraints:** Locks public cards, your hand, manual marks, passed players, revealed cards, and Clue Card outcomes into owner bitmasks.
2. **Fixed-Point Propagation:** Enforces Case File uniqueness per category, player hand-size saturation, disjunctive clause reduction, and disjoint-clause capacity saturation.
3. **Probabilistic Inference:** Uses exact closed-form math for symmetric states, exact DFS enumeration (node budget `30,000`), and deterministic log-space **Sequential Importance Sampling (SIS)** (`3,500` target valid worlds) when the search space is large.

## Project Structure

```text
lib/
  main.dart                       # App entry point, edge-to-edge & system UI overlay config
  models/
    cluedo_card.dart              # Card categories, editions (2023, UK, US, 2016), and decks
    game_models.dart              # Game state, players, clues, clue cards, accusations, JSON
  engine/
    cluedo_solver.dart            # Constraint propagation, DFS, SIS sampler, recommendations
  state/
    game_controller.dart          # ChangeNotifier state, undo stack, demo case generator
  ui/
    theme/app_theme.dart          # Dark (Noir) and light (Parchment) Material 3 themes
    screens/
      setup_screen.dart           # New game setup & one-tap Demo Case launcher
      home_shell.dart             # AppBar, 3-tab NavigationBar, FAB, deduction SnackBars
      dashboard_screen.dart       # Case File hero card, top 5 combos, category breakdowns
      detective_sheet_screen.dart # Interactive matrix with manual & deduced marks
      clue_log_screen.dart        # History for failed accusations, clue cards, suggestions
    widgets/
      log_clue_sheet.dart         # Bottom sheet for logging suggestions, clue cards, accusations
      card_inspector_sheet.dart   # Per-owner probability breakdown & quick manual overrides
test/
  cluedo_solver_test.dart         # Solver, edition, Clue Card, and JSON unit tests
  widget_test.dart                # UI flow, tab, logging, and Android safe-area widget tests
```

## Getting Started

Prerequisites: Flutter SDK (Dart `^3.12.2`).

```bash
flutter pub get
flutter run
```

## Checks & Tests

```bash
flutter analyze
flutter test
```
