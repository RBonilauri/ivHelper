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
);
const Move _rockSlide = Move(
  id: 'ROCK_SLIDE',
  nameFr: 'Éboulement',
  type: PokeType.rock,
  isFast: false,
  power: 65,
  energy: 40,
);

Future<void> _pump(WidgetTester tester, Widget line) => tester.pumpWidget(
      MaterialApp(home: Scaffold(body: line)),
    );

void main() {
  testWidgets('chargée avec l\'immédiate : compteurs d\'énergie',
      (tester) async {
    await _pump(
      tester,
      const MoveLine(move: _rockSlide, label: 'Éboulement', fast: _mudShot),
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('energy-count-ROCK_SLIDE')),
          )
          .data,
      '5 · 4 · 5',
    );
  });

  testWidgets('sans immédiate, ou sur l\'immédiate : rien', (tester) async {
    await _pump(
      tester,
      const MoveLine(move: _rockSlide, label: 'Éboulement'),
    );
    expect(find.byKey(const ValueKey<String>('energy-count-ROCK_SLIDE')),
        findsNothing);
    await _pump(
      tester,
      const MoveLine(move: _mudShot, label: 'Tir de Boue', fast: _mudShot),
    );
    expect(find.byKey(const ValueKey<String>('energy-count-MUD_SHOT')),
        findsNothing);
  });
}
