import 'dart:math' as math;

import 'collection.dart';
import 'duel.dart';
import 'meta.dart';
import 'moves.dart';
import 'moveset.dart';
import 'poke_type.dart';
import 'roles.dart';
import 'species_repository.dart';
import 'stats.dart';
import 'team_threats.dart';

/// Pokémon de la collection pris en compte pour « Ma meilleure équipe ».
class TeamCandidate {
  /// Crée un candidat.
  const TeamCandidate({
    required this.id,
    required this.species,
    required this.shadow,
    required this.types,
    required this.moveTypes,
    required this.ivRank,
    this.metaName,
    this.metaRank,
    this.metaScore,
    this.beats = const <String>[],
    this.losesTo = const <String>[],
    this.fighter,
    this.roles,
  });

  /// Prêt pour un duel estimé (IV, niveau, attaques connues), ou `null` :
  /// on se rabat alors sur les types.
  final Fighter? fighter;

  /// Notes PvPoke de ses rôles dans la ligue, ou `null` hors méta.
  final RoleScores? roles;

  /// Identifiant de l'entrée de collection.
  final String id;

  /// Clé unique du candidat : entrée et forme jouée (une entrée a un
  /// candidat par forme méga cochée).
  String get key => '$id|$species';

  /// Nom de l'espèce.
  final String species;

  /// Vrai pour un Pokémon obscur.
  final bool shadow;

  /// Types du Pokémon.
  final List<PokeType> types;

  /// Types de ses attaques : enregistrées, sinon conseillées par la méta,
  /// sinon ses attaques probables ([defaultMoveset]), sinon apprenables.
  final List<PokeType> moveTypes;

  /// Rang d'IV dans la ligue (1 = meilleur).
  final int ivRank;

  /// Nom dans la méta (« Tortank (Obscur) »), ou `null` s'il n'est pas classé.
  final String? metaName;

  /// Rang méta dans la ligue, ou `null` s'il n'est pas classé.
  final int? metaRank;

  /// Note PvPoke sur 100, ou `null`.
  final double? metaScore;

  /// Adversaires que PvPoke lui fait battre.
  final List<String> beats;

  /// Adversaires que PvPoke lui fait perdre.
  final List<String> losesTo;
}

/// Style de « Ma meilleure équipe ».
enum TeamStyle {
  /// Battre le plus d'adversaires possible.
  offense('Offensive'),

  /// Perdre le moins possible.
  defense('Défensive');

  const TeamStyle(this.label);

  /// Libellé affiché.
  final String label;
}

/// Plan de jeu d'une équipe.
class GamePlan {
  /// Crée un plan.
  const GamePlan({
    this.leadWins = 0,
    this.leadTotal = 0,
    this.switchSaves = 0,
    this.switchNeeded = 0,
    this.closerWins = 0,
    this.closerTotal = 0,
  });

  /// Ouvreurs adverses battus par l'ouvreur.
  final int leadWins;

  /// Ouvreurs adverses pris en compte.
  final int leadTotal;

  /// Ouvreurs adverses qui battent l'ouvreur et que le relais bat.
  final int switchSaves;

  /// Ouvreurs adverses qui battent l'ouvreur.
  final int switchNeeded;

  /// Finisseurs adverses battus par le finisseur.
  final int closerWins;

  /// Finisseurs adverses pris en compte.
  final int closerTotal;

  /// Note de 0 à 1 : moyenne de la part d'ouvreurs battus, de la part
  /// d'ouvreurs gênants rattrapés par le relais (1 s'il n'y en a aucun) et de
  /// la part de finisseurs battus ; 0 sans adversaire.
  double get score {
    if (leadTotal == 0 && closerTotal == 0) return 0;
    final lead = leadTotal == 0 ? 0.0 : leadWins / leadTotal;
    final saves = switchNeeded == 0 ? 1.0 : switchSaves / switchNeeded;
    final close = closerTotal == 0 ? 0.0 : closerWins / closerTotal;
    return (lead + saves + close) / 3;
  }
}

/// Équipe de trois proposée et ce qu'elle couvre du haut de la méta.
class TeamProposal {
  /// Crée une proposition.
  const TeamProposal({
    this.style = TeamStyle.offense,
    this.exposed = 0,
    this.plan = const GamePlan(),
    required this.members,
    required this.coverage,
    required this.covered,
    required this.total,
    required this.threats,
    this.doubled = 0,
    this.margin = 0,
    this.sharedWeaknesses = const <PokeType>[],
    this.roles = const RoleAssignment(lead: 0, switcher: 1, closer: 2, fit: 0),
  });

