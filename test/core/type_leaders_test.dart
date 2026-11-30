import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/type_leaders.dart';

Map<String, Object?> _s(int dex, String name, List<String> types,
        {String? mega}) =>
    <String, Object?>{
      'dex': dex,
      'name': name,
      'atk': 100,
      'def': 100,
      'sta': 100,
      'types': types,
      'fast': <String>[],
      'charged': <String>[],
      if (mega != null) 'mega': mega,
    };

final SpeciesRepository _repo = SpeciesRepository.fromJson(
  jsonEncode(<Object?>[
    _s(38, 'Feunard', <String>['fire']),
    _s(195, 'Maraiste', <String>['water', 'ground']),
    _s(9, 'Tortank', <String>['water']),
    _s(9, 'Méga-Tortank', <String>['water'], mega: 'Tortank'),
    _s(423, 'Tritosor', <String>['ground', 'water']),
    _s(134, 'Aquali', <String>['water']),
    _s(131, 'Lokhlass', <String>['water', 'ice']),
    _s(73, 'Tentacruel', <String>['water', 'poison']),
  ]),
);

MetaSnapshot _meta({bool withOrder = true}) => MetaSnapshot.fromJson(
      jsonEncode(<String, Object?>{
        'updated': '2026-11-30',
        'leagues': <String, Object?>{
          'great': <Object?>[
            for (final (i, n) in <String>[
              'Feunard',
              'Maraiste (Obscur)',
              'Tortank',
            ].indexed)
              <String, Object?>{
                'rank': i + 1,
                'name': n,
                'species': n.replaceFirst(' (Obscur)', ''),
                'shadow': n.endsWith('(Obscur)'),
                'types': <String>['water'],
                'fast': <String, String>{'id': 'A', 'name': 'A', 'type': 'water'},
                'charged': <Object?>[],
              },
          ],
        },
        if (withOrder)
          'order': <String, Object?>{
            'great': <String>[
              'Feunard',
              'Maraiste (Obscur)',
              'Tortank',
              'Maraiste',
              'Méga-Tortank',
              'Tritosor',
              'Inconnu',
              'Aquali',
              'Lokhlass',
              'Tentacruel',
            ],
          },
      }),
    );

List<String> _names(List<TypeLeader> l) => <String>[for (final x in l) x.name];
List<int> _ranks(List<TypeLeader> l) => <int>[for (final x in l) x.rank];

void main() {
  test('un type : les 5 mieux classés qui l\'ont, espèces distinctes', () {
    final l = typeLeaders(
      _meta(),
      _repo,
      const <PokeType>[PokeType.water],
      MetaLeague.great,
    );
    // Maraiste n'apparaît qu'une fois (sa forme obscure, mieux classée) ;
    // pas de méga en ligue normale ; « Inconnu » absent de species.json.
    expect(
      _names(l),
      <String>['Maraiste (Obscur)', 'Tortank', 'Tritosor', 'Aquali', 'Lokhlass'],
    );
    expect(_ranks(l), <int>[2, 3, 6, 8, 9]);
    expect(l.first.species.nameFr, 'Maraiste');
    expect(l.first.shadow, isTrue);
  });

  test('double type : exactement ces deux types, dans n\'importe quel ordre', () {
    for (final types in <List<PokeType>>[
      const <PokeType>[PokeType.water, PokeType.ground],
      const <PokeType>[PokeType.ground, PokeType.water],
    ]) {
      final l = typeLeaders(_meta(), _repo, types, MetaLeague.great);
      expect(_names(l), <String>['Maraiste (Obscur)', 'Tritosor']);
    }
  });

  test('sans classement complet : le top de la ligue, et vide sinon', () {
    expect(
      _names(
        typeLeaders(
          _meta(withOrder: false),
          _repo,
          const <PokeType>[PokeType.water],
          MetaLeague.great,
        ),
      ),
      <String>['Maraiste (Obscur)', 'Tortank'],
    );
    expect(
      typeLeaders(_meta(), _repo, const <PokeType>[PokeType.water], MetaLeague.ultra),
      isEmpty,
    );
    expect(
      typeLeaders(_meta(), _repo, const <PokeType>[], MetaLeague.great),
      isEmpty,
    );
  });
}
