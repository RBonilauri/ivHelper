import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/energy_count.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';

Move _fast(int gain, {String name = 'Immédiate'}) => Move(
      id: 'FAST_$gain',
      nameFr: name,
      type: PokeType.normal,
      isFast: true,
      power: 5,
      energyGain: gain,
      turns: 2,
    );

Move _charged(int energy, {String name = 'Chargée'}) => Move(
      id: 'CHARGED_$energy',
      nameFr: name,
      type: PokeType.normal,
      isFast: false,
      power: 80,
      energy: energy,
    );

void main() {
  test('l\'énergie en trop est gardée d\'une chargée à la suivante', () {
    // 9 par immédiate, chargée à 40 : 45 (5) puis 81 (4) puis 126 (5).
    expect(energyCounts(_fast(9), _charged(40)), <int>[5, 4, 5]);
    // 3 par immédiate, chargée à 50 : 51 (17), 102 (17), 150 (16).
    expect(energyCounts(_fast(3), _charged(50)), <int>[17, 17, 16]);
    // Division exacte : toujours le même nombre.
    expect(energyCounts(_fast(5), _charged(35)), <int>[7, 7, 7]);
    expect(energyCounts(_fast(20), _charged(55)), <int>[3, 3, 3]);
  });

  test('nombre de lancers au choix', () {
    expect(energyCounts(_fast(9), _charged(40), throws: 1), <int>[5]);
    expect(
      energyCounts(_fast(9), _charged(40), throws: 5),
      <int>[5, 4, 5, 4, 5],
    );
  });

  test('énergie inconnue : pas de compteur', () {
    expect(energyCounts(_fast(0), _charged(40)), isEmpty);
    expect(energyCounts(_fast(9), _charged(0)), isEmpty);
    // Deux immédiates : pas de sens.
    expect(energyCounts(_fast(9), _fast(9)), isEmpty);
  });

  test('affichage', () {
    expect(formatEnergyCounts(<int>[5, 4, 5]), '5 · 4 · 5');
    expect(
      energyCountsLine(_fast(20, name: 'Calcination'), <Move>[
        _charged(55, name: 'Rapace'),
        _charged(40, name: 'Lance-Flammes'),
      ]),
      'Calcination → Rapace 3 · 3 · 3, Lance-Flammes 2 · 2 · 2',
    );
    // Les chargées sans énergie connue sont omises.
    expect(
      energyCountsLine(_fast(20, name: 'Calcination'), <Move>[
        _charged(0, name: 'Inconnue'),
        _charged(55, name: 'Rapace'),
      ]),
      'Calcination → Rapace 3 · 3 · 3',
    );
    expect(energyCountsLine(_fast(0), <Move>[_charged(55)]), isNull);
  });
}