  /// Style qui a classé cette équipe.
  final TeamStyle style;

  /// Adversaires qui battent au moins deux membres.
  final int exposed;

  /// Plan de jeu : ouverture, relais et fin de partie.
  final GamePlan plan;

  /// Répartition des membres en ouvreur, relais et finisseur.
  final RoleAssignment roles;

  /// Membres dans l'ordre du combat : ouvreur, relais, finisseur.
  List<TeamCandidate> get positions => <TeamCandidate>[
        members[roles.lead],
        members[roles.switcher],
        members[roles.closer],
      ];

  /// Marge moyenne, de 0 à 1 : pour chaque adversaire (pondéré), la note du
  /// meilleur duel d'un membre (note PvPoke / 1000) ; sans duel possible, 1
  /// s'il est contré, 0 sinon.
  final double margin;

  /// Types qui touchent au moins deux membres en super efficace et que
  /// l'on croise dans les attaques du top, du plus présent au moins présent.
  final List<PokeType> sharedWeaknesses;

  /// Adversaires battus par au moins deux membres : plus il y en a, plus la
  /// couverture est solide (un seul membre peut tomber ou être mal placé).
  final int doubled;

  /// Les trois membres, dans l'ordre de la collection.
  final List<TeamCandidate> members;

  /// Part pondérée des adversaires couverts, de 0 à 1 (le haut de la méta
  /// compte davantage).
  final double coverage;

  /// Nombre d'adversaires qu'au moins un membre contre.
  final int covered;

  /// Nombre d'adversaires examinés.
  final int total;

  /// Adversaires qu'aucun membre ne contre, du mieux classé au moins bien.
  final List<String> threats;
}

/// Multiplicateur « super efficace » de Pokémon GO.
const double _superEffective = 1.6;

/// Vrai si [c] contre l'adversaire [o].
///
/// Si les deux sont prêts pour un duel ([TeamCandidate.fighter] et
/// [opponent]), le duel estimé décide : [c] doit gagner au moins deux des
/// trois duels (0, 1 et 2 boucliers). Sinon, les matchs PvPoke décident
/// (ceux du candidat, puis ceux de l'adversaire) ; à défaut, il faut une
/// attaque super efficace sur l'adversaire sans subir d'attaque super
/// efficace de sa part.
bool counters(TeamCandidate c, MetaEntry o, {Fighter? opponent}) {
  final mine = c.fighter;
  if (mine != null && opponent != null) return beats(mine, opponent);
  if (c.beats.contains(o.name)) return true;
  if (c.losesTo.contains(o.name)) return false;
  final name = c.metaName;
  if (name != null) {
    if (o.worstMatchups.contains(name)) return true;
    if (o.bestMatchups.contains(name)) return false;
  }
  final hits = c.moveTypes.any(
    (t) => effectiveness(t, o.types) >= _superEffective,
  );
  if (!hits) return false;
  final threats = <PokeType>[o.fast.type, for (final m in o.charged) m.type];
  return !threats.any((t) => effectiveness(t, c.types) >= _superEffective);
}

/// Nombre maximal de candidats examinés (les mieux couvrants).
const int _poolSize = 40;

