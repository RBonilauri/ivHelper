import 'dart:convert';

import 'league.dart';
import 'poke_type.dart';
import 'roles.dart';
import 'species_repository.dart';

/// Ligue couverte par la méta.
enum MetaLeague {
  /// Ligue super.
  great('great', 'Super', '1500', League.great),

  /// Ligue hyper.
  ultra('ultra', 'Hyper', '2500', League.ultra),

  /// Ligue master.
  master('master', 'Master', 'sans limite', League.master),

  /// Ligue super méga (méga-évolutions admises).
  megaGreat('megaGreat', 'Super méga', '1500', League.great, isMega: true),

  /// Ligue hyper méga.
  megaUltra('megaUltra', 'Hyper méga', '2500', League.ultra, isMega: true),

  /// Ligue master méga.
  megaMaster(
    'megaMaster',
    'Master méga',
    'sans limite',
    League.master,
    isMega: true,
  );

  const MetaLeague(
    this.key,
    this.label,
    this.cap,
    this.league, {
    this.isMega = false,
  });

  /// Les trois ligues sans méga-évolutions.
  static const List<MetaLeague> bases = <MetaLeague>[great, ultra, master];

  /// Ligue de même limite de PC (tag de collection, rang d'IV).
  final League league;

  /// Vrai pour une ligue où les méga-évolutions sont admises.
  final bool isMega;

  /// Variante méga de cette ligue (elle-même si elle l'est déjà).
  MetaLeague get mega => switch (this) {
        great => megaGreat,
        ultra => megaUltra,
        master => megaMaster,
        _ => this,
      };

  /// Variante sans méga de cette ligue (elle-même si elle l'est déjà).
  MetaLeague get base => switch (this) {
        megaGreat => great,
        megaUltra => ultra,
        megaMaster => master,
        _ => this,
      };

  /// Ligue méta de clé [key] (`great`, `ultra`, `master`), `null` pour la
  /// ligue mini, qui n'a pas de méta.
  static MetaLeague? fromKey(String key) {
    for (final l in values) {
      if (l.key == key) return l;
    }
    return null;
  }

  /// Clé dans `meta.json`.
  final String key;

  /// Nom affiché.
  final String label;

  /// Plafond affiché.
  final String cap;
}

/// Une attaque du jeu d'attaques recommandé.
class MetaMove {
  /// Crée une attaque.
  const MetaMove({
    required this.id,
    required this.nameFr,
    required this.type,
    this.power = 0,
    this.elite = false,
  });

  /// Identifiant des données (par exemple `INCINERATE`).
  final String id;

  /// Nom français.
  final String nameFr;

  /// Type de l'attaque.
  final PokeType type;

  /// Puissance en combat de dresseurs (PvP).
  final int power;

  /// Vrai pour une attaque d'événement (Élite).
  final bool elite;

  /// Nom suivi d'un astérisque pour une attaque d'événement.
  String get label => elite ? '$nameFr*' : nameFr;
}

/// Un Pokémon du classement de la méta.
class MetaEntry {
  /// Crée une entrée.
  const MetaEntry({
    required this.rank,
    required this.name,
    required this.species,
    required this.shadow,
    required this.types,
    required this.score,
    required this.fast,
    required this.charged,
    required this.bestMatchups,
    required this.worstMatchups,
    this.roles,
  });

  /// Rang dans la ligue (1 = meilleur).
  final int rank;

  /// Nom affiché, avec « (Obscur) » pour une forme obscure.
  final String name;

  /// Nom de l'espèce dans `species.json` (mêmes stats), ou `null`.
  final String? species;

  /// Vrai pour une forme obscure.
  final bool shadow;

  /// Un ou deux types.
  final List<PokeType> types;

  /// Note PvPoke sur 100, ou `null`.
  final double? score;

  /// Attaque immédiate recommandée.
  final MetaMove fast;

  /// Attaques chargées recommandées (une ou deux).
  final List<MetaMove> charged;

  /// Adversaires contre lesquels il s'en sort le mieux.
  /// Notes PvPoke de ses rôles (ouvreur, finisseur…), ou `null`.
  final RoleScores? roles;

  final List<String> bestMatchups;

