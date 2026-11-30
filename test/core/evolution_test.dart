import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/evolution.dart';
import 'package:ivhelper/core/league.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/sprite.dart';
import 'package:ivhelper/core/stats.dart';

Map<String, Object?> _s(
  int dex,
  String name, {
  List<Map<String, Object?>>? evolutions,
  String? mega,
  Map<String, Object?> extra = const <String, Object?>{},
}) =>
    <String, Object?>{
      'dex': dex,
      'name': name,
      'atk': 100,
      'def': 100,
      'sta': 100,
      'types': <String>['normal'],
      'fast': <String>[],
      'charged': <String>[],
      if (evolutions != null) 'evolutions': evolutions,
      if (mega != null) 'mega': mega,
      ...extra,
    };

final SpeciesRepository _repo = SpeciesRepository.fromJson(
  jsonEncode(<Object?>[
    _s(4, 'Salamèche', evolutions: <Map<String, Object?>>[
      <String, Object?>{'to': 'Reptincel', 'candy': 25},
    ]),
    _s(5, 'Reptincel', evolutions: <Map<String, Object?>>[
      <String, Object?>{'to': 'Dracaufeu', 'candy': 100},
    ]),
    _s(6, 'Dracaufeu', extra: <String, Object?>{
      'sprite': 'pm6',
      'thirdMoveDust': 10000,
      'thirdMoveCandy': 25,
      'buddyDistance': 3.0,
    }),
    _s(6, 'Méga-Dracaufeu X', mega: 'Dracaufeu', extra: <String, Object?>{
      'megaEnergy': 200,
      'megaEnergyNext': 40,
    }),
    _s(6, 'Méga-Dracaufeu Y', mega: 'Dracaufeu'),
    _s(52, 'Miaouss', evolutions: <Map<String, Object?>>[
      <String, Object?>{'to': 'Persian', 'candy': 50, 'candyPurified': 45},
    ]),
    _s(52, "Miaouss d'Alola", evolutions: <Map<String, Object?>>[
      <String, Object?>{'to': "Persian d'Alola", 'candy': 50},
    ], extra: <String, Object?>{'sprite': 'pm52.fALOLA', 'spriteShiny': false}),
    _s(52, 'Miaouss de Galar', evolutions: <Map<String, Object?>>[
      <String, Object?>{'to': 'Berserkatt', 'candy': 50},
    ]),
    _s(53, 'Persian'),
    _s(53, "Persian d'Alola"),
    _s(863, 'Berserkatt'),
    _s(143, 'Ronflex'),
  ]),
);

List<String> _names(EvolutionNode node) => <String>[
      node.species.nameFr,
      for (final c in node.children) ..._names(c),
    ];