/// Les [count] meilleures équipes de trois espèces distinctes parmi
/// [candidates], contre les [top] premiers de [opponents].
///
/// L'adversaire de rang i (à partir de 0) sur N pèse `2 − i/N`. Note d'une
/// équipe : 0,4 × couverture pondérée (au moins un membre bat
/// l'adversaire) + 0,15 × marge (meilleure note de duel d'un membre, de 0 à
/// 1) + 0,2 × force (moyenne des notes PvPoke des membres, 0 hors méta) +
/// 0,15 × rôles (meilleure répartition en ouvreur, relais et finisseur,
/// [assignRoles]) + 0,1 × solidité (part pondérée des adversaires battus
/// par au moins deux membres) − 0,1 × faiblesses partagées (présence dans
/// les attaques adverses des types qui touchent deux membres en super
/// efficace) ; égalités : couverture, puis somme des rangs d'IV. Pour une même espèce (et même état obscur), seul
/// le meilleur rang d'IV est gardé. Liste vide s'il y a moins de trois
/// espèces. [opponentFighters] (même ordre que [opponents]) permet les duels
/// estimés contre les adversaires connus.
///
/// [imposed] (clés [TeamCandidate.key], deux au plus en pratique) : chaque
/// équipe proposée les contient tous, même s'ils ne couvrent rien ou ont un
/// moins bon rang d'IV qu'un doublon. Une clé inconnue est ignorée ; deux
/// imposés incompatibles (même espèce, même Pokémon) ou plus de trois
/// donnent une liste vide.
///
/// [excluded] (clés [TeamCandidate.key], sans limite, 1.3.15) : l'espèce de
/// chaque exclu, sous le même état obscur, est écartée avec tous ses
/// exemplaires, sauf un exemplaire imposé.
List<TeamProposal> bestTeams(
  List<TeamCandidate> candidates,
  List<MetaEntry> opponents, {
  int top = 50,
  int count = 3,
  List<Fighter?>? opponentFighters,
  Set<String> imposed = const <String>{},
  Set<String> excluded = const <String>{},
  TeamStyle style = TeamStyle.offense,
  int planSize = 10,
}) {
  final foes = opponents.take(top).toList();
  final n = foes.length;
  final weights = <double>[for (var i = 0; i < n; i++) 2 - i / n];
  final totalWeight = weights.fold<double>(0, (a, b) => a + b);

  // Imposés présents, compatibles entre eux et pas plus de trois.
  final forced = <TeamCandidate>[
    for (final c in candidates)
      if (imposed.contains(c.key)) c,
  ];
  if (forced.length > 3) return const <TeamProposal>[];
  for (var i = 0; i < forced.length; i++) {
    for (var j = i + 1; j < forced.length; j++) {
      if (_clash(forced[i], forced[j])) return const <TeamProposal>[];
    }
  }
  bool isForced(TeamCandidate c) => imposed.contains(c.key);

  // Espèces exclues, sous le même état obscur.
  String formOf(TeamCandidate c) => '${c.species}|${c.shadow}';
  final excludedForms = <String>{
    for (final c in candidates)
      if (excluded.contains(c.key)) formOf(c),
  };
  final allowed = <TeamCandidate>[
    for (final c in candidates)
      if (isForced(c) || !excludedForms.contains(formOf(c))) c,
  ];

  // Un seul exemplaire par espèce et état obscur : le meilleur rang d'IV,
  // sauf si un autre exemplaire est imposé.
  final best = <String, TeamCandidate>{};
  final order = <String>[];
  for (final c in allowed) {
    final key = '${c.species}|${c.shadow}';
    final kept = best[key];
    if (kept == null) {
      order.add(key);
      best[key] = c;
    } else if (isForced(kept)) {
      continue;
    } else if (isForced(c) || c.ivRank < kept.ivRank) {
      best[key] = c;
    }
  }
  final unique = <TeamCandidate>[for (final k in order) best[k]!];
  final mustHave = <int>[
    for (var i = 0; i < unique.length; i++)
      if (isForced(unique[i])) i,
  ];

  final results = <List<_Outcome>>[
    for (final c in unique)
      <_Outcome>[
        for (var i = 0; i < n; i++)
          _assess(
            c,
            foes[i],
            opponentFighters != null && i < opponentFighters.length
                ? opponentFighters[i]
                : null,
          ),
      ],
  ];
  final masks = <List<bool>>[
    for (final r in results) <bool>[for (final x in r) x.wins],
  ];
  final losses = <List<bool>>[
    for (final r in results) <bool>[for (final x in r) x.loses],
  ];
  // Part (pondérée) des adversaires qui ont une attaque de chaque type.
  final presence = <PokeType, double>{};
  for (var i = 0; i < n; i++) {
    final types = <PokeType>{
      foes[i].fast.type,
      for (final m in foes[i].charged) m.type,
    };
    for (final t in types) {
      presence[t] = (presence[t] ?? 0) + weights[i] / totalWeight;
    }
  }
  double weightOf(List<bool> covered) {
    var w = 0.0;
    for (var i = 0; i < n; i++) {
      if (covered[i]) w += weights[i];
    }
    return w;
  }

  // Pour borner l'énumération : les mieux couvrants d'abord en offensif,
  // ceux qui perdent le moins d'abord en défensif.
  double rankOf(int i) => style == TeamStyle.defense
      ? -weightOf(losses[i]) + 0.5 * weightOf(masks[i])
      : weightOf(masks[i]);
  final pool = <int>[for (var i = 0; i < unique.length; i++) i]
    ..sort((a, b) {
      final byWeight = rankOf(b).compareTo(rankOf(a));
      return byWeight != 0 ? byWeight : a.compareTo(b);
    });
  if (pool.length > _poolSize) pool.removeRange(_poolSize, pool.length);
  // Les imposés restent, même s'ils ne couvrent rien.
  for (final i in mustHave) {
    if (!pool.contains(i)) pool.add(i);
  }
  pool.sort();

  // Plan de jeu (1.3.16) : les [planSize] meilleurs ouvreurs et finisseurs
  // adverses selon leurs notes de rôle PvPoke (sinon les premiers de la
  // méta). L'ouvreur les affronte avec 2 boucliers de chaque côté, le
  // finisseur sans bouclier ; sans duel possible, [counters].
  List<int> topBy(PokemonRole role) {
    final order = <int>[for (var i = 0; i < n; i++) i]
      ..sort((a, b) {
        final ra = foes[a].roles?.of(role) ?? -1;
        final rb = foes[b].roles?.of(role) ?? -1;
        final byRole = rb.compareTo(ra);
        return byRole != 0 ? byRole : a.compareTo(b);
      });
    return order.take(planSize).toList();
  }

  final leadFoes = topBy(PokemonRole.lead);
  final closerFoes = topBy(PokemonRole.closer);
  bool fightWins(TeamCandidate c, int i, int shields) {
    final mine = c.fighter;
    final theirs = opponentFighters != null && i < opponentFighters.length
        ? opponentFighters[i]
        : null;
    if (mine != null && theirs != null) {
      return duel(mine, theirs, shields: shields) == DuelOutcome.win;
    }
    return counters(c, foes[i]);
  }

  final leadWins = <int, List<bool>>{
    for (final k in pool)
      k: <bool>[for (final i in leadFoes) fightWins(unique[k], i, 2)],
  };
  final closerWins = <int, List<bool>>{
    for (final k in pool)
      k: <bool>[for (final i in closerFoes) fightWins(unique[k], i, 0)],
  };
  GamePlan planOf(List<int> idx, RoleAssignment roles) {
    final lead = idx[roles.lead];
    final switcher = idx[roles.switcher];
    final closer = idx[roles.closer];
    var won = 0;
    var needed = 0;
    var saved = 0;
    for (var j = 0; j < leadFoes.length; j++) {
      if (leadWins[lead]![j]) {
        won++;
      } else {
        needed++;
        if (masks[switcher][leadFoes[j]]) saved++;
      }
    }
    return GamePlan(
      leadWins: won,
      leadTotal: leadFoes.length,
      switchSaves: saved,
      switchNeeded: needed,
      closerWins: closerWins[closer]!.where((w) => w).length,
      closerTotal: closerFoes.length,
    );
  }

  final scored = <_Scored>[];
  for (var x = 0; x < pool.length; x++) {
    for (var y = x + 1; y < pool.length; y++) {
      if (_clash(unique[pool[x]], unique[pool[y]])) continue;
      for (var z = y + 1; z < pool.length; z++) {
        final idx = <int>[pool[x], pool[y], pool[z]];
        final team = <TeamCandidate>[for (final i in idx) unique[i]];
        if (_clash(team[2], team[0]) || _clash(team[2], team[1])) continue;
        if (!mustHave.every(idx.contains)) continue;
        final wins = <int>[
          for (var i = 0; i < n; i++)
            (masks[idx[0]][i] ? 1 : 0) +
                (masks[idx[1]][i] ? 1 : 0) +
                (masks[idx[2]][i] ? 1 : 0),
        ];
        final covered = <bool>[for (final w in wins) w > 0];
        var marginSum = 0.0;
        for (var i = 0; i < n; i++) {
          var best = 0.0;
          for (final k in idx) {
            if (results[k][i].margin > best) best = results[k][i].margin;
          }
          marginSum += best * weights[i];
        }
        final margin = totalWeight == 0 ? 0.0 : marginSum / totalWeight;
        // Adversaires qui battent au moins deux membres, et tenue moyenne
        // des trois membres contre chacun.
        final exposedMask = <bool>[
          for (var i = 0; i < n; i++)
            (losses[idx[0]][i] ? 1 : 0) +
                    (losses[idx[1]][i] ? 1 : 0) +
                    (losses[idx[2]][i] ? 1 : 0) >=
                2,
        ];
        var steadySum = 0.0;
        for (var i = 0; i < n; i++) {
          var sum = 0.0;
          for (final k in idx) {
            sum += results[k][i].steady;
          }
          steadySum += sum / 3 * weights[i];
        }
        final resilience = totalWeight == 0 ? 0.0 : steadySum / totalWeight;
        final safety = totalWeight == 0
            ? 0.0
            : 1 - weightOf(exposedMask) / totalWeight;
        final shared = _sharedWeaknesses(team, presence);
        final penalty = math.min(
          1.0,
          shared.fold<double>(0, (a, t) => a + presence[t]!),
        );
        final twice = <bool>[for (final w in wins) w > 1];
        final coverage =
            totalWeight == 0 ? 0.0 : weightOf(covered) / totalWeight;
        final depth = totalWeight == 0 ? 0.0 : weightOf(twice) / totalWeight;
        final strength =
            team.fold<double>(0, (a, c) => a + (c.metaScore ?? 0)) / 300;
        final roles = assignRoles(<RoleScores?>[for (final c in team) c.roles]);
        final plan = planOf(idx, roles);
        // Sans notes de rôle pour les trois, leurs places sont arbitraires :
        // le plan est affiché mais ne compte pas.
        final planCounts = team.every((c) => c.roles != null);
        final score = (planCounts ? _planWeight * plan.score : 0) +
            (style == TeamStyle.defense
            ? _defSafetyWeight * safety +
                _defResilienceWeight * resilience +
                _defCoverageWeight * coverage +
                _defStrengthWeight * strength +
                _defRolesWeight * roles.fit -
                _defSharedWeight * penalty
            : _coverageWeight * coverage +
                _marginWeight * margin +
                _strengthWeight * strength +
                _rolesWeight * roles.fit +
                _depthWeight * depth -
                _sharedWeight * penalty);
        scored.add(
          _Scored(
            team,
            covered,
            coverage,
            score,
            twice.where((t) => t).length,
            team.fold<int>(0, (a, c) => a + c.ivRank),
            margin,
            shared,
            roles,
            exposedMask.where((e) => e).length,
            plan,
          ),
        );
      }
    }
  }
  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final byCoverage = b.coverage.compareTo(a.coverage);
    if (byCoverage != 0) return byCoverage;
    return a.ivRanks.compareTo(b.ivRanks);
  });
  return <TeamProposal>[
    for (final s in scored.take(count))
      TeamProposal(
        style: style,
        exposed: s.exposed,
        plan: s.plan,
        members: s.team,
        coverage: s.coverage,
        covered: s.covered.where((c) => c).length,
        doubled: s.doubled,
        margin: s.margin,
        sharedWeaknesses: s.shared,
        roles: s.roles,
        total: n,
        threats: <String>[
          for (var i = 0; i < n; i++)
            if (!s.covered[i]) foes[i].name,
        ],
      ),
  ];
}

