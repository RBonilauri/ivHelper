import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/species_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SpeciesRepository repo;

  setUpAll(() async {
    repo = await SpeciesRepository.load();
  });

  test('findByName trouve Flambusard avec ses stats de base', () {
    final s = repo.findByName('Flambusard');
    expect(s, isNotNull);
    expect(s!.dex, 663);
    expect(s.base.atk, 176);
    expect(s.base.def, 155);
    expect(s.base.sta, 186);
  });

  test('findByName ignore la casse et les accents', () {
    expect(repo.findByName('FLAMBUSARD')?.dex, 663);
    expect(repo.findByName('lepidonille')?.dex, 664);
  });

  test('findByName corrige une faute de lecture', () {
    expect(repo.findByName('Flambusrad')?.dex, 663);
  });

  test('findByName renvoie null pour un nom inconnu', () {
    expect(repo.findByName('Zorglub'), isNull);
  });

  test('suggest propose Flambusard pour Flamb', () {
    final names = repo.suggest('Flamb').map((s) => s.nameFr);
    expect(names, contains('Flambusard'));
  });

  test('findByDex renvoie l\'espèce de base ou null', () {
    expect(repo.findByDex(663)?.nameFr, 'Flambusard');
    expect(repo.findByDex(99999), isNull);
  });

  test('lookup accepte un numéro ou un nom', () {
    expect(repo.lookup('663')?.nameFr, 'Flambusard');
    expect(repo.lookup(' 663 ')?.nameFr, 'Flambusard');
    expect(repo.lookup('flambusard')?.dex, 663);
    expect(repo.lookup(''), isNull);
  });

  test('la forme d\'Alola de Raichu a ses propres stats', () {
    final base = repo.findByName('Raichu');
    final alola = repo.findByName('Raichu d\'Alola');
    expect(base, isNotNull);
    expect(alola, isNotNull);
    expect(alola!.dex, 26);
    expect(alola.base.atk, isNot(base!.base.atk));
  });

  test('le fichier couvre plus de mille espèces', () {
    expect(repo.all.length, greaterThan(1000));
  });

  test('Flambusard est Feu/Vol avec Calcination et Rapace', () async {
    final s = repo.findByName('Flambusard')!;
    expect(s.types, <PokeType>[PokeType.fire, PokeType.flying]);
    expect(s.fastMoves, contains('INCINERATE'));
    expect(s.chargedMoves, contains('BRAVE_BIRD'));
    final moves = await MoveBook.load();
    final incinerate = moves['INCINERATE']!;
    expect(incinerate.nameFr, 'Calcination');
    expect(incinerate.type, PokeType.fire);
    expect(incinerate.isFast, isTrue);
    expect(moves['BRAVE_BIRD']!.isFast, isFalse);
  });

  test('chaque espèce a au moins un type et des attaques connues', () async {
    final moves = await MoveBook.load();
    for (final s in repo.all) {
      expect(s.types, isNotEmpty, reason: s.nameFr);
      expect(moves.resolve(s.fastMoves).every((m) => m.isFast), isTrue);
      expect(
        moves.resolve(s.chargedMoves).every((m) => !m.isFast),
        isTrue,
        reason: s.nameFr,
      );
    }
  });

  group('méga-évolutions', () {
    final megas = SpeciesRepository.fromJson(jsonEncode(<Object>[
      <String, Object>{
        'dex': 4, 'name': 'Salamèche', 'atk': 116, 'def': 93, 'sta': 118,
        'types': <String>['fire'], 'family': 'FAMILY_CHARMANDER', 'stage': 0,
      },
      <String, Object>{
        'dex': 6, 'name': 'Dracaufeu', 'atk': 223, 'def': 173, 'sta': 186,
        'types': <String>['fire', 'flying'], 'family': 'FAMILY_CHARMANDER',
        'stage': 2,
      },
      <String, Object>{
        'dex': 6, 'name': 'Méga-Dracaufeu X', 'atk': 273, 'def': 213,
        'sta': 186, 'types': <String>['fire', 'dragon'],
        'family': 'FAMILY_CHARMANDER', 'stage': 2, 'mega': 'Dracaufeu',
      },
      <String, Object>{
        'dex': 6, 'name': 'Méga-Dracaufeu Y', 'atk': 319, 'def': 212,
        'sta': 186, 'types': <String>['fire', 'flying'],
        'family': 'FAMILY_CHARMANDER', 'stage': 2, 'mega': 'Dracaufeu',
      },
    ]));

    test('rattachées à leur espèce de base', () {
      final x = megas.findByName('Méga-Dracaufeu X')!;
      final base = megas.findByName('Dracaufeu')!;
      expect(x.megaOf, 'Dracaufeu');
      expect(x.isMega, isTrue);
      expect(base.isMega, isFalse);
      expect(
        megas.megasOf(base).map((s) => s.nameFr),
        <String>['Méga-Dracaufeu X', 'Méga-Dracaufeu Y'],
      );
      expect(megas.megasOf(x), isEmpty);
      expect(megas.baseOf(x), same(base));
      expect(megas.baseOf(base), same(base));
      // Le numéro du Pokédex désigne la forme de base.
      expect(megas.findByDex(6), same(base));
    });

    test('hors des familles d\'évolution (pastille, chaînes de recherche)', () {
      final names = <String>['Salamèche', 'Dracaufeu'];
      expect(
        megas.familyOf(megas.findByName('Dracaufeu')!).map((s) => s.nameFr),
        names,
      );
      expect(
        megas.familyOf(megas.findByName('Méga-Dracaufeu Y')!).map((s) => s.nameFr),
        names,
      );
    });

    test('les vraies données ont les méga et primo-résurgences', () {
      expect(repo.findByName('Méga-Léviator')?.megaOf, 'Léviator');
      expect(repo.findByName('Primo-Kyogre')?.megaOf, 'Kyogre');
      expect(repo.megasOf(repo.findByName('Dracaufeu')!), hasLength(2));
      // Super-méga : l'attaque « + » fait partie de ses chargées.
      expect(
        repo.findByName('Méga-Sepiatroce')!.chargedMoves,
        contains('PSYBEAM_PLUS'),
      );
    });
  });
}