  /// Adversaires qui le mettent le plus en difficulté.
  final List<String> worstMatchups;
}

/// Coupe thématique de la Ligue de combat GO classée par PvPoke (Rétro,
/// Fantaisie, Halloween…), à une limite de PC.
class MetaCup {
  /// Crée une coupe.
  const MetaCup({
    required this.key,
    required this.title,
    required this.cp,
    required this.entries,
    this.current = false,
    this.rules = const <String>[],
    this.order = const <String>[],
  });

  /// Clé unique : nom PvPoke et limite de PC (`retro-1500`).
  final String key;

  /// Titre français (« Coupe Rétro »).
  final String title;

  /// Limite de PC (500, 1500, 2500 ; 10000 sans limite).
  final int cp;

  /// Vrai si PvPoke la propose en ce moment.
  final bool current;

  /// Règles en français, une par ligne.
  final List<String> rules;

  /// Premiers du classement, en détail.
  final List<MetaEntry> entries;

  /// Tout le classement : noms affichés dans l'ordre.
  final List<String> order;

  /// Nom PvPoke de la coupe, sans la limite de PC (`retro`) : même nom pour
  /// les ligues d'une coupe jouée à plusieurs limites (Premier).
  String get name {
    final dash = key.lastIndexOf('-');
    return dash > 0 && int.tryParse(key.substring(dash + 1)) != null
        ? key.substring(0, dash)
        : key;
  }

  /// Ligue de même limite de PC (tag de collection), `null` en Mini.
  MetaLeague? get league => switch (cp) {
        500 => null,
        1500 => MetaLeague.great,
        2500 => MetaLeague.ultra,
        _ => MetaLeague.master,
      };

  /// Nom de la ligue de même limite : Mini, Super, Hyper ou Master.
  String get leagueLabel => league?.label ?? 'Mini';

  /// Rang de [name] dans tout le classement de la coupe, ou `null`.
  int? rankOf(String name) {
    final index = _indexes[this] ??= <String, int>{
      for (var i = order.length - 1; i >= 0; i--) order[i]: i + 1,
    };
    return index[name];
  }

  /// Index nom → rang, calculé à la demande.
  static final Expando<Map<String, int>> _indexes =
      Expando<Map<String, int>>('coupes');
}

/// Coupes regroupées par nom, dans l'ordre de [cups] (celle du moment en
/// tête) ; dans un groupe, les ligues par limite de PC croissante.
List<List<MetaCup>> groupCups(List<MetaCup> cups) {
  final groups = <String, List<MetaCup>>{};
  for (final c in cups) {
    (groups[c.name] ??= <MetaCup>[]).add(c);
  }
  return <List<MetaCup>>[
    for (final g in groups.values) g..sort((a, b) => a.cp.compareTo(b.cp)),
  ];
}

/// La méta d'une date donnée, par ligue.
class MetaSnapshot {
  /// Crée une méta.
  const MetaSnapshot({
    required this.updated,
    required this.leagues,
    this.order = const <String, List<String>>{},
    this.cups = const <MetaCup>[],
  });

  /// Coupes de la Ligue de combat GO, celles du moment en tête ; vide pour
  /// une ancienne méta.
  final List<MetaCup> cups;

  /// Tout le classement PvPoke de chaque ligue (clé de [MetaLeague] ou
  /// `little` pour la Mini), noms affichés dans l'ordre ; vide pour une
  /// ancienne méta.
  final Map<String, List<String>> order;

  /// Rang de [name] dans tout le classement de la ligue [leagueKey], ou
  /// `null`.
  ///
  /// Sans classement complet (ancienne méta), rang dans le top de la ligue.
  int? fullRankOf(String name, String leagueKey) {
    final names = order[leagueKey];
    if (names != null) {
      final index = (_indexes[this] ??= <String, Map<String, int>>{})
          .putIfAbsent(leagueKey, () {
        final map = <String, int>{};
        for (var i = 0; i < names.length; i++) {
          map.putIfAbsent(names[i], () => i + 1);
        }
        return map;
      });
      return index[name];
    }
    for (final league in MetaLeague.values) {
      if (league.key != leagueKey) continue;
      for (final e in leagues[league] ?? const <MetaEntry>[]) {
        if (e.name == name) return e.rank;
      }
    }
    return null;
  }