void main() {
  group('évolution', () {
    test('lue depuis species.json avec ses conditions', () {
      final e = Evolution.fromJson(<String, Object?>{
        'to': 'Tarpaud',
        'candy': 100,
        'candyPurified': 90,
        'item': 'Roche Royale',
        'tradeFree': true,
      });
      expect(e.to, 'Tarpaud');
      expect(e.candy, 100);
      expect(e.candyLabel, '100 bonbons');
      expect(e.details, <String>[
        'Roche Royale',
        'Purifié : 90 bonbons',
        'Gratuit après un échange',
      ]);
    });

    test('toutes les conditions, en français', () {
      final e = Evolution.fromJson(<String, Object?>{
        'to': 'X',
        'candy': 1,
        'item': 'Pièce de Mordudor',
        'itemCount': 999,
        'lure': 'Module Leurre Magnétique',
        'buddyKm': 10.0,
        'time': 'night',
        'gender': 'female',
        'upsideDown': true,
        'move': 'Draco-Ascension',
        'quest': 'Attraper 30 Pokémon Poison',
      });
      expect(e.candyLabel, '1 bonbon');
      expect(e.details, <String>[
        'Pièce de Mordudor ×999',
        'Module Leurre Magnétique',
        'Femelle',
        'De nuit',
        'Copain : 10 km',
        'Téléphone à l\'envers',
        'Avec l\'attaque Draco-Ascension',
        'Attraper 30 Pokémon Poison',
      ]);
      expect(
        Evolution.fromJson(<String, Object?>{'to': 'Y', 'buddy': true, 'time': 'day'})
            .details,
        <String>['De jour', 'En copain'],
      );
      expect(
        Evolution.fromJson(<String, Object?>{'to': 'Z', 'time': 'dusk'}).details,
        <String>['Au crépuscule'],
      );
      expect(
        Evolution.fromJson(<String, Object?>{'to': 'Z', 'time': 'fullMoon'})
            .details,
        <String>['Pleine lune'],
      );
      // Sans coût connu.
      expect(Evolution.fromJson(<String, Object?>{'to': 'Z'}).candyLabel, isNull);
    });

    test('espèce : évolutions, énergie méga et autres coûts', () {
      final miaouss = _repo.findByName('Miaouss')!;
      expect(miaouss.evolutions.single.to, 'Persian');
      expect(miaouss.evolutions.single.candyPurified, 45);
      final mega = _repo.findByName('Méga-Dracaufeu X')!;
      expect(mega.megaEnergy, 200);
      expect(mega.megaEnergyNext, 40);
      final dracaufeu = _repo.findByName('Dracaufeu')!;
      expect(dracaufeu.evolutions, isEmpty);
      expect(dracaufeu.thirdMoveDust, 10000);
      expect(dracaufeu.thirdMoveCandy, 25);
      expect(dracaufeu.buddyDistance, 3.0);
      expect(_repo.findByName('Ronflex')!.megaEnergy, isNull);
    });
  });

  group('ligne évolutive', () {
    test('forme régionale : seulement sa ligne', () {
      final line = _repo.evolutionLine(_repo.findByName("Persian d'Alola")!);
      expect(_names(line), <String>["Miaouss d'Alola", "Persian d'Alola"]);
      expect(line.children.single.via!.candy, 50);
      expect(
        _names(_repo.evolutionLine(_repo.findByName('Miaouss')!)),
        <String>['Miaouss', 'Persian'],
      );
      expect(
        _names(_repo.evolutionLine(_repo.findByName('Berserkatt')!)),
        <String>['Miaouss de Galar', 'Berserkatt'],
      );
    });

    test('du premier stade aux méga', () {
      final line = _repo.evolutionLine(_repo.findByName('Méga-Dracaufeu Y')!);
      expect(_names(line), <String>[
        'Salamèche',
        'Reptincel',
        'Dracaufeu',
        'Méga-Dracaufeu X',
        'Méga-Dracaufeu Y',
      ]);
      final dracaufeu = line.children.single.children.single;
      expect(dracaufeu.via!.candy, 100);
      expect(dracaufeu.children.first.via, isNull);
      expect(dracaufeu.children.first.species.isMega, isTrue);
    });

    test('sans évolution : l\'espèce seule', () {
      final line = _repo.evolutionLine(_repo.findByName('Ronflex')!);
      expect(_names(line), <String>['Ronflex']);
      expect(line.via, isNull);
    });
  });

  group('icône du jeu', () {
    test('adresse de l\'icône normale et shiny', () {
      final dracaufeu = _repo.findByName('Dracaufeu')!;
      expect(dracaufeu.sprite, 'pm6');
      expect(dracaufeu.spriteShiny, isTrue);
      expect(
        spriteUrl(dracaufeu),
        'https://raw.githubusercontent.com/PokeMiners/pogo_assets/master/'
        'Images/Pokemon%20-%20256x256/Addressable%20Assets/pm6.icon.png',
      );
      expect(spriteUrl(dracaufeu, shiny: true), endsWith('/pm6.s.icon.png'));
    });

    test('sans shiny ou sans icône', () {
      final alola = _repo.findByName("Miaouss d'Alola")!;
      expect(alola.spriteShiny, isFalse);
      expect(spriteUrl(alola), endsWith('/pm52.fALOLA.icon.png'));
      expect(spriteUrl(alola, shiny: true), isNull);
      expect(spriteUrl(_repo.findByName('Ronflex')!), isNull);
    });
  });

  group('PC max (IV 15/15/15)', () {
    test('niveaux 40 et 50, vérifiés par un port Python', () {
      const flambusard = Species(
        dex: 663,
        nameFr: 'Flambusard',
        base: BaseStats(176, 155, 186),
      );
      expect(maxCp(flambusard, 40), 2205);
      expect(maxCp(flambusard, 50), 2493);
    });
  });

  group('meilleurs IV par ligue', () {
    const flambusard = Species(
      dex: 663,
      nameFr: 'Flambusard',
      base: BaseStats(176, 155, 186),
    );

    test('rang 1 de chaque ligue, niveau 50 au plus', () {
      // Vérifié par un port Python indépendant (niveau 50 au plus).
      expect(leagueBest(flambusard, League.great).iv, const Iv(0, 13, 15));
      expect(leagueBest(flambusard, League.great).level, 26);
      expect(leagueBest(flambusard, League.ultra).iv, const Iv(15, 15, 15));
      expect(leagueBest(flambusard, League.little).iv, const Iv(0, 14, 2));
      final master = leagueBest(flambusard, League.master);
      expect(master.iv, const Iv(15, 15, 15));
      expect(master.level, 50);
    });

    test('PC, PV et stats au niveau trouvé', () {
      final b = leagueBest(flambusard, League.great);
      expect(b.cp, computeCp(flambusard.base, b.iv, b.level));
      expect(b.cp, lessThanOrEqualTo(1500));
      expect(b.hp, computeHp(flambusard.base, b.iv, b.level));
      expect(b.atk, (176 + b.iv.atk) * cpm(b.level));
      expect(b.def, (155 + b.iv.def) * cpm(b.level));
    });
  });
}
