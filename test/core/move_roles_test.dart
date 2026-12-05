import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/move_roles.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';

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
  power: 70,
  energy: 40,
  archetype: 'Spam/Bait',
);

const Move _earthquake = Move(
  id: 'EARTHQUAKE',
  nameFr: 'Séisme',
  type: PokeType.ground,
  isFast: false,
  power: 120,
  energy: 65,
  archetype: 'Nuke',
);

void main() {
  const types = <PokeType>[PokeType.ground];

  test('catégorie PvPoke en français, puis même type ou couverture', () {
    expect(
      <String>[for (final t in moveTags(_earthquake, types)) t.label],
      <String>['Nuke', 'Même type'],
    );
    expect(
      <String>[for (final t in moveTags(_rockSlide, types)) t.label],
      <String>['Appât', 'Couverture'],
    );
    expect(
      <String>[for (final t in moveTags(_mudShot, types)) t.label],
      <String>['Charge rapide', 'Même type'],
    );
    for (final t in moveTags(_rockSlide, types)) {
      expect(t.explanation, isNotEmpty);
    }
  });

  test('catégorie inconnue gardée telle quelle ; sans catégorie : le type',
      () {
    const odd = Move(
      id: 'X',
      nameFr: 'X',
      type: PokeType.ground,
      isFast: false,
      power: 50,
      energy: 50,
      archetype: 'Brand New',
    );
    expect(moveTags(odd, types).first.label, 'Brand New');
    const none = Move(
      id: 'Y',
      nameFr: 'Y',
      type: PokeType.rock,
      isFast: false,
      power: 50,
      energy: 50,
    );
    expect(
      <String>[for (final t in moveTags(none, types)) t.key],
      <String>['coverage'],
    );
  });

  test('chiffres comme PvPoke : dégâts par énergie, par tour, énergie par tour',
      () {
    // Séisme : 120 × 1,2 / 65.
    expect(damagePerEnergy(_earthquake, types), closeTo(144 / 65, 1e-9));
    // Éboulement, couverture : 70 / 40.
    expect(damagePerEnergy(_rockSlide, types), closeTo(1.75, 1e-9));
    expect(damagePerEnergy(_mudShot, types), isNull);
    // Tir de Boue : 3 × 1,2 / 2 tours, 9 / 2 tours, 1 seconde.
    expect(damagePerTurn(_mudShot, types), closeTo(1.8, 1e-9));
    expect(energyPerTurn(_mudShot), 4.5);
    expect(durationSeconds(_mudShot), 1);
    expect(energyPerTurn(_rockSlide), isNull);
  });
}
