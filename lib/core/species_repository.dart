import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'evolution.dart';
import 'poke_type.dart';
import 'stats.dart';

/// Une espèce (ou une forme régionale) avec ses stats de base, ses types et
/// ses attaques possibles.
class Species {
  /// Crée une espèce.
  const Species({
    required this.dex,
    required this.nameFr,
    required this.base,
    this.types = const <PokeType>[],
    this.fastMoves = const <String>[],
    this.chargedMoves = const <String>[],
    this.eliteMoves = const <String>[],
    this.familyId,
    this.stage = 0,
    this.megaOf,
    this.evolutions = const <Evolution>[],
    this.megaEnergy,
    this.megaEnergyNext,
    this.megaMove,
    this.thirdMoveDust,
    this.thirdMoveCandy,
    this.buddyDistance,
    this.sprite,
    this.spriteShiny = true,
  });

  /// Icône du jeu (« pm52.fALOLA », dépôt PokeMiners pogo_assets), ou
  /// `null`.
  final String? sprite;

  /// Faux si le jeu n'a pas d'icône shiny pour cette espèce.
  final bool spriteShiny;

  /// Évolutions possibles dans le jeu, avec leur coût.
  final List<Evolution> evolutions;

  /// Pour une méga, énergie méga de la première méga-évolution.
  final int? megaEnergy;

  /// Pour une méga, énergie méga des méga-évolutions suivantes.
  final int? megaEnergyNext;

  /// Pour une méga, attaque que l'espèce de base doit connaître.
  final String? megaMove;

  /// Poussières pour débloquer la deuxième attaque chargée.
  final int? thirdMoveDust;

  /// Bonbons pour débloquer la deuxième attaque chargée.
  final int? thirdMoveCandy;

  /// Distance de copain pour un bonbon, en km.
  final double? buddyDistance;

  /// Pour une méga-évolution ou une primo-résurgence (« Méga-Dracaufeu X »),
  /// le nom de son espèce de base (« Dracaufeu ») ; `null` sinon.
  final String? megaOf;

  /// Vrai pour une méga-évolution ou une primo-résurgence.
  bool get isMega => megaOf != null;

  /// Numéro du Pokédex national.
  final int dex;

  /// Nom français, avec la forme régionale le cas échéant.
  final String nameFr;

  /// Stats de base de l'espèce.
  final BaseStats base;

  /// Un ou deux types.
  final List<PokeType> types;

  /// Identifiants des attaques immédiates possibles.
  final List<String> fastMoves;

  /// Identifiants des attaques chargées possibles.
  final List<String> chargedMoves;

  /// Identifiants des attaques d'événement (Élite) parmi les précédentes.
  final List<String> eliteMoves;

  /// Famille d'évolution (`FAMILY_ZUBAT`…), ou `null` si inconnue.
  final String? familyId;

  /// Stade d'évolution : 0 pour la forme de base, 1, 2…
  final int stage;

  /// Vrai si [moveId] est une attaque d'événement pour cette espèce.
  bool isElite(String moveId) => eliteMoves.contains(moveId);
}

List<String> _strings(Object? raw) =>
    <String>[for (final v in (raw as List<dynamic>?) ?? const <dynamic>[]) v as String];

/// Nœud de la ligne évolutive : une espèce, l'évolution qui y mène
/// (`null` pour le premier stade et les méga) et ses évolutions.
class EvolutionNode {
  /// Crée un nœud.
  const EvolutionNode({
    required this.species,
    this.via,
    this.children = const <EvolutionNode>[],
  });

  /// Espèce de ce stade.
  final Species species;

  /// Évolution qui y mène depuis le stade précédent.
  final Evolution? via;

  /// Stades suivants, puis méga-évolutions.
  final List<EvolutionNode> children;
}

/// Recherche d'espèces par nom (tolérante aux fautes) ou par numéro.
class SpeciesRepository {
  /// Crée un dépôt à partir de la liste [all], formes de base d'abord.
  SpeciesRepository(List<Species> all)
      : all = List<Species>.unmodifiable(all),
        _normalized = <String>[for (final s in all) _normalize(s.nameFr)];

