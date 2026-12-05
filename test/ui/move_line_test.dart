import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/ui/move_line.dart';
import 'package:material_ui/material_ui.dart';

const Move _mudShot = Move(
  id: 'MUD_SHOT',
  nameFr: 'Tir de Boue',
  type: PokeType.ground,
  isFast: true,
  power: 3,
  energyGain: 9,
  turns: 2,
  archetype: 'Fast Charge',
);
const Move _rockSlide = Move(
  id: 'ROCK_SLIDE',
  nameFr: 'Éboulement',
  type: PokeType.rock,
  isFast: false,
  power: 65,
  energy: 40,
  archetype: 'Spam/Bait',
);

Future<void> _pump(WidgetTester tester, Widget line) => tester.pumpWidget(
      MaterialApp(home: Scaffold(body: line)),
    );

void main() {
  testWidgets('pas de compteur sous la ligne : il est dans le détail',
      (tester) async {
    await _pump(
      tester,
      const MoveLine(move: _rockSlide, label: 'Éboulement', fast: _mudShot),
    );
    expect(find.byKey(const ValueKey<String>('energy-count-ROCK_SLIDE')),
        findsNothing);
  });

  testWidgets('étiquettes sous le nom : catégorie PvPoke et couverture',
      (tester) async {
    await _pump(
      tester,
      const MoveLine(
        move: _rockSlide,
        label: 'Éboulement',
        types: <PokeType>[PokeType.ground],
      ),
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('move-tags-ROCK_SLIDE')),
          )
          .data,
      'Appât · Couverture',
    );
  });

  testWidgets('détail d\'une chargée : coût, dégâts par énergie, compteurs',
      (tester) async {
    await _pump(
      tester,
      const MoveLine(
        move: _rockSlide,
        label: 'Éboulement',
        types: <PokeType>[PokeType.ground],
        fast: _mudShot,
      ),
    );
    await tester.tap(find.byType(MoveLine));
    await tester.pumpAndSettle();
    String stat(String key) => tester
        .widget<Text>(find.byKey(ValueKey<String>('move-stat-$key')))
        .data!;
    expect(find.byKey(const ValueKey<String>('move-detail')), findsOneWidget);
    expect(stat('energy'), '40');
    expect(find.text('Coût en énergie · 2 barres'), findsOneWidget);
    // 65 / 40, sans bonus de même type.
    expect(stat('dpe'), '1,63');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('move-counts-MUD_SHOT')),
          )
          .data,
      '5 · 4 · 5',
    );
    expect(find.text('Appât'), findsWidgets);
    expect(
      find.textContaining('lancée souvent pour faire tomber les boucliers'),
      findsOneWidget,
    );
  });

  testWidgets('détail d\'une immédiate : énergie et dégâts par tour, durée',
      (tester) async {
    await _pump(
      tester,
      const MoveLine(
        move: _mudShot,
        label: 'Tir de Boue',
        types: <PokeType>[PokeType.ground],
      ),
    );
    await tester.tap(find.byType(MoveLine));
    await tester.pumpAndSettle();
    String stat(String key) => tester
        .widget<Text>(find.byKey(ValueKey<String>('move-stat-$key')))
        .data!;
    expect(stat('energy'), '+9');
    expect(stat('ept'), '4,5');
    expect(stat('duration'), '1 s');
    expect(find.text('Durée (2 tours)'), findsOneWidget);
    // 3 × 1,2 / 2.
    expect(stat('dpt'), '1,8');
  });
}