/// Vrai si [a] et [b] ne peuvent pas être dans la même équipe : même
/// espèce, ou même Pokémon de la collection sous deux formes méga.
bool _clash(TeamCandidate a, TeamCandidate b) =>
    a.species == b.species || a.id == b.id;

class _Scored {
  _Scored(
    this.team,
    this.covered,
    this.coverage,
    this.score,
    this.doubled,
    this.ivRanks,
    this.margin,
    this.shared,
    this.roles,
    this.exposed,
    this.plan,
  );

  final List<TeamCandidate> team;
  final List<bool> covered;
  final double coverage;
  final double score;
  final int doubled;
  final int ivRanks;
  final double margin;
  final List<PokeType> shared;
  final RoleAssignment roles;
  final int exposed;
  final GamePlan plan;
}

/// Résultat d'un candidat contre un adversaire : le contre-t-il ([wins],
/// marge du meilleur membre en offensif), le bat-il ([loses], voir
/// [threatens]) et sa tenue de 0 à 1 ([steady] : note du duel, sinon 0,6
/// gagné, 0,4 perdu, 0,5 ni l'un ni l'autre).
typedef _Outcome = ({bool wins, double margin, bool loses, double steady});

/// Résultat de [c] contre l'adversaire [o] : le contre-t-il, et avec quelle
/// marge (0 à 1) ? Duel possible : bilan des trois duels ([matchup], note /
/// 1000) ; sinon [counters], avec une marge neutre ([_fallbackWin] ou
/// [_fallbackLoss]) pour ne pas avantager les Pokémon sans duel.
_Outcome _assess(
  TeamCandidate c,
  MetaEntry o,
  Fighter? opponent,
) {
  final mine = c.fighter;
  if (mine != null && opponent != null) {
    final m = matchup(mine, opponent);
    return (
      wins: m.beats,
      margin: m.rating / 1000,
      // Au plus un duel gagné sur trois : l'adversaire l'emporte (sans
      // rejouer les duels de son côté).
      loses: m.wins <= 1,
      steady: m.rating / 1000,
    );
  }
  final wins = counters(c, o);
  final loses = !wins && threatens(o, c);
  return (
    wins: wins,
    margin: wins ? _fallbackWin : _fallbackLoss,
    loses: loses,
    steady: wins ? _fallbackWin : (loses ? _fallbackLoss : 0.5),
  );
}

