import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/meta.dart';
import 'package:ivhelper/core/species_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la méta incluse couvre Super, Hyper et Master, rangs sans trou',
      () async {
    final data = MetaSnapshot.fromJson(
      await rootBundle.loadString('assets/meta.json'),
    );
    for (final league in MetaLeague.values) {
      final entries = data.leagues[league]!;
      expect(entries, isNotEmpty, reason: league.label);
      // Les 300 premiers de PvPoke (bien plus de 100 dans chaque ligue).
      expect(entries.length, greaterThan(100), reason: league.label);
      expect(entries.length, lessThanOrEqualTo(300));
      expect(
        entries.map((e) => e.rank),
        List<int>.generate(entries.length, (i) => i + 1),
      );
    }
  });

  test('classement complet de chaque ligue et de la Mini, top en tête',
      () async {
    final data = MetaSnapshot.fromJson(
      await rootBundle.loadString('assets/meta.json'),
    );
    for (final league in MetaLeague.values) {
      final entries = data.leagues[league]!;
      final order = data.order[league.key]!;
      expect(order.length, greaterThanOrEqualTo(entries.length));
      expect(
        order.take(entries.length).toList(),
        <String>[for (final e in entries) e.name],
        reason: league.label,
      );
    }
    expect(data.order['little'], isNotEmpty);
    expect(data.fullRankOf(data.order['little']!.first, 'little'), 1);
  });

  test('chaque espèce citée par la méta existe dans species.json', () async {
    final data = MetaSnapshot.fromJson(
      await rootBundle.loadString('assets/meta.json'),
    );
    final repo = await SpeciesRepository.load();
    final names = <String>{for (final s in repo.all) s.nameFr};
    for (final entries in data.leagues.values) {
      for (final e in entries) {
        final species = e.species;
        if (species != null) expect(names, contains(species), reason: e.name);
      }
    }
  });

  test('coupes : celles du moment en tête, classement et règles', () async {
    final data = MetaSnapshot.fromJson(
      await rootBundle.loadString('assets/meta.json'),
    );
    final keys = <String>{};
    var pastCurrent = false;
    for (final cup in data.cups) {
      expect(keys.add(cup.key), isTrue, reason: cup.key);
      // Pas de coupe du moment après une autre.
      if (!cup.current) pastCurrent = true;
      if (cup.current) expect(pastCurrent, isFalse, reason: cup.key);
      expect(cup.title, isNotEmpty);
      expect(cup.rules, isNotEmpty, reason: cup.key);
      expect(cup.entries, isNotEmpty, reason: cup.key);
      expect(
        cup.entries.map((e) => e.rank),
        List<int>.generate(cup.entries.length, (i) => i + 1),
      );
      expect(
        cup.order.take(cup.entries.length).toList(),
        <String>[for (final e in cup.entries) e.name],
        reason: cup.key,
      );
    }
  });

  test('rôles PvPoke : six notes de 0 à 100 pour les premiers', () async {
    final data = MetaSnapshot.fromJson(
      await rootBundle.loadString('assets/meta.json'),
    );
    final great = data.leagues[MetaLeague.great]!;
    final withRoles = great.where((e) => e.roles != null).toList();
    expect(withRoles.length, greaterThan(great.length * 0.9));
    for (final e in withRoles) {
      expect(e.roles!.values, hasLength(6));
      for (final v in e.roles!.values) {
        expect(v, inInclusiveRange(0, 100));
      }
    }
  });
}
