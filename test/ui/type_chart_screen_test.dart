import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/settings/settings_controller.dart';
import 'package:ivhelper/state/meta_controller.dart';
import 'package:ivhelper/ui/app_theme.dart';
import 'package:ivhelper/ui/type_chart_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_meta.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: buildTheme(Brightness.light), home: const TypeChartScreen()),
  );
}

Finder _in(String group, PokeType type) => find.descendant(
      of: find.byKey(ValueKey<String>(group)),
      matching: find.byKey(ValueKey<String>('badge-${type.id}')),
    );

Future<void> _pick(WidgetTester tester, PokeType type) async {
  await tester.tap(find.byKey(ValueKey<String>('type-pick-${type.id}')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('les 18 types tiennent sur une grille compacte en haut',
      (tester) async {
    await _pump(tester);
    for (final t in PokeType.values) {
      expect(find.byKey(ValueKey<String>('type-pick-${t.id}')), findsOneWidget);
    }
    // Cinq par ligne : quatre lignes (5, 5, 5, 3).
    final tops = <double>{
      for (final t in PokeType.values)
        tester.getTopLeft(find.byKey(ValueKey<String>('type-pick-${t.id}'))).dy,
    };
    expect(tops, hasLength(4));
    expect(find.text('Touche un type, ou deux pour un double type.'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('info-type-chart')),
      findsOneWidget,
    );
  });

  testWidgets('un type : sa défense et son attaque, immunités à part',
      (tester) async {
    await _pump(tester);
    await _pick(tester, PokeType.normal);
    expect(_in('def-×1,6', PokeType.fighting), findsOneWidget);
    expect(_in('def-×0,39', PokeType.ghost), findsOneWidget);
    expect(_in('atk-normal-×0,625', PokeType.rock), findsOneWidget);
    expect(_in('atk-normal-×0,625', PokeType.steel), findsOneWidget);
    expect(_in('atk-normal-×0,39', PokeType.ghost), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('atk-normal-×1,6')), findsNothing);
  });

  testWidgets('deux types : la défense cumule les multiplicateurs',
      (tester) async {
    await _pump(tester);
    await _pick(tester, PokeType.water);
    await _pick(tester, PokeType.ground);
    expect(find.text('Eau / Sol en défense'), findsOneWidget);
    expect(_in('def-×2,56', PokeType.grass), findsOneWidget);
    expect(_in('def-×0,625', PokeType.electric), findsOneWidget);
    // Une section d'attaque par type choisi.
    expect(find.byKey(const ValueKey<String>('atk-water')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('atk-ground')), findsOneWidget);
  });

  testWidgets('toucher un type choisi le retire ; un troisième remplace le second',
      (tester) async {
    await _pump(tester);
    await _pick(tester, PokeType.water);
    await _pick(tester, PokeType.ground);
    await _pick(tester, PokeType.fire);
    expect(find.text('Eau / Feu en défense'), findsOneWidget);
    await _pick(tester, PokeType.water);
    expect(find.text('Feu en défense'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('atk-water')), findsNothing);
  });

  testWidgets('les 5 meilleurs du type en PvP, ligue au choix', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, Object?> sp(int dex, String name, List<String> types) =>
        <String, Object?>{
          'dex': dex,
          'name': name,
          'atk': 100,
          'def': 100,
          'sta': 100,
          'types': types,
          'fast': <String>[],
          'charged': <String>[],
        };
    final repo = SpeciesRepository.fromJson(
      jsonEncode(<Object?>[
        sp(195, 'Maraiste', <String>['water', 'ground']),
        sp(9, 'Tortank', <String>['water']),
        sp(423, 'Tritosor', <String>['ground', 'water']),
        sp(38, 'Feunard', <String>['fire']),
      ]),
    );
    final meta = MetaController(
      source: FakeMetaSource(
        local: jsonEncode(<String, Object?>{
          'updated': '2026-11-30',
          'source': 'PvPoke',
          'leagues': <String, Object?>{},
          'order': <String, Object?>{
            'great': <String>['Feunard', 'Maraiste (Obscur)', 'Tortank', 'Tritosor'],
            'ultra': <String>['Tortank', 'Maraiste'],
          },
        }),
      ),
      store: MemorySettingsStore(),
    );
    await tester.runAsync(meta.ensureLoaded);
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: TypeChartScreen(
          meta: meta,
          repository: repo,
          onOpen: (context, species) => opened.add(species.nameFr),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('type-leaders')), findsNothing);

    await _pick(tester, PokeType.water);
    Finder row(int i) => find.byKey(ValueKey<String>('leader-$i'));
    Finder inRow(int i, String text) =>
        find.descendant(of: row(i), matching: find.text(text));
    expect(find.text('Meilleurs Eau en PvP'), findsOneWidget);
    expect(inRow(0, 'Maraiste (Obscur)'), findsOneWidget);
    expect(inRow(0, 'n° 2'), findsOneWidget);
    expect(inRow(1, 'Tortank'), findsOneWidget);
    expect(inRow(2, 'Tritosor'), findsOneWidget);
    expect(row(3), findsNothing);

    // Hyper : autre classement.
    await tester.tap(find.byKey(const ValueKey<String>('leaders-league-ultra')));
    await tester.pumpAndSettle();
    expect(inRow(0, 'Tortank'), findsOneWidget);
    expect(inRow(1, 'Maraiste'), findsOneWidget);

    // Double type Eau / Sol, quel que soit l'ordre des types.
    await _pick(tester, PokeType.ground);
    expect(find.text('Meilleurs Eau / Sol en PvP'), findsOneWidget);
    expect(inRow(0, 'Maraiste'), findsOneWidget);
    expect(row(1), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('leaders-league-great')));
    await tester.pumpAndSettle();
    expect(inRow(0, 'Maraiste (Obscur)'), findsOneWidget);
    expect(inRow(1, 'Tritosor'), findsOneWidget);

    // Un appui ouvre la fiche Pokémon.
    await tester.tap(row(1));
    await tester.pumpAndSettle();
    expect(opened, <String>['Tritosor']);

    // Aucun Pokémon de ce double type classé.
    await _pick(tester, PokeType.fire);
    expect(
      find.text('Aucun Pokémon Eau / Feu classé en Super.'),
      findsOneWidget,
    );
  });
}
