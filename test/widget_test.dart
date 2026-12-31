import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaibhav_games/src/app.dart';
import 'package:vaibhav_games/src/service/local_server_provider.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';

void main() {
  testWidgets('renders Home lobby with Quick Pairing, 8 games, and navigates tabs',
      (tester) async {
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

    // Verify Home lobby header and Quick Pairing tiles
    expect(find.textContaining('vaibhav'), findsOneWidget);
    expect(find.text('3+2'), findsOneWidget);
    expect(find.text('5+0'), findsOneWidget);
    expect(find.text('10+5'), findsOneWidget);

    // Scroll down to verify all 8 games appear inside Home lobby
    await tester.scrollUntilVisible(
      find.text('Shogi'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Chess'), findsOneWidget);
    expect(find.text('Arimaa'), findsOneWidget);
    expect(find.text('Draughts'), findsOneWidget);
    expect(find.text('Tic-Tac-Toe'), findsOneWidget);
    expect(find.text('Othello'), findsOneWidget);
    expect(find.text('Connect Four'), findsOneWidget);
    expect(find.text('Shogi'), findsOneWidget);
    expect(find.text('Go'), findsOneWidget);

    // Navigate to Games tab
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    expect(find.text('Setup'), findsWidgets);

    // Navigate to Stats tab
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Stats & History'), findsOneWidget);
    expect(find.text('GAMES PLAYED'), findsOneWidget);

    // Navigate to Settings tab and verify board themes
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('UI Theme'), findsOneWidget);
    expect(find.text('Board Theme'), findsOneWidget);
    expect(find.text('Brown'), findsAtLeastNWidgets(1));
    expect(find.text('Green'), findsOneWidget);
    expect(find.text('Blue'), findsOneWidget);
    expect(find.text('Purple'), findsOneWidget);
    expect(find.text('Slate'), findsOneWidget);
  });
}
