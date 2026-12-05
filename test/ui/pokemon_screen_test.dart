import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/collection.dart';
import 'package:ivhelper/core/league.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/roles.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';
import 'package:ivhelper/settings/settings_controller.dart';
import 'package:ivhelper/state/collection_controller.dart';
import 'package:ivhelper/state/meta_controller.dart';
import 'package:ivhelper/ui/move_line.dart';
import 'package:ivhelper/ui/pokemon_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_meta.dart';

Map<String, Object?> _s(
  int dex,
  String name,
  List<String> types, {
  int atk = 100,
  int def = 100,
  int sta = 100,
  List<String> fast = const <String>['EMBER'],
  List<String> charged = const <String>['FLAMETHROWER'],
  List<Map<String, Object?>>? evolutions,
  String? mega,
  Map<String, Object?> extra = const <String, Object?>{},
}) =>
    <String, Object?>{
      'dex': dex,
      'name': name,
      'atk': atk,
      'def': def,
      'sta': sta,
      'types': types,
      'fast': fast,
      'charged': charged,
      if (evolutions != null) 'evolutions': evolutions,
      if (mega != null) 'mega': mega,
      ...extra,
    };

final SpeciesRepository _repo = SpeciesRepository.fromJson(
  jsonEncode(<Object?>[
    _s(5, 'Reptincel', <String>['fire'], evolutions: <Map<String, Object?>>[
      <String, Object?>{'to': 'Dracaufeu', 'candy': 100, 'candyPurified': 90},
    ]),
    _s(6, 'Dracaufeu', <String>['fire', 'flying']),
    _s(6, 'Méga-Dracaufeu X', <String>['fire', 'dragon'],
        mega: 'Dracaufeu',
        extra: <String, Object?>{'megaEnergy': 200, 'megaEnergyNext': 40}),
    _s(52, 'Miaouss', <String>['normal'], evolutions: <Map<String, Object?>>[
      <String, Object?>{'to': 'Persian', 'candy': 50},
    ]),
    _s(52, "Miaouss d'Alola", <String>['dark'],
        evolutions: <Map<String, Object?>>[
          <String, Object?>{
            'to': "Persian d'Alola",
            'candy': 50,
            'item': 'Roche Royale',
          },
        ],
        extra: <String, Object?>{
          'sprite': 'pm52.fALOLA',
          'thirdMoveDust': 50000,
          'thirdMoveCandy': 50,
          'buddyDistance': 3.0,
        }),
    _s(53, 'Persian', <String>['normal']),
    _s(53, "Persian d'Alola", <String>['dark']),
    _s(
      663,
      'Flambusard',
      <String>['fire', 'flying'],
      atk: 176,
      def: 155,
      sta: 186,
      fast: <String>['EMBER', 'INCINERATE'],
      charged: <String>['FLAMETHROWER', 'BRAVE_BIRD'],
    ),
    _s(9, 'Tortank', <String>['water']),
    _s(
      76,
      'Grolem',
      <String>['rock'],
      atk: 211,
      def: 198,
      sta: 190,
      fast: <String>['ROCK_THROW'],
      charged: <String>['STONE_EDGE'],
    ),
  ]),
);

final MoveBook _moves = MoveBook(const <Move>[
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
    id: 'INCINERATE',
    nameFr: 'Calcination',
    type: PokeType.fire,
    isFast: true,
    power: 20,
    energyGain: 20,
    turns: 5,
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
    id: 'BRAVE_BIRD',
    nameFr: 'Rapace',
    type: PokeType.flying,
    isFast: false,
    power: 130,
    energy: 55,
  ),
  Move(
    id: 'ROCK_THROW',
    nameFr: 'Jet-Pierres',
    type: PokeType.rock,
    isFast: true,
    power: 8,
    energyGain: 5,
    turns: 2,
  ),
  Move(
    id: 'STONE_EDGE',
    nameFr: 'Lame de Roc',
    type: PokeType.rock,
    isFast: false,
    power: 100,
    energy: 55,
  ),
]);

Map<String, Object?> _other(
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
      'score': 90.0,
      'fast': <String, String>{'id': fast, 'name': fast, 'type': type},
      'charged': <Object?>[
        <String, String>{'id': charged, 'name': charged, 'type': type},
      ],
      'bestMatchups': <String>[],
      'worstMatchups': <String>[],
    };

