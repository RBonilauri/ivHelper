import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';
import 'package:ivhelper/settings/settings_controller.dart';
import 'package:ivhelper/state/collection_controller.dart';
import 'package:ivhelper/state/meta_controller.dart';
import 'package:ivhelper/state/team_controller.dart';
import 'package:ivhelper/ui/battle_screen.dart';
import 'package:ivhelper/ui/team_builder_screen.dart';
import 'package:ivhelper/ui/type_badge.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_meta.dart';

Species _species(
  int dex,
  String name,
  PokeType type,
  String fast,
  String charged,
) =>
    Species(
      dex: dex,
      nameFr: name,
      base: const BaseStats(180, 160, 160),
      types: <PokeType>[type],
      fastMoves: <String>[fast],
      chargedMoves: <String>[charged],
    );

final SpeciesRepository _repository = SpeciesRepository(<Species>[
  _species(9, 'Tortank', PokeType.water, 'WATER_GUN', 'SURF'),
  _species(38, 'Feunard', PokeType.fire, 'EMBER', 'FLAMETHROWER'),
  _species(130, 'Léviator', PokeType.water, 'WATER_GUN', 'SURF'),
  _species(3, 'Florizarre', PokeType.grass, 'VINE_WHIP', 'SOLAR_BEAM'),
]);

final MoveBook _moves = MoveBook(const <Move>[
  Move(
    id: 'WATER_GUN',
    nameFr: 'Pistolet à O',
    type: PokeType.water,
    isFast: true,
    power: 3,
    energyGain: 3,
    turns: 1,
  ),
  Move(
    id: 'EMBER',
    nameFr: 'Flammèche',
    type: PokeType.fire,
    isFast: true,
    power: 7,
    energyGain: 6,
    turns: 2,
  ),
  Move(
    id: 'VINE_WHIP',
    nameFr: 'Fouet Lianes',
    type: PokeType.grass,
    isFast: true,
    power: 5,
    energyGain: 8,
    turns: 2,
  ),
  Move(
    id: 'SURF',
    nameFr: 'Surf',
    type: PokeType.water,
    isFast: false,
    power: 65,
    energy: 40,
  ),
  Move(
    id: 'FLAMETHROWER',
    nameFr: 'Lance-Flammes',
    type: PokeType.fire,
    isFast: false,
    power: 90,
    energy: 55,
  ),
  Move(
    id: 'SOLAR_BEAM',
    nameFr: 'Lance-Soleil',
    type: PokeType.grass,
    isFast: false,
    power: 150,
    energy: 80,
  ),
]);

Map<String, Object?> _entry(
  int rank,
  String name,
  String type,
  String fast,
  String charged,
) =>
    <String, Object?>{
      'rank': rank,
      'name': name,
      'species': name,
      'shadow': false,
      'types': <String>[type],
      'score': 90,
      'fast': <String, String>{'id': fast, 'name': fast, 'type': type},
      'charged': <Object?>[
        <String, String>{'id': charged, 'name': charged, 'type': type},
      ],
      'bestMatchups': <String>[],
      'worstMatchups': <String>[],
    };

final String _metaJson = jsonEncode(<String, Object?>{
  'updated': '2026-12-06',
  'source': 'PvPoke',
  'leagues': <String, Object?>{
    'great': <Object?>[
      _entry(1, 'Feunard', 'fire', 'EMBER', 'FLAMETHROWER'),
      _entry(2, 'Léviator', 'water', 'WATER_GUN', 'SURF'),
      _entry(3, 'Florizarre', 'grass', 'VINE_WHIP', 'SOLAR_BEAM'),
      _entry(4, 'Tortank', 'water', 'WATER_GUN', 'SURF'),
    ],
    'ultra': <Object?>[],
    'master': <Object?>[],
  },
});

Future<(TeamController, CollectionController, MetaController)> _setUp(
  WidgetTester tester,
) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = MemorySettingsStore();
  final collection = CollectionController(
    repository: _repository,
    moves: _moves,
    store: store,
  );
  final team =
      TeamController(repository: _repository, moves: _moves, store: store);
  final meta = MetaController(
    source: FakeMetaSource(local: _metaJson),
    store: store,
  );
  await tester.runAsync(meta.ensureLoaded);
  team
    ..setSpecies(0, _repository.findByName('Tortank'))
    ..setFast(0, _moves['WATER_GUN'])
    ..setCharged(0, 0, _moves['SURF']);
  return (team, collection, meta);
}

Finder _key(String key) => find.byKey(ValueKey<String>(key));

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(_key(key)).data!;