  /// Lit la liste des espèces depuis un JSON produit par
  /// `tool/build_species.py`.
  factory SpeciesRepository.fromJson(String source) {
    final list = jsonDecode(source) as List<dynamic>;
    return SpeciesRepository(<Species>[
      for (final raw in list)
        Species(
          dex: (raw as Map<String, dynamic>)['dex'] as int,
          nameFr: raw['name'] as String,
          base: BaseStats(
            raw['atk'] as int,
            raw['def'] as int,
            raw['sta'] as int,
          ),
          types: <PokeType>[
            for (final id in _strings(raw['types']))
              if (PokeType.fromId(id) != null) PokeType.fromId(id)!,
          ],
          fastMoves: _strings(raw['fast']),
          chargedMoves: _strings(raw['charged']),
          eliteMoves: _strings(raw['elite']),
          familyId: raw['family'] as String?,
          stage: (raw['stage'] as int?) ?? 0,
          megaOf: raw['mega'] as String?,
          evolutions: <Evolution>[
            for (final e in (raw['evolutions'] as List<dynamic>?) ??
                const <dynamic>[])
              Evolution.fromJson(e as Map<String, dynamic>),
          ],
          megaEnergy: raw['megaEnergy'] as int?,
          megaEnergyNext: raw['megaEnergyNext'] as int?,
          megaMove: raw['megaMove'] as String?,
          thirdMoveDust: raw['thirdMoveDust'] as int?,
          thirdMoveCandy: raw['thirdMoveCandy'] as int?,
          buddyDistance: (raw['buddyDistance'] as num?)?.toDouble(),
          sprite: raw['sprite'] as String?,
          spriteShiny: raw['spriteShiny'] != false,
        ),
    ]);
  }

  /// Charge `assets/species.json`.
  static Future<SpeciesRepository> load() async {
    return SpeciesRepository.fromJson(
      await rootBundle.loadString('assets/species.json'),
    );
  }

  /// Toutes les espèces connues.
  final List<Species> all;

  final List<String> _normalized;

  /// Membres de la famille d'évolution de [species], du premier stade au
  /// dernier, sans les méga-évolutions (une méga renvoie la famille de son
  /// espèce de base) ; l'espèce seule si sa famille est inconnue.
  List<Species> familyOf(Species species) {
    final base = baseOf(species);
    final id = base.familyId;
    if (id == null) return <Species>[base];
    final members = <Species>[
      for (final s in all)
        if (s.familyId == id && !s.isMega) s,
    ]..sort((a, b) {
        final byStage = a.stage.compareTo(b.stage);
        return byStage != 0 ? byStage : a.dex.compareTo(b.dex);
      });
    return members;
  }

  /// Ligne évolutive de [species], depuis son premier stade, avec les
  /// méga-évolutions en fin de branche.
  ///
  /// Suit les évolutions forme par forme : la ligne de Persian d'Alola
  /// part de Miaouss d'Alola et ne contient pas Persian. Pour une méga, la
  /// ligne de son espèce de base.
  EvolutionNode evolutionLine(Species species) {
    var root = baseOf(species);
    final seen = <String>{root.nameFr};
    while (true) {
      final parent = _parentOf(root);
      if (parent == null || !seen.add(parent.nameFr)) break;
      root = parent;
    }
    return _node(root, null, <String>{});
  }

  /// Espèce exactement nommée [name] (sans tolérance aux fautes), ou
  /// `null`.
  Species? exact(String name) {
    for (final s in all) {
      if (s.nameFr == name) return s;
    }
    return null;
  }

  /// Stade précédent de [species] (hors méga), ou `null`.
  Species? _parentOf(Species species) {
    for (final s in all) {
      if (s.isMega) continue;
      if (s.evolutions.any((e) => e.to == species.nameFr)) return s;
    }
    return null;
  }

  EvolutionNode _node(Species species, Evolution? via, Set<String> seen) {
    seen.add(species.nameFr);
    return EvolutionNode(
      species: species,
      via: via,
      children: <EvolutionNode>[
        for (final e in species.evolutions)
          if (exact(e.to) case final next? when !seen.contains(next.nameFr))
            _node(next, e, seen),
        for (final m in megasOf(species)) EvolutionNode(species: m),
      ],
    );
  }