Map<String, Object?> _entry(
  int rank,
  String fast,
  String charged, {
  bool shadow = false,
  List<num>? roles,
}) =>
    <String, Object?>{
      'rank': rank,
      'name': shadow ? 'Flambusard (Obscur)' : 'Flambusard',
      'species': 'Flambusard',
      'shadow': shadow,
      'types': <String>['fire', 'flying'],
      'score': 91.5,
      'fast': <String, String>{'id': fast, 'name': fast, 'type': 'fire'},
      'charged': <Object?>[
        <String, String>{'id': charged, 'name': charged, 'type': 'fire'},
      ],
      'bestMatchups': <String>['Tortank', 'Ronflex'],
      'worstMatchups': <String>['Altaria'],
      if (roles != null) 'roles': roles,
    };

final String _metaJson = jsonEncode(<String, Object?>{
  'updated': '2026-11-30',
  'source': 'PvPoke',
  'leagues': <String, Object?>{
    'great': <Object?>[
      _entry(
        3,
        'INCINERATE',
        'BRAVE_BIRD',
        roles: <num>[87.7, 86.6, 91, 94.6, 85.1, 94],
      ),
      _entry(7, 'INCINERATE', 'BRAVE_BIRD', shadow: true),
    ],
    'ultra': <Object?>[_entry(12, 'EMBER', 'FLAMETHROWER')],
    // Flambusard n'y est pas classé : matchs estimés.
    'master': <Object?>[
      _other(1, 'Grolem', 'rock', 'ROCK_THROW', 'STONE_EDGE'),
      _other(2, 'Tortank', 'water', 'EMBER', 'FLAMETHROWER'),
    ],
  },
  'cups': <Object?>[
    <String, Object?>{
      'key': 'laic2027gbl-1500',
      'title': 'Coupe LAIC 2027',
      'cp': 1500,
      'current': true,
      'rules': <String>['1\u00a0500 PC au plus'],
      'entries': <Object?>[_other(1, 'Tortank', 'water', 'EMBER', 'FLAMETHROWER')],
      'order': <String>['Tortank'],
    },
    <String, Object?>{
      'key': 'retro-1500',
      'title': 'Coupe Rétro',
      'cp': 1500,
      'current': false,
      'rules': <String>['1\u00a0500 PC au plus'],
      'entries': <Object?>[_other(1, 'Tortank', 'water', 'EMBER', 'FLAMETHROWER')],
      'order': <String>[
        'Tortank',
        'Flambusard',
        'Altaria',
        'Flambusard (Obscur)',
      ],
    },
    <String, Object?>{
      'key': 'premier-2500',
      'title': 'Coupe Premier',
      'cp': 2500,
      'current': false,
      'rules': <String>['2\u00a0500 PC au plus'],
      'entries': <Object?>[_entry(1, 'EMBER', 'FLAMETHROWER')],
      'order': <String>['Flambusard'],
    },
  ],
});

