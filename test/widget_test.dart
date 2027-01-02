import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaibhav_games/src/app.dart';
import 'package:vaibhav_games/src/service/local_server_provider.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          localServerReadyProvider.overrideWith(
            (ref) => Future.error(StateError('Disabled in widget test')),
          ),
        ],
        child: const VaibhavGamesApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders Home lobby with Quick Pairing, 8 games, and navigates tabs',
      (tester) async {
    await pumpApp(tester);

    // Verify Home lobby header and Quick Pairing tiles
    expect(find.textContaining('vaibhav'), findsOneWidget);
    expect(find.text('3+2'), findsOneWidget);
    expect(find.text('5+0'), findsOneWidget);
    expect(find.text('10+5'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    // Scroll down to verify all 8 games appear inside Home lobby
    await tester.scrollUntilVisible(
      find.text('Shogi'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Chess'), findsAtLeastNWidgets(1));
    expect(find.text('Arimaa'), findsOneWidget);
    expect(find.text('Draughts'), findsOneWidget);
    expect(find.text('Tic-Tac-Toe'), findsOneWidget);
    expect(find.text('Othello'), findsOneWidget);
    expect(find.text('Connect Four'), findsOneWidget);
    expect(find.text('Shogi'), findsOneWidget);
    expect(find.text('Go'), findsOneWidget);

    // Navigate to Games tab & check search/setup
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    expect(find.text('Setup'), findsWidgets);
    expect(find.text('Search games or engines...'), findsOneWidget);

    // Filter Games catalog via search
    await tester.enterText(find.byType(TextField), 'shogi');
    await tester.pumpAndSettle();
    expect(find.text('Shogi'), findsOneWidget);
    expect(find.text('Othello'), findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    // Open QuickLaunchSheet via Setup and verify AI slider
    await tester.tap(find.text('Setup').first);
    await tester.pumpAndSettle();
    expect(find.text('Opponent'), findsOneWidget);
    expect(find.text('AI Strength'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    Navigator.of(tester.element(find.text('Opponent'))).pop();
    await tester.pumpAndSettle();

    // Navigate to Stats tab and drill into Chess GameStatsScreen
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Stats & History'), findsOneWidget);
    expect(find.text('GAMES PLAYED'), findsOneWidget);

    await tester.tap(find.text('Chess').last);
    await tester.pumpAndSettle();
    expect(find.text('Chess Stats'), findsOneWidget);
    expect(find.text('Performance'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Navigate to Settings tab and verify OLED & board themes
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('UI Theme'), findsOneWidget);
    expect(find.text('True black (OLED)'), findsOneWidget);
    expect(find.text('Board Theme'), findsOneWidget);
    expect(find.text('Brown'), findsAtLeastNWidgets(1));
    expect(find.text('Green'), findsOneWidget);
    expect(find.text('Blue'), findsOneWidget);
    expect(find.text('Purple'), findsOneWidget);
    expect(find.text('Slate'), findsOneWidget);
  });

  testWidgets('opens Customize home screen sheet from Home app bar',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byTooltip('Customize home screen'));
    await tester.pumpAndSettle();
    expect(find.text('Customize home screen'), findsOneWidget);
    expect(find.text('Quick pairing'), findsWidgets);
    expect(find.text('Board theme'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
  });
}