void main() {
  testWidgets('le team builder ouvre la simulation de combat', (tester) async {
    final (team, collection, meta) = await _setUp(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: TeamBuilderScreen(team: team, collection: collection, meta: meta),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('battle-open'));
    await tester.pumpAndSettle();
    expect(_key('battle-screen'), findsOneWidget);
    // Pas encore d'adversaire.
    expect(_key('battle-empty-opponents'), findsOneWidget);
  });

  testWidgets('adversaires de la méta et matrice des duels', (tester) async {
    final (team, collection, meta) = await _setUp(tester);
    Future<void> open() async {
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(team: team, collection: collection, meta: meta),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open();
    // Ni combat complet ni boucliers séparés : la matrice seule.
    expect(_key('battle-pages'), findsNothing);
    expect(_key('battle-tabs'), findsNothing);
    expect(_key('battle-shields-a-2'), findsNothing);
    expect(_key('battle-shields-b-2'), findsNothing);
    expect(_key('battle-winner'), findsNothing);

    // Choix des adversaires dans la méta de la ligue, avec recherche.
    Future<void> add(String name, int rank) async {
      await tester.tap(_key('battle-add-opponent'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: _key('battle-pick-search'),
          matching: find.byType(TextField),
        ),
        name.substring(0, 4),
      );
      await tester.pumpAndSettle();
      await tester.tap(_key('battle-pick-$rank'));
      await tester.pumpAndSettle();
    }

    // La liste est habillée comme la méta : couleur et types.
    await tester.tap(_key('battle-add-opponent'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _key('battle-pick-1'), matching: find.byType(TypeBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _key('battle-pick-1'), matching: find.byType(Card)),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await add('Feunard', 1);
    expect(
      find.descendant(
        of: _key('battle-opponent-0'),
        matching: find.text('Feunard'),
      ),
      findsOneWidget,
    );
    expect(_key('battle-empty-opponents'), findsNothing);
    expect(team.opponents, <String>['Feunard']);

    // Matrice : ton Pokémon contre chaque adversaire, note de duel, avec
    // 0, 1 ou 2 boucliers de chaque côté.
    final cell = int.parse(_text(tester, 'battle-cell-0-0'));
    expect(cell, inInclusiveRange(0, 1000));
    for (final s in <int>[0, 1, 2]) {
      expect(_key('battle-matrix-shields-$s'), findsOneWidget);
    }
    await tester.tap(_key('battle-matrix-shields-0'));
    await tester.pumpAndSettle();
    expect(int.parse(_text(tester, 'battle-cell-0-0')), inInclusiveRange(0, 1000));

    // Trois adversaires au plus.
    await add('Léviator', 2);
    await add('Florizarre', 3);
    expect(_key('battle-opponent-2'), findsOneWidget);
    expect(
      tester.widget<ActionChip>(_key('battle-add-opponent')).onPressed,
      isNull,
    );
    expect(_key('battle-cell-0-2'), findsOneWidget);
    // Retirer un adversaire.
    await tester.tap(
      find.descendant(
        of: _key('battle-opponent-1'),
        matching: find.byIcon(Icons.cancel),
      ),
    );
    await tester.pumpAndSettle();
    expect(_key('battle-opponent-2'), findsNothing);
    expect(team.opponents, <String>['Feunard', 'Florizarre']);

    // Les adversaires restent en quittant puis rouvrant la page.
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await open();
    expect(_key('battle-opponent-1'), findsOneWidget);

    // Même ligue que le team builder, dans les deux sens.
    await tester.tap(_key('battle-league-ultra'));
    await tester.pumpAndSettle();
    expect(team.league, MetaLeague.ultra);
    expect(_key('battle-missing'), findsOneWidget);
    team.setLeague(MetaLeague.great);
    await tester.pumpAndSettle();
    expect(_key('battle-missing'), findsNothing);
    expect(
      tester.widget<ChoiceChip>(_key('battle-league-great')).selected,
      isTrue,
    );
  });

  testWidgets('la ligue choisie dans le bilan vaut pour la simulation',
      (tester) async {
    final (team, collection, meta) = await _setUp(tester);
    tester.view.physicalSize = const Size(800, 5000);
    await tester.pumpWidget(
      MaterialApp(
        home: TeamBuilderScreen(team: team, collection: collection, meta: meta),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(_key('threat-league-master'));
    await tester.tap(_key('threat-league-master'));
    await tester.pumpAndSettle();
    expect(team.league, MetaLeague.master);
    await tester.ensureVisible(_key('battle-open'));
    await tester.tap(_key('battle-open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(_key('battle-league-master')).selected,
      isTrue,
    );
  });
}