/// Types qui touchent au moins deux membres de [team] en super efficace et
/// que l'on croise dans les attaques adverses ([presence] > 0), du plus
/// présent au moins présent.
List<PokeType> _sharedWeaknesses(
  List<TeamCandidate> team,
  Map<PokeType, double> presence,
) {
  final shared = <PokeType>[
    for (final t in PokeType.values)
      if ((presence[t] ?? 0) > 0 &&
          team.where((m) => effectiveness(t, m.types) >= _superEffective)
                  .length >=
              2)
        t,
  ]..sort((a, b) => presence[b]!.compareTo(presence[a]!));
  return shared;
}

/// Marge prêtée sans duel possible : victoire ou défaite « moyenne ».
const double _fallbackWin = 0.6;
const double _fallbackLoss = 0.4;

/// Poids de la couverture (au moins un membre bat l'adversaire) dans la note
/// d'une équipe.
const double _coverageWeight = 0.4;

/// Poids de la marge des duels ([TeamProposal.margin]) : gagner largement
/// vaut mieux que gagner de justesse.
const double _marginWeight = 0.15;

/// Poids retiré par les faiblesses partagées, au prorata de la présence de
/// ces types dans les attaques adverses.
const double _sharedWeight = 0.1;

/// Poids de la force des membres (moyenne de leurs notes PvPoke sur 100,
/// 0 hors méta) : une équipe de Pokémon faibles qui couvre tout sur le
/// papier ne passe pas devant une équipe forte.
const double _strengthWeight = 0.2;