  /// Nombre de Pokémon de tout le classement de [leagueKey], ou `null` sans
  /// classement complet.
  int? rankedCount(String leagueKey) => order[leagueKey]?.length;

  /// Index nom → rang de chaque classement complet, calculé à la demande.
  static final Expando<Map<String, Map<String, int>>> _indexes =
      Expando<Map<String, Map<String, int>>>('classements');

  /// Lit `meta.json` produit par `tool/build_meta.py`.
  ///
  /// Lève une [FormatException] si le contenu est illisible.
  factory MetaSnapshot.fromJson(String source) {
    try {
      final root = jsonDecode(source) as Map<String, dynamic>;
      final leaguesRaw = root['leagues'] as Map<String, dynamic>;
      final orderRaw = root['order'] as Map<String, dynamic>?;
      return MetaSnapshot(
        updated: root['updated'] as String,
        order: <String, List<String>>{
          if (orderRaw != null)
            for (final MapEntry(:key, :value) in orderRaw.entries)
              key: <String>[for (final n in value as List<dynamic>) n as String],
        },
        cups: <MetaCup>[
          for (final raw in (root['cups'] as List<dynamic>?) ?? const <dynamic>[])
            _cup(raw as Map<String, dynamic>),
        ],
        leagues: <MetaLeague, List<MetaEntry>>{
          for (final league in MetaLeague.values)
            league: <MetaEntry>[
              for (final raw in (leaguesRaw[league.key] as List<dynamic>?) ??
                  const <dynamic>[])
                _entry(raw as Map<String, dynamic>),
            ],
        },
      );
    } on FormatException {
      rethrow;
    } on Object catch (e) {
      throw FormatException('méta illisible : $e');
    }
  }

  /// Date de mise à jour au format ISO (`2026-11-24`).
  final String updated;

  /// Classement de chaque ligue.
  final Map<MetaLeague, List<MetaEntry>> leagues;

  /// Date de mise à jour au format français (`24/11/2026`).
  String get updatedFr {
    final parts = updated.split('-');
    if (parts.length != 3) return updated;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }

  /// Attaques recommandées (immédiate puis chargées) pour l'espèce
  /// [speciesName] dans la ligue de clé [leagueKey] (`great`, `ultra`,
  /// `master`) : la forme obscure si [shadow], sinon la forme normale, à
  /// défaut l'autre. Vide si l'espèce n'est pas dans le classement.
  List<String> movesetFor(
    String speciesName,
    String leagueKey, {
    bool shadow = false,
  }) {
    final league = MetaLeague.fromKey(leagueKey);
    final pick =
        league == null ? null : entryFor(speciesName, league, shadow: shadow);
    if (pick == null) return const <String>[];
    return <String>[pick.fast.id, for (final c in pick.charged) c.id];
  }

  /// Entrée de [speciesName] dans [league] : la forme obscure si [shadow] et
  /// qu'elle est classée, sinon la première forme classée ; `null` si
  /// l'espèce n'est pas dans cette méta.
  MetaEntry? entryFor(
    String speciesName,
    MetaLeague league, {
    bool shadow = false,
  }) {
    final matches = <MetaEntry>[
      for (final e in leagues[league] ?? const <MetaEntry>[])
        if (e.species == speciesName) e,
    ];
    if (matches.isEmpty) return null;
    return matches.firstWhere(
      (e) => e.shadow == shadow,
      orElse: () => matches.first,
    );
  }

  /// Comme [movesetFor] dans la ligue [leagueKey] ; si l'espèce n'y est pas
  /// classée (ou en ligue mini, sans méta), prend la première ligue où elle
  /// l'est : super, hyper, master, puis leurs variantes méga.
  List<String> movesetForAnyLeague(
    String speciesName,
    String leagueKey, {
    bool shadow = false,
  }) {
    for (final key in <String>[
      leagueKey,
      for (final l in MetaLeague.values) l.key,
    ]) {
      final moves = movesetFor(speciesName, key, shadow: shadow);
      if (moves.isNotEmpty) return moves;
    }
    return const <String>[];
  }

