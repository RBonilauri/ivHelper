import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/league.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/roles.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';

import '../support/fake_meta.dart';

void main() {
  final data = MetaSnapshot.fromJson(fakeMetaJson(withAltaria: true));
  final great = data.leagues[MetaLeague.great]!;

  List<String> names(List<MetaEntry> entries) =>
      <String>[for (final e in entries) e.name];

  test('sans filtre, toute la ligue', () {
    expect(names(filterMeta(great)), <String>['Flambusard', 'Altaria']);
  });

  test('type du Pokémon : un des types choisis suffit', () {
    expect(names(filterMeta(great, types: {PokeType.dragon})), ['Altaria']);
    expect(names(filterMeta(great, types: {PokeType.fire})), ['Flambusard']);
    expect(
      names(filterMeta(great, types: {PokeType.fire, PokeType.dragon})),
      ['Flambusard', 'Altaria'],
    );
  });

  test("type d'attaque : immédiate ou chargée recommandée", () {
    expect(names(filterMeta(great, moveTypes: {PokeType.fairy})), ['Altaria']);
    expect(
      names(filterMeta(great, moveTypes: {PokeType.flying})),
      ['Flambusard'],
    );
    expect(filterMeta(great, moveTypes: {PokeType.water}), isEmpty);
  });

  test('nom, types et possession se combinent', () {
    expect(names(filterMeta(great, query: 'ALTA')), ['Altaria']);
    expect(
      filterMeta(great, query: 'flamb', types: {PokeType.dragon}),
      isEmpty,
    );
    expect(
      names(filterMeta(great, keep: (e) => e.name == 'Flambusard')),
      ['Flambusard'],
    );
  });

  test('rôle : parmi les deux meilleurs, un des rôles choisis suffit', () {
    final withRoles = MetaSnapshot.fromJson(fakeMetaJson(
      withAltaria: true,
      roles: <num>[87.7, 86.6, 91, 94.6, 85.1, 94],
      altariaRoles: <num>[92, 80, 95, 70, 75, 90],
    )).leagues[MetaLeague.great]!;
    expect(
      names(filterMeta(withRoles, roles: {PokemonRole.charger})),
      ['Flambusard'],
    );
    expect(
      names(filterMeta(withRoles, roles: {PokemonRole.lead})),
      ['Altaria'],
    );
    expect(
      names(filterMeta(
        withRoles,
        roles: {PokemonRole.charger, PokemonRole.switcher},
      )),
      ['Flambusard', 'Altaria'],
    );
    expect(filterMeta(withRoles, roles: {PokemonRole.closer}), isEmpty);
    // Sans notes de rôle : rien ne passe.
    expect(filterMeta(great, roles: {PokemonRole.charger}), isEmpty);
  });

  test('la fiche méta d\'une espèce dans une ligue', () {
    expect(data.entryFor('Altaria', MetaLeague.great)?.rank, 2);
    expect(data.entryFor('Altaria', MetaLeague.ultra), isNull);
    // Pas de forme obscure classée : la forme normale.
    expect(
      data.entryFor('Flambusard', MetaLeague.great, shadow: true)?.name,
      'Flambusard',
    );
  });

  test('ligue méta depuis la clé de ligue', () {
    expect(MetaLeague.fromKey('ultra'), MetaLeague.ultra);
    expect(MetaLeague.fromKey('little'), isNull);
  });

  group('ligues méga', () {
    test('Super, Hyper et Master méga, avec leur limite de PC', () {
      expect(MetaLeague.megaMaster.key, 'megaMaster');
      expect(MetaLeague.megaMaster.label, 'Master méga');
      expect(MetaLeague.megaGreat.label, 'Super méga');
      expect(MetaLeague.megaUltra.cap, '2500');
      expect(MetaLeague.megaMaster.league, League.master);
      expect(MetaLeague.megaGreat.league, League.great);
      expect(MetaLeague.great.league, League.great);
      expect(MetaLeague.megaMaster.isMega, isTrue);
      expect(MetaLeague.master.isMega, isFalse);
      expect(MetaLeague.great.mega, MetaLeague.megaGreat);
      expect(MetaLeague.megaGreat.mega, MetaLeague.megaGreat);
      expect(MetaLeague.megaUltra.base, MetaLeague.ultra);
      expect(MetaLeague.ultra.base, MetaLeague.ultra);
      expect(MetaLeague.bases, <MetaLeague>[
        MetaLeague.great,
        MetaLeague.ultra,
        MetaLeague.master,
      ]);
      expect(MetaLeague.fromKey('megaMaster'), MetaLeague.megaMaster);
    });

    test('classement lu, attaques trouvées pour une méga', () {
      final mega = MetaSnapshot.fromJson(
        fakeMetaJson(
          megaMaster: <Object?>[
            fakeMetaEntry(
              name: 'Méga-Dracaufeu X',
              species: 'Méga-Dracaufeu X',
              types: const <String>['fire', 'dragon'],
            ),
          ],
        ),
      );
      expect(mega.leagues[MetaLeague.megaMaster]!.single.name, 'Méga-Dracaufeu X');
      expect(mega.leagues[MetaLeague.megaGreat], isEmpty);
      expect(mega.entryFor('Méga-Dracaufeu X', MetaLeague.megaMaster)?.rank, 1);
      // Une méga n'est classée que dans les ligues méga.
      expect(
        mega.movesetForAnyLeague('Méga-Dracaufeu X', 'great'),
        <String>['INCINERATE', 'BRAVE_BIRD'],
      );
      // Ancienne méta sans ligues méga : listes vides.
      expect(data.leagues[MetaLeague.megaMaster], isEmpty);
    });
  });

  group('ligne méga de la pastille', () {
    const x = Species(
      dex: 6,
      nameFr: 'Méga-Dracaufeu X',
      base: BaseStats(273, 213, 186),
      megaOf: 'Dracaufeu',
    );
    const y = Species(
      dex: 6,
      nameFr: 'Méga-Dracaufeu Y',
      base: BaseStats(319, 212, 186),
      megaOf: 'Dracaufeu',
    );
    final mega = MetaSnapshot.fromJson(
      fakeMetaJson(
        megaMaster: <Object?>[
          fakeMetaEntry(rank: 1, name: 'Méga-Dracaufeu Y', species: 'Méga-Dracaufeu Y'),
        ],
      ),
    );
    test('rang de chaque méga dans la ligue méga de même limite', () {
      expect(
        megaLine(mega, const <Species>[x, y], League.master),
        'Master méga : Méga-Dracaufeu X hors top · Méga-Dracaufeu Y n° 1',
      );
      expect(
        megaLine(mega, const <Species>[x, y], League.great),
        'Super méga : Méga-Dracaufeu X hors top · Méga-Dracaufeu Y hors top',
      );
    });
    test('rien sans méga, sans méta, ou en ligue Mini', () {
      expect(megaLine(mega, const <Species>[], League.master), isNull);
      expect(megaLine(null, const <Species>[x], League.master), isNull);
      expect(megaLine(mega, const <Species>[x], League.little), isNull);
    });
  });

  group('classement complet', () {
    final full = MetaSnapshot.fromJson(
      jsonEncode(<String, Object?>{
        'updated': '2026-11-30',
        'leagues': <String, Object?>{'great': <Object?>[]},
        'order': <String, Object?>{
          'great': <String>['Melmetal', 'Azumarill', 'Azumarill (Obscur)'],
          'little': <String>['Venalgue'],
        },
      }),
    );

    test('rang dans tout le classement, Mini comprise', () {
      expect(full.order['great'], hasLength(3));
      expect(full.fullRankOf('Azumarill', 'great'), 2);
      expect(full.fullRankOf('Azumarill (Obscur)', 'great'), 3);
      expect(full.fullRankOf('Venalgue', 'little'), 1);
      expect(full.fullRankOf('Mew', 'great'), isNull);
      expect(full.rankedCount('great'), 3);
      expect(full.rankedCount('little'), 1);
      expect(full.rankedCount('ultra'), isNull);
    });

    test('sans classement complet (ancienne méta) : rang du top', () {
      expect(data.order, isEmpty);
      final first = data.leagues[MetaLeague.great]!.first;
      expect(data.fullRankOf(first.name, 'great'), first.rank);
      expect(data.rankedCount('great'), isNull);
      expect(data.fullRankOf(first.name, 'little'), isNull);
    });
  });

  test('rôles PvPoke lus si présents (six notes)', () {
    final withRoles = MetaSnapshot.fromJson(
      fakeMetaJson(
        withAltaria: true,
        roles: <num>[87.7, 86.6, 91, 94.6, 85.1, 94],
      ),
    );
    final entries = withRoles.leagues[MetaLeague.great]!;
    expect(entries[0].roles!.of(PokemonRole.charger), 94.6);
    expect(entries[0].roles!.of(PokemonRole.lead), 87.7);
    expect(entries[1].roles, isNull);
  });

  group('coupes', () {
    final withCups = MetaSnapshot.fromJson(
      fakeMetaJson(
        cups: <Object?>[
          fakeCup(
            key: 'laic2027gbl-1500',
            title: 'Coupe LAIC 2027',
            current: true,
            entries: <Map<String, Object?>>[
              fakeMetaEntry(name: 'Altaria', species: 'Altaria'),
            ],
          ),
          fakeCup(
            key: 'retro-1500',
            title: 'Coupe Rétro',
            rules: <String>['1\u00a0500 PC au plus', 'Types exclus : Fée'],
            entries: <Map<String, Object?>>[
              fakeMetaEntry(name: 'Ronflex', species: 'Ronflex'),
              fakeMetaEntry(rank: 2),
            ],
            order: <String>[
              'Ronflex',
              'Flambusard',
              'Tortank',
              'Flambusard (Obscur)',
            ],
          ),
          fakeCup(
            key: 'premier-10000',
            title: 'Coupe Premier',
            cp: 10000,
            entries: <Map<String, Object?>>[fakeMetaEntry()],
          ),
          fakeCup(
            key: 'premier-500',
            title: 'Coupe Premier',
            cp: 500,
            entries: <Map<String, Object?>>[fakeMetaEntry()],
          ),
        ],
      ),
    );

    test('lues dans l\'ordre, celle du moment en tête', () {
      expect(
        <String>[for (final c in withCups.cups) c.key],
        <String>[
          'laic2027gbl-1500',
          'retro-1500',
          'premier-10000',
          'premier-500',
        ],
      );
      final retro = withCups.cups[1];
      expect(withCups.cups.first.current, isTrue);
      expect(retro.current, isFalse);
      expect(retro.title, 'Coupe Rétro');
      expect(retro.rules, <String>['1\u00a0500 PC au plus', 'Types exclus : Fée']);
      expect(<String>[for (final e in retro.entries) e.name],
          <String>['Ronflex', 'Flambusard']);
      expect(retro.entries[1].fast.id, 'INCINERATE');
    });

    test('ligue de même limite et rang dans tout le classement', () {
      final retro = withCups.cups[1];
      expect(retro.league, MetaLeague.great);
      expect(retro.leagueLabel, 'Super');
      expect(withCups.cups[2].league, MetaLeague.master);
      expect(withCups.cups[2].leagueLabel, 'Master');
      expect(withCups.cups[3].league, isNull);
      expect(withCups.cups[3].leagueLabel, 'Mini');
      expect(retro.rankOf('Flambusard'), 2);
      expect(retro.rankOf('Flambusard (Obscur)'), 4);
      expect(retro.rankOf('Altaria'), isNull);
      expect(retro.order.length, 4);
    });

    test('une entrée par coupe, ses ligues par limite croissante', () {
      expect(withCups.cups[2].name, 'premier');
      expect(withCups.cups[0].name, 'laic2027gbl');
      final groups = groupCups(withCups.cups);
      expect(
        <List<String>>[
          for (final g in groups) <String>[for (final c in g) c.key],
        ],
        <List<String>>[
          <String>['laic2027gbl-1500'],
          <String>['retro-1500'],
          <String>['premier-500', 'premier-10000'],
        ],
      );
      expect(groupCups(const <MetaCup>[]), isEmpty);
    });

    test('ancienne méta : pas de coupe', () {
      expect(data.cups, isEmpty);
    });
  });
}