  /// Méga-évolutions de [species] (vide pour une méga ou une espèce sans
  /// méga).
  List<Species> megasOf(Species species) => <Species>[
        for (final s in all)
          if (s.megaOf == species.nameFr) s,
      ];

  /// Espèce de base d'une méga-évolution ; [species] elle-même sinon.
  Species baseOf(Species species) {
    final name = species.megaOf;
    if (name == null) return species;
    final i = _normalized.indexOf(_normalize(name));
    return i >= 0 ? all[i] : species;
  }

  /// Espèce de base portant le numéro [dex], ou `null` si inconnu.
  Species? findByDex(int dex) {
    for (final s in all) {
      if (s.dex == dex) return s;
    }
    return null;
  }

  /// Espèce dont le nom ressemble à [input], ou `null`.
  ///
  /// Ignore la casse et les accents ; tolère jusqu'à deux fautes de frappe sur
  /// les noms longs, une sur les noms moyens, aucune sur les noms courts.
  Species? findByName(String input) {
    final n = _normalize(input);
    if (n.isEmpty) return null;
    final exact = _normalized.indexOf(n);
    if (exact >= 0) return all[exact];
    final maxDistance = n.length >= 8 ? 2 : (n.length >= 5 ? 1 : 0);
    if (maxDistance == 0) return null;
    Species? best;
    var bestDistance = maxDistance + 1;
    for (var i = 0; i < all.length; i++) {
      final d = _distance(n, _normalized[i]);
      if (d < bestDistance) {
        best = all[i];
        bestDistance = d;
      }
    }
    return best;
  }

  /// Espèces proposées pour [input] : noms commençant par la saisie, puis la
  /// contenant, puis proches par la distance d'édition, au plus [max].
  List<Species> suggest(String input, {int max = 5}) {
    final n = _normalize(input);
    if (n.isEmpty) return const <Species>[];
    final starts = <int>[];
    final contains = <int>[];
    final close = <MapEntry<int, int>>[];
    for (var i = 0; i < all.length; i++) {
      final name = _normalized[i];
      if (name.startsWith(n)) {
        starts.add(i);
      } else if (name.contains(n)) {
        contains.add(i);
      } else {
        final d = _distance(n, name);
        if (d <= 2) close.add(MapEntry<int, int>(i, d));
      }
    }
    close.sort((a, b) => a.value.compareTo(b.value));
    final ordered = <int>[...starts, ...contains, ...close.map((e) => e.key)];
    return <Species>[for (final i in ordered.take(max)) all[i]];
  }

  /// Espèce désignée par [input], numéro du Pokédex ou nom, ou `null`.
  Species? lookup(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final dex = int.tryParse(text);
    if (dex != null) return findByDex(dex);
    return findByName(text);
  }
}

const Map<String, String> _fold = <String, String>{
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'á': 'a',
  'ã': 'a',
  'å': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'í': 'i',
  'ì': 'i',
  'ô': 'o',
  'ö': 'o',
  'ó': 'o',
  'ò': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ú': 'u',
  'ÿ': 'y',
  'ñ': 'n',
  'œ': 'oe',
  'æ': 'ae',
  '♀': 'f',
  '♂': 'm',
};

String _normalize(String input) {
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    final ch = String.fromCharCode(rune);
    final mapped = _fold[ch] ?? ch;
    for (final unit in mapped.codeUnits) {
      final isDigit = unit >= 0x30 && unit <= 0x39;
      final isLetter = unit >= 0x61 && unit <= 0x7a;
      if (isDigit || isLetter) buffer.writeCharCode(unit);
    }
  }
  return buffer.toString();
}

int _distance(String a, String b) {
  if (a == b) return 0;
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0);
    current[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var best = previous[j] + 1;
      if (current[j - 1] + 1 < best) best = current[j - 1] + 1;
      if (previous[j - 1] + cost < best) best = previous[j - 1] + cost;
      current[j] = best;
    }
    previous = current;
  }
  return previous[b.length];
}

/// Nom en minuscules, sans accents ni espaces superflus, pour comparer et
/// filtrer.
String normalizeName(String input) => _normalize(input);
