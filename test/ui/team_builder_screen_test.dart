import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/collection.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';
import 'package:ivhelper/settings/settings_controller.dart';
import 'package:ivhelper/state/collection_controller.dart';
import 'package:ivhelper/state/meta_controller.dart';
import 'package:ivhelper/state/team_controller.dart';
import 'package:ivhelper/ui/team_builder_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_meta.dart';

Species _species(int dex, String name, PokeType type, String fast) => Species(
      dex: dex,
      nameFr: name,
      base: const BaseStats(180, 160, 160),
      types: <PokeType>[type],
      fastMoves: <String>[fast],
    );

final SpeciesRepository _repository = SpeciesRepository(<Species>[
  _species(9, 'Tortank', PokeType.water, 'WATER_GUN'),
  _species(392, 'Simiabraz', PokeType.fire, 'EMBER'),
  _species(466, 'Élekable', PokeType.electric, 'THUNDER_SHOCK'),
  _species(143, 'Ronflex', PokeType.normal, 'TACKLE'),
]);

final MoveBook _moves = MoveBook(const <Move>[
  Move(id: 'WATER_GUN', nameFr: 'Pistolet à O', type: PokeType.water, isFast: true),
  Move(id: 'EMBER', nameFr: 'Flammèche', type: PokeType.fire, isFast: true),
  Move(
    id: 'THUNDER_SHOCK',
    nameFr: 'Éclair',
    type: PokeType.electric,
    isFast: true,
  ),
  Move(id: 'TACKLE', nameFr: 'Charge', type: PokeType.normal, isFast: true),
]);

Map<String, Object?> _opponent(
  int rank,
  String name,
  List<String> types,
  String move,
) =>
    <String, Object?>{
      'rank': rank,
      'name': name,
      'species': name,
      'shadow': false,
      'types': types,
      'score': 90,
      'fast': <String, String>{'id': 'X$rank', 'name': 'X', 'type': move},
      'charged': <Object?>[],
      'bestMatchups': <String>[],
      'worstMatchups': <String>[],
    };

final String _metaJson = jsonEncode(<String, Object?>{
  'updated': '2026-11-27',
  'source': 'PvPoke',
  'leagues': <String, Object?>{
    'great': <Object?>[
      _opponent(1, 'Feunard', <String>['fire'], 'fire'),
      _opponent(2, 'Ptéra', <String>['grass'], 'grass'),
      _opponent(3, 'Corvaillus', <String>['steel', 'flying'], 'flying'),
    ],
    'ultra': <Object?>[],
    'master': <Object?>[],
  },
});

