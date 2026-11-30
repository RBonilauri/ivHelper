import 'duel.dart';
import 'league.dart';
import 'species_repository.dart';
import 'stats.dart';

/// Évolution d'une espèce vers une autre, avec son coût et ses conditions
/// (données du jeu, `tool/build_species.py`).
class Evolution {
  /// Crée une évolution vers [to].
  const Evolution({
    required this.to,
    this.candy,
    this.candyPurified,
    this.item,
    this.itemCount,
    this.lure,
    this.tradeFree = false,
    this.buddyKm,
    this.buddy = false,
    this.time,
    this.gender,
    this.upsideDown = false,
    this.move,
    this.quest,
  });

  /// Lit une évolution de `species.json`.
  factory Evolution.fromJson(Map<String, dynamic> json) => Evolution(
        to: json['to'] as String,
        candy: json['candy'] as int?,
        candyPurified: json['candyPurified'] as int?,
        item: json['item'] as String?,
        itemCount: json['itemCount'] as int?,
        lure: json['lure'] as String?,
        tradeFree: json['tradeFree'] == true,
        buddyKm: (json['buddyKm'] as num?)?.toDouble(),
        buddy: json['buddy'] == true,
        time: json['time'] as String?,
        gender: json['gender'] as String?,
        upsideDown: json['upsideDown'] == true,
        move: json['move'] as String?,
        quest: json['quest'] as String?,
      );

  /// Nom de l'espèce obtenue.
  final String to;

  /// Bonbons nécessaires, ou `null` si inconnu (ou aucun).
  final int? candy;

  /// Bonbons pour un Pokémon purifié.
  final int? candyPurified;

  /// Objet d'évolution (« Roche Royale »).
  final String? item;

  /// Nombre d'objets s'il en faut plusieurs (Pièces de Mordudor).
  final int? itemCount;

  /// Module leurre près duquel évoluer.
  final String? lure;

  /// Vrai si l'évolution est gratuite après un échange.
  final bool tradeFree;

  /// Distance à parcourir en copain, en km.
  final double? buddyKm;

  /// Vrai s'il doit être le copain.
  final bool buddy;

  /// Moment : `day`, `night`, `dusk` ou `fullMoon`.
  final String? time;

  /// Sexe exigé : `male` ou `female`.
  final String? gender;

  /// Vrai s'il faut tenir le téléphone à l'envers.
  final bool upsideDown;

  /// Attaque qu'il doit connaître.
  final String? move;

  /// Quête à accomplir (« Attraper 30 Pokémon Poison »).
  final String? quest;

  /// « 50 bonbons », ou `null` si le coût est inconnu.
  String? get candyLabel {
    final n = candy;
    return n == null ? null : _candies(n);
  }

  /// Objet, conditions, quête puis remarques, en français.
  List<String> get details {
    final item = this.item;
    final count = itemCount;
    final km = buddyKm;
    final purified = candyPurified;
    return <String>[
      if (item != null) count != null && count > 1 ? '$item ×$count' : item,
      if (lure != null) lure!,
      if (gender == 'male') 'Mâle',
      if (gender == 'female') 'Femelle',
      if (time == 'day') 'De jour',
      if (time == 'night') 'De nuit',
      if (time == 'dusk') 'Au crépuscule',
      if (time == 'fullMoon') 'Pleine lune',
      if (km != null) 'Copain : ${_km(km)} km' else if (buddy) 'En copain',
      if (upsideDown) 'Téléphone à l\'envers',
      if (move != null) 'Avec l\'attaque $move',
      if (quest != null) quest!,
      if (purified != null) 'Purifié : ${_candies(purified)}',
      if (tradeFree) 'Gratuit après un échange',
    ];
  }
}

String _candies(int n) => n > 1 ? '$n bonbons' : '$n bonbon';

/// « 10 », « 2,5 ».
String _km(double km) => km == km.roundToDouble()
    ? km.toInt().toString()
    : km.toString().replaceAll('.', ',');

/// PC avec des IV parfaits (15/15/15, 4★) au niveau [level].
int maxCp(Species species, double level) =>
    computeCp(species.base, const Iv(15, 15, 15), level);

/// Meilleurs IV d'une espèce dans une ligue (rang 1, niveau 50 au plus).
class LeagueBest {
  /// Crée le résultat.
  const LeagueBest({
    required this.iv,
    required this.level,
    required this.cp,
    required this.atk,
    required this.def,
    required this.hp,
  });

  /// IV du rang 1.
  final Iv iv;

  /// Niveau atteint sous la limite.
  final double level;

  /// PC à ce niveau.
  final int cp;

  /// Attaque réelle.
  final double atk;

  /// Défense réelle.
  final double def;

  /// PV.
  final int hp;
}

/// Rang 1 d'IV de [species] dans [league] (comme `buildRankTable` : produit
/// de stats, puis PC, puis IV), au plus haut niveau sous la limite, 50 au
/// plus.
LeagueBest leagueBest(Species species, League league) {
  final base = species.base;
  final (iv, level) = bestIvUnderCap(base, league.cpCap);
  final m = cpm(level);
  return LeagueBest(
    iv: iv,
    level: level,
    cp: computeCp(base, iv, level),
    atk: (base.atk + iv.atk) * m,
    def: (base.def + iv.def) * m,
    hp: computeHp(base, iv, level),
  );
}