Future<(CollectionController, MetaController)> _setUp(
  WidgetTester tester,
) async {
  tester.view.physicalSize = const Size(900, 6000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = MemorySettingsStore();
  final collection = CollectionController(
    repository: _repo,
    moves: _moves,
    store: store,
  );
  final meta = MetaController(
    source: FakeMetaSource(local: _metaJson),
    store: store,
  );
  await tester.runAsync(meta.ensureLoaded);
  return (collection, meta);
}

Future<void> _pump(
  WidgetTester tester,
  String name,
  CollectionController collection,
  MetaController meta,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: PokemonScreen(
        species: _repo.findByName(name)!,
        repository: _repo,
        moves: _moves,
        meta: meta,
        collection: collection,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _in(String section, Finder f) => find.descendant(
      of: find.byKey(ValueKey<String>(section)),
      matching: f,
    );

void main() {
  testWidgets('en-tête : numéro, types, stats de base et autres coûts',
      (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, "Miaouss d'Alola", collection, meta);
    expect(find.text("Miaouss d'Alola"), findsWidgets);
    expect(_in('pokemon-header', find.text('N° 52')), findsOneWidget);
    for (final stat in <String>['atk', 'def', 'sta']) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey<String>('stat-$stat')),
          matching: find.text('100'),
        ),
        findsOneWidget,
      );
    }
    // PC max avec 15/15/15 (port Python : 825 au niveau 40, 933 au 50).
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('max-cp-40')),
        matching: find.text('825'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('max-cp-50')),
        matching: find.text('933'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('info-max-cp')), findsOneWidget);
    expect(
      _in(
        'pokemon-header',
        find.text('2ᵉ attaque chargée : 50 000 poussières et 50 bonbons'),
      ),
      findsOneWidget,
    );
    expect(
      _in('pokemon-header', find.text('Copain : 3 km par bonbon')),
      findsOneWidget,
    );
  });

  testWidgets('icône du jeu, normale puis shiny', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, "Miaouss d'Alola", collection, meta);
    String url() {
      final image = tester
          .widget<Image>(find.byKey(const ValueKey<String>('pokemon-sprite')))
          .image;
      final provider = image is ResizeImage ? image.imageProvider : image;
      return (provider as NetworkImage).url;
    }
    expect(url(), endsWith('/pm52.fALOLA.icon.png'));
    await tester.tap(find.byKey(const ValueKey<String>('sprite-shiny')));
    await tester.pumpAndSettle();
    expect(url(), endsWith('/pm52.fALOLA.s.icon.png'));
    await tester.tap(find.byKey(const ValueKey<String>('sprite-shiny')));
    await tester.pumpAndSettle();
    expect(url(), endsWith('/pm52.fALOLA.icon.png'));
  });

  testWidgets('sans icône : pas d\'image, pas de bouton shiny', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Tortank', collection, meta);
    expect(find.byKey(const ValueKey<String>('pokemon-sprite')), findsNothing);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey<String>('sprite-shiny')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('ligne évolutive de la forme régionale, avec ses coûts',
      (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, "Persian d'Alola", collection, meta);
    expect(
      _in('pokemon-evolutions', find.text("Miaouss d'Alola")),
      findsOneWidget,
    );
    expect(_in('pokemon-evolutions', find.text('Persian')), findsNothing);
    expect(_in('pokemon-evolutions', find.text('50 bonbons')), findsOneWidget);
    expect(
      _in('pokemon-evolutions', find.text('Roche Royale')),
      findsOneWidget,
    );
    // Un appui ouvre la fiche de l'autre stade.
    await tester.tap(
      find.byKey(const ValueKey<String>("evo-Miaouss d'Alola")),
    );
    await tester.pumpAndSettle();
    expect(find.text('N° 52'), findsOneWidget);
    expect(
      _in('pokemon-header', find.text('Copain : 3 km par bonbon')),
      findsOneWidget,
    );
  });

  testWidgets('méga dans la ligne, avec l\'énergie', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Dracaufeu', collection, meta);
    expect(_in('pokemon-evolutions', find.text('Reptincel')), findsOneWidget);
    expect(
      _in('pokemon-evolutions', find.text('Méga-Dracaufeu X')),
      findsOneWidget,
    );
    expect(
      _in(
        'pokemon-evolutions',
        find.text('200 énergie méga (ensuite 40)'),
      ),
      findsOneWidget,
    );
    expect(
      _in('pokemon-evolutions', find.text('Purifié : 90 bonbons')),
      findsOneWidget,
    );
  });

  testWidgets('sans évolution', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Tortank', collection, meta);
    expect(
      _in('pokemon-evolutions', find.text('N\'évolue pas.')),
      findsOneWidget,
    );
  });

  testWidgets('ligues : meilleurs IV, PC et rang méta', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    final great = find.byKey(const ValueKey<String>('league-great'));
    // Vérifié par un port Python : 0/13/15 au niveau 26 en Super.
    expect(
      find.descendant(of: great, matching: find.textContaining('0/13/15')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: great, matching: find.textContaining('niv. 26')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: great,
        matching: find.textContaining('Méta n° 3 · obscur n° 7'),
      ),
      findsOneWidget,
    );
    final ultra = find.byKey(const ValueKey<String>('league-ultra'));
    expect(
      find.descendant(of: ultra, matching: find.textContaining('15/15/15')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ultra, matching: find.textContaining('Méta n° 12')),
      findsOneWidget,
    );
    final master = find.byKey(const ValueKey<String>('league-master'));
    expect(
      find.descendant(of: master, matching: find.textContaining('Non classé')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('league-little')), findsOneWidget);
  });

  testWidgets('ligues : rang dans tout le classement, Mini comprise',
      (tester) async {
    tester.view.physicalSize = const Size(900, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemorySettingsStore();
    final meta = MetaController(
      source: FakeMetaSource(
        local: jsonEncode(<String, Object?>{
          'updated': '2026-11-30',
          'source': 'PvPoke',
          'leagues': <String, Object?>{'great': <Object?>[]},
          'order': <String, Object?>{
            'great': <String>[
              'Melmetal',
              'Azumarill',
              'Flambusard (Obscur)',
              'Flambusard',
              'Ronflex',
            ],
            'ultra': <String>['Ronflex'],
            'master': <String>['Ronflex', 'Flambusard'],
            'little': <String>['Venalgue', 'Flambusard'],
          },
        }),
      ),
      store: store,
    );
    await tester.runAsync(meta.ensureLoaded);
    await _pump(
      tester,
      'Flambusard',
      CollectionController(repository: _repo, moves: _moves, store: store),
      meta,
    );
    Finder card(String key) => find.byKey(ValueKey<String>('league-$key'));
    expect(
      find.descendant(
        of: card('great'),
        matching: find.text('Méta n° 4 sur 5 · obscur n° 3'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card('ultra'), matching: find.text('Non classé')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card('master'), matching: find.text('Méta n° 2 sur 2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card('little'), matching: find.text('Méta n° 2 sur 2')),
      findsOneWidget,
    );
  });

  testWidgets('attaques : toutes, celles de la méta en gras', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    bool bold(String id) => tester
        .widgetList<MoveLine>(find.byType(MoveLine))
        .firstWhere((m) => m.move.id == id)
        .bold;
    expect(find.byType(MoveLine), findsNWidgets(4));
    // Ligue par défaut : la première où il est classé (Super).
    expect(bold('INCINERATE'), isTrue);
    expect(bold('BRAVE_BIRD'), isTrue);
    expect(bold('EMBER'), isFalse);
    await tester.tap(find.byKey(const ValueKey<String>('moves-league-ultra')));
    await tester.pumpAndSettle();
    expect(bold('EMBER'), isTrue);
    expect(bold('FLAMETHROWER'), isTrue);
    expect(bold('INCINERATE'), isFalse);
  });

  testWidgets('attaques : pas de cadre, compteurs de chaque immédiate dans '
      'le détail d\'une chargée', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    String text(String key) =>
        tester.widget<Text>(find.byKey(ValueKey<String>(key))).data!;
    // Ni éclair, ni compteur sous les chargées, ni cadre (rien à choisir,
    // retiré à la demande de Pickles).
    expect(find.byKey(const ValueKey<String>('fast-pick-EMBER')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('energy-count-FLAMETHROWER')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('fast-framed-INCINERATE')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('energy-fast')), findsNothing);
    expect(find.textContaining('Encadrée'), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey<String>('move-EMBER'))).dx,
      tester.getTopLeft(find.byKey(const ValueKey<String>('move-INCINERATE'))).dx,
    );
    await tester.tap(find.byKey(const ValueKey<String>('move-FLAMETHROWER')));
    await tester.pumpAndSettle();
    // Une ligne par immédiate, celle de la méta d'abord.
    expect(text('move-counts-INCINERATE'), '3 · 3 · 3');
    expect(text('move-counts-EMBER'), '10 · 9 · 9');
    expect(
      tester.getTopLeft(find.byKey(const ValueKey<String>('move-counts-INCINERATE'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey<String>('move-counts-EMBER'))).dy,
      ),
    );
    expect(find.byKey(const ValueKey<String>('info-energy-count')),
        findsOneWidget);
  });

  testWidgets('compteurs : l\'immédiate de la méta, sinon la meilleure, en '
      'tête du détail', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    Future<double> top(String fast) async {
      final y = tester
          .getTopLeft(find.byKey(ValueKey<String>('move-counts-$fast')))
          .dy;
      return y;
    }

    Future<void> openDetail() async {
      final line = find.byKey(const ValueKey<String>('move-FLAMETHROWER'));
      await tester.ensureVisible(line);
      await tester.tap(line);
      await tester.pumpAndSettle();
    }

    Future<void> closeDetail() async {
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }

    // Pas classé en Master : l'immédiate qui rapporte le plus par tour,
    // Calcination ((20 × 1,2 + 20) / 5 contre (7 × 1,2 + 6) / 2).
    await tester.tap(find.byKey(const ValueKey<String>('moves-league-master')));
    await tester.pumpAndSettle();
    await openDetail();
    expect(await top('INCINERATE'), lessThan(await top('EMBER')));
    await closeDetail();
    // En Hyper, la méta conseille Flammèche.
    final ultra = find.byKey(const ValueKey<String>('moves-league-ultra'));
    await tester.ensureVisible(ultra);
    await tester.tap(ultra);
    await tester.pumpAndSettle();
    await openDetail();
    expect(await top('EMBER'), lessThan(await top('INCINERATE')));
    await closeDetail();
  });

  testWidgets('rôle : explication en fenêtre au toucher', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    final row = find.byKey(const ValueKey<String>('role-row-switch'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('role-info')), findsOneWidget);
    expect(find.text(PokemonRole.switcher.explanation), findsOneWidget);
    expect(find.text('Note PvPoke en Super : 91'), findsOneWidget);
  });

  testWidgets('rôles de la ligue choisie, les deux meilleurs en avant',
      (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    expect(find.byKey(const ValueKey<String>('pokemon-roles')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('role-score-lead')))
          .data,
      '87,7',
    );
    expect(find.byKey(const ValueKey<String>('role-best-charger')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('role-best-consistency')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('role-best-lead')), findsNothing);
    // Ligue où il n'est pas classé : pas de rôles.
    await tester.tap(find.byKey(const ValueKey<String>('moves-league-master')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('roles-none')), findsOneWidget);
  });

  testWidgets('attaques : catégories, et détail au toucher', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    expect(
      find.byKey(const ValueKey<String>('move-tags-FLAMETHROWER')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('move-FLAMETHROWER')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('move-detail')), findsOneWidget);
  });

  testWidgets('défense et matchs, en jaune ceux que je possède',
      (tester) async {
    final (collection, meta) = await _setUp(tester);
    collection.add(
      _repo.findByName('Tortank')!,
      const Iv(1, 2, 3),
      50,
      const SaveOptions(league: League.great),
    );
    await _pump(tester, 'Flambusard', collection, meta);
    expect(find.byKey(const ValueKey<String>('defense')), findsOneWidget);
    // Feu/Vol : ×2,56 contre Roche.
    expect(find.byKey(const ValueKey<String>('def-×2,56')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('match-owned-Tortank')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('match-Ronflex')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('match-Altaria')), findsOneWidget);
    // En Master, pas classé : matchs estimés par le duel contre le top 50
    // (Grolem, Roche ×2,56 sur Feu/Vol, le bat ; il bat Tortank).
    await tester.tap(find.byKey(const ValueKey<String>('moves-league-master')));
    await tester.pumpAndSettle();
    expect(
      _in(
        'pokemon-matchups',
        find.textContaining('Pas classé en Master : matchs estimés'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('match-Grolem')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('match-owned-Tortank')),
      findsOneWidget,
    );
    final loses = find.byKey(const ValueKey<String>('matchups-loses'));
    expect(
      find.descendant(
        of: loses,
        matching: find.byKey(const ValueKey<String>('match-Grolem')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('matchups-beats')),
        matching: find.byKey(const ValueKey<String>('match-owned-Tortank')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('dans ta collection', (tester) async {
    final (collection, meta) = await _setUp(tester);
    await _pump(tester, 'Flambusard', collection, meta);
    expect(
      _in('pokemon-collection', find.text('Aucun dans ta collection.')),
      findsOneWidget,
    );
    collection.add(
      _repo.findByName('Flambusard')!,
      const Iv(0, 13, 15),
      50,
      const SaveOptions(league: League.great),
    );
    await tester.pumpAndSettle();
    expect(
      _in('pokemon-collection', find.textContaining('Super · rang 1')),
      findsOneWidget,
    );
  });
}
