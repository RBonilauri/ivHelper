import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/roles.dart';

void main() {
  test('notes lues dans l\'ordre PvPoke ; incomplètes : aucune', () {
    final r = RoleScores.fromJson(<num>[87.7, 86.6, 91, 94.6, 85.1, 94])!;
    expect(r.of(PokemonRole.lead), 87.7);
    expect(r.of(PokemonRole.closer), 86.6);
    expect(r.of(PokemonRole.switcher), 91);
    expect(r.of(PokemonRole.charger), 94.6);
    expect(r.of(PokemonRole.attacker), 85.1);
    expect(r.of(PokemonRole.consistency), 94);
    expect(RoleScores.fromJson(<num>[1, 2, 3]), isNull);
    expect(RoleScores.fromJson(null), isNull);
    expect(RoleScores.fromJson('x'), isNull);
  });

  test('meilleurs rôles, égalité dans l\'ordre des rôles', () {
    final r = RoleScores.fromJson(<num>[87.7, 86.6, 91, 94.6, 85.1, 94])!;
    expect(r.best(), <PokemonRole>[PokemonRole.charger, PokemonRole.consistency]);
    expect(r.best(count: 3).last, PokemonRole.switcher);
    final tie = RoleScores.fromJson(<num>[100, 100, 100, 99.5, 85.1, 94.2])!;
    expect(tie.best(), <PokemonRole>[PokemonRole.lead, PokemonRole.closer]);
  });

  test('ouvreur, relais, finisseur : la meilleure répartition', () {
    // A bon ouvreur, B bon relais, C bon finisseur.
    final a = RoleScores.fromJson(<num>[90, 60, 50, 0, 0, 0]);
    final b = RoleScores.fromJson(<num>[70, 40, 95, 0, 0, 0]);
    final c = RoleScores.fromJson(<num>[60, 92, 60, 0, 0, 0]);
    final r = assignRoles(<RoleScores?>[c, a, b]);
    expect(r.lead, 1);
    expect(r.switcher, 2);
    expect(r.closer, 0);
    expect(r.fit, closeTo((90 + 95 + 92) / 300, 1e-9));
    expect(r.roleOf(0), PokemonRole.closer);
    expect(r.roleOf(1), PokemonRole.lead);
    expect(r.roleOf(2), PokemonRole.switcher);
  });

  test('membre sans note : 0, placé là où il coûte le moins', () {
    final a = RoleScores.fromJson(<num>[90, 60, 50, 0, 0, 0]);
    final c = RoleScores.fromJson(<num>[60, 92, 60, 0, 0, 0]);
    final r = assignRoles(<RoleScores?>[a, null, c]);
    expect(r.lead, 0);
    expect(r.switcher, 1);
    expect(r.closer, 2);
    expect(r.fit, closeTo((90 + 92) / 300, 1e-9));
    // Aucun n'a de note : l'ordre des membres.
    final none = assignRoles(<RoleScores?>[null, null, null]);
    expect(<int>[none.lead, none.switcher, none.closer], <int>[0, 1, 2]);
    expect(none.fit, 0);
  });

  test('filtre par rôle : un des rôles choisis parmi les deux meilleurs', () {
    // Charge 94,6 et Régularité 94 en tête, puis Relais 91.
    const roles = RoleScores(<double>[87.7, 86.6, 91, 94.6, 85.1, 94]);
    expect(matchesRoles(roles, const <PokemonRole>{}), isTrue);
    expect(matchesRoles(roles, const <PokemonRole>{PokemonRole.charger}), isTrue);
    expect(
      matchesRoles(roles, const <PokemonRole>{PokemonRole.consistency}),
      isTrue,
    );
    expect(matchesRoles(roles, const <PokemonRole>{PokemonRole.switcher}), isFalse);
    expect(
      matchesRoles(
        roles,
        const <PokemonRole>{PokemonRole.lead, PokemonRole.charger},
      ),
      isTrue,
    );
    // Sans notes : refusé dès qu'un rôle est choisi.
    expect(matchesRoles(null, const <PokemonRole>{}), isTrue);
    expect(matchesRoles(null, const <PokemonRole>{PokemonRole.lead}), isFalse);
  });
}