/// Poids de la répartition en rôles ([RoleAssignment.fit]) : un bon ouvreur,
/// un bon relais et un bon finisseur, selon les notes PvPoke de ces rôles.
const double _rolesWeight = 0.15;

/// Poids de la solidité (adversaires battus par au moins deux membres).
const double _depthWeight = 0.1;

/// Style défensif (1.3.14, demandé par Pickles) : sûreté (part pondérée des
/// adversaires qui ne battent pas deux membres), tenue (note moyenne des
/// trois membres contre chaque adversaire), couverture, force, rôles, et
/// faiblesses partagées comptées double.
const double _defSafetyWeight = 0.35;
const double _defResilienceWeight = 0.2;
const double _defCoverageWeight = 0.15;
const double _defStrengthWeight = 0.15;
const double _defRolesWeight = 0.15;
const double _defSharedWeight = 0.2;

/// Poids du plan de jeu ([GamePlan.score]), dans les deux styles.
const double _planWeight = 0.1;

/// Méta correspondant à [league], ou `null` (pas de méta en ligue Mini).
MetaLeague? metaLeagueOf(League league) => switch (league) {
      League.little => null,
      League.great => MetaLeague.great,
      League.ultra => MetaLeague.ultra,
      League.master => MetaLeague.master,
    };

/// Candidats de [rows] tagués dans [league], complétés par la méta.
///
/// Vide en ligue Mini, faute de méta. Chaque candidat est préparé pour les
/// duels estimés avec ses IV, son niveau et ses attaques : enregistrées,
/// sinon celles conseillées par la méta (retrouvées dans [moves]).
List<TeamCandidate> teamCandidates(
  List<CollectionRow> rows,
  League league,
  MetaSnapshot meta, {
  MoveBook? moves,
  MetaLeague? board,
  SpeciesRepository? repository,
}) {
  final metaLeague = board ?? metaLeagueOf(league);
  if (metaLeague == null) return const <TeamCandidate>[];
  return <TeamCandidate>[
    for (final row in rows)
      if (row.entry.league == league)
        for (final form in _formsOf(row, metaLeague, repository))
          _candidate(row, form, metaLeague, meta, moves),
  ];
}