  /// Vrai si cette méta est plus récente que [other].
  bool isNewerThan(MetaSnapshot other) => updated.compareTo(other.updated) > 0;
}

MetaEntry _entry(Map<String, dynamic> raw) => MetaEntry(
      rank: raw['rank'] as int,
      name: raw['name'] as String,
      species: raw['species'] as String?,
      shadow: raw['shadow'] as bool? ?? false,
      types: _types(raw['types'] as List<dynamic>),
      score: (raw['score'] as num?)?.toDouble(),
      fast: _move(raw['fast'] as Map<String, dynamic>),
      charged: <MetaMove>[
        for (final m in raw['charged'] as List<dynamic>)
          _move(m as Map<String, dynamic>),
      ],
      bestMatchups: _strings(raw['bestMatchups']),
      worstMatchups: _strings(raw['worstMatchups']),
      roles: RoleScores.fromJson(raw['roles']),
    );

MetaCup _cup(Map<String, dynamic> raw) => MetaCup(
      key: raw['key'] as String,
      title: raw['title'] as String,
      cp: (raw['cp'] as num).toInt(),
      current: raw['current'] as bool? ?? false,
      rules: _strings(raw['rules']),
      entries: <MetaEntry>[
        for (final e in raw['entries'] as List<dynamic>)
          _entry(e as Map<String, dynamic>),
      ],
      order: _strings(raw['order']),
    );

MetaMove _move(Map<String, dynamic> raw) => MetaMove(
      id: raw['id'] as String,
      nameFr: raw['name'] as String,
      type: PokeType.fromId(raw['type'] as String) ?? PokeType.normal,
      power: (raw['power'] as num?)?.toInt() ?? 0,
      elite: raw['elite'] as bool? ?? false,
    );

List<PokeType> _types(List<dynamic> raw) => <PokeType>[
      for (final id in raw)
        if (PokeType.fromId(id as String) != null) PokeType.fromId(id)!,
    ];

List<String> _strings(Object? raw) => <String>[
      for (final v in (raw as List<dynamic>?) ?? const <dynamic>[]) v as String,
    ];

/// Filtre la liste méta. Les critères se combinent (ET) ; dans [types],
/// [moveTypes] et [roles], un seul choix suffit (OU). [moveTypes] porte sur
/// les attaques recommandées (immédiate ou chargées), [roles] sur les deux
/// meilleurs rôles PvPoke ([matchesRoles]) ; [keep] ajoute un critère libre
/// (par exemple : possédé dans cette ligue).
List<MetaEntry> filterMeta(
  Iterable<MetaEntry> entries, {
  String query = '',
  Set<PokeType> types = const <PokeType>{},
  Set<PokeType> moveTypes = const <PokeType>{},
  Set<PokemonRole> roles = const <PokemonRole>{},
  bool Function(MetaEntry entry)? keep,
}) {
  final q = normalizeName(query);
  return <MetaEntry>[
    for (final e in entries)
      if ((q.isEmpty || normalizeName(e.name).contains(q)) &&
          (types.isEmpty || e.types.any(types.contains)) &&
          (moveTypes.isEmpty ||
              <MetaMove>[e.fast, ...e.charged]
                  .any((m) => moveTypes.contains(m.type))) &&
          matchesRoles(e.roles, roles) &&
          (keep == null || keep(e)))
        e,
  ];
}

/// Ligne de la pastille pour les [megas] d'une espèce dans la ligue méga de
/// même limite que [league] : « Master méga : Méga-Dracaufeu X n° 4 ·
/// Méga-Dracaufeu Y hors top » ; `null` sans méga, sans méta ou en Mini.
String? megaLine(MetaSnapshot? meta, List<Species> megas, League league) {
  final base = MetaLeague.fromKey(league.key);
  if (meta == null || megas.isEmpty || base == null) return null;
  final board = base.mega;
  final parts = <String>[
    for (final m in megas)
      switch (meta.entryFor(m.nameFr, board)) {
        final e? => '${m.nameFr} n° ${e.rank}',
        null => '${m.nameFr} hors top',
      },
  ];
  return '${board.label} : ${parts.join(' · ')}';
}