void main() {
  testWidgets('« Ma meilleure équipe » propose et place trois Pokémon',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2200);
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
    const iv = Iv(0, 15, 15);
    final ids = <String, String>{};
    for (final s in <String>['Tortank', 'Simiabraz', 'Élekable']) {
      final species = _repository.findByName(s)!;
      ids[s] = collection
          .add(
            species,
            iv,
            50,
            SaveOptions(league: League.great, fastMove: species.fastMoves.first),
          )
          .id;
    }
    // Tortank déjà dans le troisième emplacement : il doit pouvoir passer
    // dans le premier.
    team.importFromCollection(2, ids['Tortank']!, _repository.findByName('Tortank')!);

    await tester.pumpWidget(
      MaterialApp(
        home: TeamBuilderScreen(team: team, collection: collection, meta: meta),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('best-team')));
    await tester.pumpAndSettle();
    expect(find.text('Couvre 100 % du top 3'), findsOneWidget);
    // La ligue est celle du team builder : plus de choix dans la feuille.
    expect(
      find.byKey(const ValueKey<String>('best-league-megaMaster')),
      findsNothing,
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('best-board'))).data,
      'Ligue Super',
    );
    expect(find.text('3 adversaires contrés sur 3'), findsOneWidget);
    // Solidité de la couverture et explication du classement.
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('best-depth-0')))
          .data,
      endsWith('battus par au moins deux membres'),
    );
    expect(find.byKey(const ValueKey<String>('info-best-ranking')),
        findsOneWidget);
    // Chaque membre a sa place : ouvreur, relais, finisseur.
    expect(
      <String?>[
        for (var i = 0; i < 3; i++)
          tester
              .widget<Text>(find.byKey(ValueKey<String>('best-role-0-$i')))
              .data,
      ],
      <String>['Ouvreur', 'Relais', 'Finisseur'],
    );
    // Toucher la place l'explique.
    await tester.tap(find.byKey(const ValueKey<String>('best-role-0-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('role-info')), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // Top 50 par défaut, top 100 au choix (la méta de test n'en a que 3).
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey<String>('best-top-50')),
          )
          .selected,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey<String>('best-top-100')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey<String>('best-top-100')),
          )
          .selected,
      isTrue,
    );
    expect(find.text('Couvre 100 % du top 3'), findsOneWidget);

    // Style offensif par défaut, défensif au choix.
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey<String>('best-style-offense')),
          )
          .selected,
      isTrue,
    );
    expect(find.byKey(const ValueKey<String>('best-exposed-0')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('best-plan-0')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('best-plan-0'))).data,
      startsWith('Ouverture : bat '),
    );
    await tester.tap(find.byKey(const ValueKey<String>('best-style-defense')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey<String>('best-style-defense')),
          )
          .selected,
      isTrue,
    );
    expect(find.byKey(const ValueKey<String>('best-team-0')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('info-best-style')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('best-use-0')));
    await tester.pumpAndSettle();
    expect(
      <String?>[for (final s in team.slots) s.species?.nameFr],
      <String>['Tortank', 'Simiabraz', 'Élekable'],
    );
    expect(
      <String?>[for (final s in team.slots) s.collectionId],
      <String?>[ids['Tortank'], ids['Simiabraz'], ids['Élekable']],
    );
    expect(team.slots[1].fast?.id, 'EMBER');

    // En Hyper (choisi en haut du team builder), rien n'est tagué.
    await tester.tap(find.byKey(const ValueKey<String>('team-league-ultra')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('best-team')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('best-board'))).data,
      'Ligue Hyper',
    );
    expect(
      find.text('Il faut au moins trois espèces différentes tagguées en '
          'ligue Hyper dans ta collection.'),
      findsOneWidget,
    );
  });

  testWidgets('une seule ligue pour tout le team builder, méga comprise',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2200);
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
    await tester.pumpWidget(
      MaterialApp(
        home: TeamBuilderScreen(team: team, collection: collection, meta: meta),
      ),
    );
    await tester.pumpAndSettle();
    // Super par défaut, choix en haut de la page.
    expect(team.league, isNull);
    expect(find.byKey(const ValueKey<String>('team-league')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('team-league-master')));
    await tester.pumpAndSettle();
    expect(team.league, MetaLeague.master);
    await tester.tap(find.byKey(const ValueKey<String>('team-league-mega')));
    await tester.pumpAndSettle();
    expect(team.league, MetaLeague.megaMaster);
    await tester.tap(find.byKey(const ValueKey<String>('team-league-great')));
    await tester.pumpAndSettle();
    expect(team.league, MetaLeague.megaGreat);
    await tester.tap(find.byKey(const ValueKey<String>('team-league-mega')));
    await tester.pumpAndSettle();
    expect(team.league, MetaLeague.great);
    // Les deux actions côte à côte en haut.
    expect(find.byKey(const ValueKey<String>('best-team')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('battle-open')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey<String>('best-team'))).dy,
      tester.getTopLeft(find.byKey(const ValueKey<String>('battle-open'))).dy,
    );
    // Carte d'un emplacement rempli : nom du Pokémon en titre.
    team.setSpecies(0, _repository.findByName('Tortank'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('slot-title-0'))).data,
      'Tortank',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('slot-title-1'))).data,
      'Pokémon 2',
    );
  });

  testWidgets('« Ma meilleure équipe » : imposer un ou deux Pokémon',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2200);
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
    final ids = <String, String>{};
    for (final s in <String>['Tortank', 'Simiabraz', 'Élekable', 'Ronflex']) {
      final species = _repository.findByName(s)!;
      ids[s] = collection
          .add(
            species,
            const Iv(0, 15, 15),
            50,
            SaveOptions(league: League.great, fastMove: species.fastMoves.first),
          )
          .id;
    }
    await tester.pumpWidget(
      MaterialApp(
        home: TeamBuilderScreen(team: team, collection: collection, meta: meta),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('best-team')));
    await tester.pumpAndSettle();
    Finder card(int i) => find.byKey(ValueKey<String>('best-team-$i'));

    // Imposer Ronflex : il est dans toutes les équipes.
    final ronflex = '${ids['Ronflex']}|Ronflex';
    await tester.tap(find.byKey(const ValueKey<String>('best-impose-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'ronf',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey<String>('best-impose-pick-${ids['Tortank']}|Tortank')),
      findsNothing,
    );
    await tester.tap(find.byKey(ValueKey<String>('best-impose-pick-$ronflex')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey<String>('best-imposed-$ronflex')), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(
        find.descendant(of: card(i), matching: find.text('Ronflex')),
        findsOneWidget,
        reason: 'équipe $i',
      );
    }
    expect(card(3), findsNothing);

    // Deux imposés au plus ; Ronflex n'est plus proposé.
    await tester.tap(find.byKey(const ValueKey<String>('best-impose-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey<String>('best-impose-pick-$ronflex')), findsNothing);
    final tortank = '${ids['Tortank']}|Tortank';
    await tester.tap(find.byKey(ValueKey<String>('best-impose-pick-$tortank')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('best-impose-add')), findsNothing);
    expect(card(1), findsOneWidget);
    expect(card(2), findsNothing);
    for (var i = 0; i < 2; i++) {
      expect(
        find.descendant(of: card(i), matching: find.text('Tortank')),
        findsOneWidget,
      );
    }

    // Ne plus imposer Ronflex.
    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey<String>('best-imposed-$ronflex')),
        matching: find.byTooltip('Ne plus imposer'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey<String>('best-imposed-$ronflex')), findsNothing);
    expect(find.byKey(const ValueKey<String>('best-impose-add')), findsOneWidget);
    expect(card(2), findsOneWidget);

    // L'équipe choisie se place comme d'habitude.
    await tester.tap(find.byKey(const ValueKey<String>('best-use-0')));
    await tester.pumpAndSettle();
    expect(
      <String?>[for (final s in team.slots) s.species?.nameFr],
      contains('Tortank'),
    );
  });

  testWidgets('« Ma meilleure équipe » : exclure des Pokémon, sans limite',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2200);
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
    final ids = <String, String>{};
    for (final s in <String>['Tortank', 'Simiabraz', 'Élekable', 'Ronflex']) {
      final species = _repository.findByName(s)!;
      ids[s] = collection
          .add(
            species,
            const Iv(0, 15, 15),
            50,
            SaveOptions(league: League.great, fastMove: species.fastMoves.first),
          )
          .id;
    }
    // Un second Ronflex : exclure Ronflex les écarte tous les deux.
    final snorlax = _repository.findByName('Ronflex')!;
    collection.add(
      snorlax,
      const Iv(15, 15, 15),
      50,
      SaveOptions(league: League.great, fastMove: snorlax.fastMoves.first),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TeamBuilderScreen(team: team, collection: collection, meta: meta),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('best-team')));
    await tester.pumpAndSettle();
    Finder card(int i) => find.byKey(ValueKey<String>('best-team-$i'));
    expect(card(1), findsOneWidget);

    final ronflex = '${ids['Ronflex']}|Ronflex';
    await tester.tap(find.byKey(const ValueKey<String>('best-exclude-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey<String>('best-exclude-pick-$ronflex')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey<String>('best-excluded-$ronflex')),
      findsOneWidget,
    );
    expect(card(0), findsOneWidget);
    expect(card(1), findsNothing);
    expect(
      find.descendant(of: card(0), matching: find.text('Ronflex')),
      findsNothing,
    );
    // Un exclu ne peut plus être imposé.
    await tester.tap(find.byKey(const ValueKey<String>('best-impose-add')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey<String>('best-impose-pick-$ronflex')),
      findsNothing,
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    // Pas de limite : on peut en exclure un deuxième, puis un troisième.
    final tortank = '${ids['Tortank']}|Tortank';
    await tester.tap(find.byKey(const ValueKey<String>('best-exclude-add')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey<String>('best-exclude-pick-$ronflex')),
      findsNothing,
    );
    await tester.tap(find.byKey(ValueKey<String>('best-exclude-pick-$tortank')));
    await tester.pumpAndSettle();
    expect(card(0), findsNothing);
    expect(find.byKey(const ValueKey<String>('best-exclude-add')), findsOneWidget);

    // Ne plus exclure Ronflex : il revient.
    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey<String>('best-excluded-$ronflex')),
        matching: find.byTooltip('Ne plus exclure'),
      ),
    );
    await tester.pumpAndSettle();
    expect(card(0), findsOneWidget);
    expect(
      find.descendant(of: card(0), matching: find.text('Ronflex')),
      findsOneWidget,
    );
  });

  testWidgets('Bilan : pires adversaires de l\'équipe, par ligue',
      (tester) async {
    tester.view.physicalSize = const Size(800, 5000);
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
    team.setSpecies(0, _repository.findByName('Tortank'));
    await tester.pumpWidget(
      MaterialApp(
        home: TeamBuilderScreen(team: team, collection: collection, meta: meta),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pires adversaires (top 50 Super)'), findsOneWidget);
    // Seul Ptéra (Plante) bat Tortank sans craindre l'Eau.
    final first = find.byKey(const ValueKey<String>('threat-0'));
    expect(
      find.descendant(of: first, matching: find.text('Ptéra')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: first, matching: find.text('1/1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: first, matching: find.text('Méta n° 2 · bat Tortank')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('threat-1')), findsNothing);

    // Simiabraz (Feu) bat Ptéra : plus personne ne bat les deux.
    team.setSpecies(1, _repository.findByName('Simiabraz'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('threat-0')), findsNothing);
    expect(
      find.text('Aucun adversaire du top 50 ne bat deux de tes Pokémon.'),
      findsOneWidget,
    );

    // Plus de choix de ligue dans la rubrique : celle du haut de la page.
    expect(
      find.byKey(const ValueKey<String>('threat-league-ultra')),
      findsNothing,
    );
    // Autre ligue : pas de méta Hyper dans ces données.
    await tester.tap(find.byKey(const ValueKey<String>('team-league-ultra')));
    await tester.pumpAndSettle();
    expect(find.text('Pires adversaires (top 50 Hyper)'), findsOneWidget);
    expect(find.text('Pas de méta pour cette ligue.'), findsOneWidget);
  });
}
