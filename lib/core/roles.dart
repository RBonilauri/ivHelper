/// Rôles d'un Pokémon en combat de dresseurs, notés par PvPoke (0 à 100)
/// dans chaque ligue. L'ordre est celui du champ `scores` de PvPoke.
enum PokemonRole {
  /// Premier Pokémon envoyé.
  lead(
    'lead',
    'Ouvreur',
    'Premier Pokémon envoyé, boucliers pleins des deux côtés : il doit '
        'gagner l\'ouverture ou bien l\'échanger.',
  ),

  /// Dernier Pokémon, sans bouclier.
  closer(
    'closer',
    'Finisseur',
    'Dernier Pokémon en jeu, sans bouclier de part et d\'autre : il doit '
        'gagner la fin du combat.',
  ),

  /// Pokémon qu'on fait entrer quand l'ouverture est mauvaise.
  switcher(
    'switch',
    'Relais',
    'Entre en cours de combat pour remplacer un ouvreur en difficulté : il '
        'a peu de très mauvais matchs.',
  ),

  /// Pokémon qui profite d'une avance d'énergie.
  charger(
    'charger',
    'Chargeur',
    'Brille quand il entre avec de l\'énergie d\'avance : il lance vite ses '
        'attaques chargées et met la pression sur les boucliers.',
  ),

  /// Pokémon qui gagne même avec moins de boucliers.
  attacker(
    'attacker',
    'Attaquant',
    'Gagne même en position défavorable, quand l\'adversaire a plus de '
        'boucliers que lui.',
  ),

  /// Pokémon qui dépend peu des feintes.
  consistency(
    'consistency',
    'Régularité',
    'Dépend peu des feintes et des boucliers bien placés : ses résultats '
        'varient peu d\'un combat à l\'autre.',
  );

  const PokemonRole(this.key, this.label, this.explanation);

  /// Clé stable (clés de widgets).
  final String key;

  /// Nom affiché.
  final String label;

  /// Phrase d'explication, dans le détail.
  final String explanation;

  /// Les trois places d'une équipe, dans l'ordre du combat.
  static const List<PokemonRole> positions = <PokemonRole>[
    lead,
    switcher,
    closer,
  ];
}

/// Notes PvPoke d'un Pokémon pour chaque rôle, de 0 à 100.
class RoleScores {
  /// Crée des notes : une par [PokemonRole], dans l'ordre de l'énumération.
  const RoleScores(this.values);

  /// Notes dans l'ordre de [PokemonRole.values].
  final List<double> values;

  /// Notes lues dans `meta.json` (six nombres), ou `null` si absentes ou
  /// incomplètes.
  static RoleScores? fromJson(Object? raw) {
    if (raw is! List || raw.length != PokemonRole.values.length) return null;
    if (raw.any((v) => v is! num)) return null;
    return RoleScores(<double>[for (final v in raw) (v as num).toDouble()]);
  }

  /// Note pour [role].
  double of(PokemonRole role) => values[role.index];

  /// Les [count] meilleurs rôles, du mieux noté au moins bien noté
  /// (égalité : ordre de [PokemonRole]).
  List<PokemonRole> best({int count = 2}) {
    final sorted = List<PokemonRole>.of(PokemonRole.values)
      ..sort((a, b) {
        final byScore = of(b).compareTo(of(a));
        return byScore != 0 ? byScore : a.index.compareTo(b.index);
      });
    return sorted.take(count).toList();
  }
}

/// Répartition de trois Pokémon en ouvreur, relais et finisseur.
class RoleAssignment {
  /// Crée une répartition (indices dans la liste des membres).
  const RoleAssignment({
    required this.lead,
    required this.switcher,
    required this.closer,
    required this.fit,
  });

  /// Indice de l'ouvreur.
  final int lead;

  /// Indice du relais.
  final int switcher;

  /// Indice du finisseur.
  final int closer;

  /// Qualité de la répartition, de 0 à 1 : moyenne des trois notes de rôle
  /// sur 100 (0 pour un membre sans note).
  final double fit;

  /// Rôle du membre d'indice [index].
  PokemonRole roleOf(int index) => index == lead
      ? PokemonRole.lead
      : index == switcher
          ? PokemonRole.switcher
          : PokemonRole.closer;
}

/// Meilleure répartition des trois [members] en ouvreur, relais et
/// finisseur : celle qui maximise la somme des notes de ces rôles (un membre
/// sans note compte 0). Égalité : l'ordre des membres.
RoleAssignment assignRoles(List<RoleScores?> members) {
  double score(int i, PokemonRole role) => members[i]?.of(role) ?? 0;
  const orders = <List<int>>[
    <int>[0, 1, 2],
    <int>[0, 2, 1],
    <int>[1, 0, 2],
    <int>[1, 2, 0],
    <int>[2, 0, 1],
    <int>[2, 1, 0],
  ];
  var best = orders.first;
  var bestSum = double.negativeInfinity;
  for (final o in orders) {
    final sum = score(o[0], PokemonRole.lead) +
        score(o[1], PokemonRole.switcher) +
        score(o[2], PokemonRole.closer);
    if (sum > bestSum) {
      best = o;
      bestSum = sum;
    }
  }
  return RoleAssignment(
    lead: best[0],
    switcher: best[1],
    closer: best[2],
    fit: bestSum / 300,
  );
}

/// Vrai si [wanted] est vide, ou si un de ses rôles est parmi les deux
/// meilleurs de [roles] (faux sans notes dès qu'un rôle est choisi).
bool matchesRoles(RoleScores? roles, Set<PokemonRole> wanted) {
  if (wanted.isEmpty) return true;
  if (roles == null) return false;
  return roles.best().any(wanted.contains);
}