/// Formes jouées par [row] dans [league] : en ligue méga, chaque forme méga
/// cochée (un candidat par forme, même identifiant) ; sinon l'espèce.
List<Species> _formsOf(
  CollectionRow row,
  MetaLeague league,
  SpeciesRepository? repository,
) {
  if (!league.isMega || repository == null) return <Species>[row.species];
  final megas = <Species>[
    for (final name in row.entry.megaForms)
      if (repository.findByName(name) case final s?
          when s.isMega && s.nameFr == name)
        s,
  ];
  return megas.isEmpty ? <Species>[row.species] : megas;
}

TeamCandidate _candidate(
  CollectionRow row,
  Species species,
  MetaLeague league,
  MetaSnapshot meta,
  MoveBook? moves,
) {
  // Forme méga : ses stats, au plus haut niveau sous la limite de PC.
  final playsMega = species.isMega;
  final level = playsMega
      ? levelUnderCap(
          species.base,
          row.entry.iv,
          league.league.cpCap,
          maxLevel: row.entry.maxLevel,
        )
      : row.entry.level;
  final shadow = !playsMega && row.entry.shadow == ShadowState.shadow;
  final entry = meta.entryFor(species.nameFr, league, shadow: shadow);
  final recordedFast = <Move>[
    for (final m in row.recordedMoves)
      if (m.isFast) m,
  ];
  final recordedCharged = <Move>[
    for (final m in row.recordedMoves)
      if (!m.isFast) m,
  ];
  final metaFast = entry == null ? null : moves?[entry.fast.id];
  final metaCharged = <Move>[
    if (entry != null && moves != null)
      for (final c in entry.charged)
        if (moves[c.id] case final move?) move,
  ];
  // Ni attaque enregistrée ni méta : ses attaques probables (méta d'une
  // autre ligue, sinon les plus rentables), jamais toutes ses attaques
  // apprenables à la fois.
  final probable = row.recordedMoves.isEmpty && entry == null && moves != null
      ? defaultMoveset(species, league, meta, moves)
      : const <Move>[];
  final probableFast = <Move>[
    for (final m in probable)
      if (m.isFast) m,
  ];
  final fighter = Fighter.of(
    base: species.base,
    iv: row.entry.iv,
    level: level,
    types: species.types,
    fast: recordedFast.isNotEmpty
        ? recordedFast.first
        : metaFast ?? (probableFast.isEmpty ? null : probableFast.first),
    charged: recordedCharged.isNotEmpty
        ? recordedCharged
        : metaCharged.isNotEmpty
            ? metaCharged
            : <Move>[
                for (final m in probable)
                  if (!m.isFast) m,
              ],
    shadow: shadow,
  );
  final List<PokeType> moveTypes;
  if (row.recordedMoves.isNotEmpty) {
    moveTypes = <PokeType>[for (final m in row.recordedMoves) m.type];
  } else if (entry != null) {
    moveTypes = <PokeType>[
      entry.fast.type,
      for (final m in entry.charged) m.type,
    ];
  } else if (probable.isNotEmpty) {
    moveTypes = <PokeType>[for (final m in probable) m.type];
  } else {
    moveTypes = <PokeType>[for (final m in row.learnableMoves) m.type];
  }
  return TeamCandidate(
    id: row.entry.id,
    species: species.nameFr,
    shadow: shadow,
    types: species.types,
    moveTypes: _distinct(moveTypes),
    ivRank: row.entry.rank,
    metaName: entry?.name,
    metaRank: entry?.rank,
    metaScore: entry?.score,
    beats: entry?.bestMatchups ?? const <String>[],
    losesTo: entry?.worstMatchups ?? const <String>[],
    fighter: fighter,
    roles: entry?.roles,
  );
}

List<PokeType> _distinct(List<PokeType> types) {
  final seen = <PokeType>{};
  return <PokeType>[
    for (final t in types)
      if (seen.add(t)) t,
  ];
}
