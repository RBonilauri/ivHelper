import 'duel.dart';
import 'moves.dart';
import 'poke_type.dart';

/// Étiquette d'une attaque : sa catégorie PvPoke ou sa place par rapport aux
/// types du Pokémon (même type, couverture).
class MoveTag {
  /// Crée une étiquette.
  const MoveTag(this.key, this.label, this.explanation);

  /// Clé stable (clés de widgets).
  final String key;

  /// Nom affiché.
  final String label;

  /// Phrase d'explication, dans le détail de l'attaque.
  final String explanation;
}

/// Catégories PvPoke (`archetype`) traduites, avec leur explication.
const Map<String, (String, String)> _archetypes = <String, (String, String)>{
  'Nuke': (
    'Nuke',
    'Gros dégâts pour beaucoup d\'énergie : à garder pour un adversaire '
        'sans bouclier ou pour achever.',
  ),
  'Spam/Bait': (
    'Appât',
    'Peu chère : lancée souvent pour faire tomber les boucliers et mettre '
        'la pression.',
  ),
  'High Energy': (
    'Coûteuse',
    'Très chère en énergie : longue à charger, à lancer quand l\'adversaire '
        'n\'a plus de bouclier.',
  ),
  'General': (
    'Polyvalente',
    'Coût et dégâts moyens : utile dans la plupart des situations.',
  ),
  'Debuff': (
    'Affaiblissement',
    'Baisse l\'attaque ou la défense de l\'adversaire.',
  ),
  'Debuff Spam': (
    'Appât affaiblissant',
    'Peu chère et baisse les stats adverses : idéale contre les boucliers.',
  ),
  'Debuff Nuke': (
    'Nuke affaiblissante',
    'Gros dégâts, et baisse les stats de l\'adversaire.',
  ),
  'High Energy Debuff': (
    'Coûteuse affaiblissante',
    'Très chère, mais baisse les stats de l\'adversaire.',
  ),
  'Boost': ('Renfort', 'Augmente ton attaque ou ta défense.'),
  'Boost Spam': (
    'Appât renforçant',
    'Peu chère et augmente tes stats à chaque lancer.',
  ),
  'Boost Nuke': ('Nuke renforçante', 'Gros dégâts, et augmente tes stats.'),
  'High Energy Boost': (
    'Coûteuse renforçante',
    'Très chère, mais augmente tes stats.',
  ),
  'Self-Debuff': (
    'Contrecoup',
    'Baisse tes propres stats : à garder pour la fin du combat.',
  ),
  'Self-Debuff Nuke': (
    'Nuke à contrecoup',
    'Très puissante mais baisse tes stats (comme Surpuissance) : à garder '
        'pour achever.',
  ),
  'Self-Debuff Spam': (
    'Appât à contrecoup',
    'Peu chère mais baisse tes stats (comme Psycho Boost).',
  ),
  'Fast Charge': (
    'Charge rapide',
    'Rapporte beaucoup d\'énergie : charge vite les attaques chargées.',
  ),
  'Heavy Damage': (
    'Gros dégâts',
    'Fait beaucoup de dégâts mais charge lentement l\'énergie.',
  ),
  'Multipurpose': (
    'Équilibrée',
    'Bon compromis entre dégâts et énergie.',
  ),
  'Low Quality': ('Faible', 'Peu de dégâts et peu d\'énergie.'),
};

/// Étiquettes de [move] pour un Pokémon de [types] : catégorie PvPoke
/// traduite (si connue), puis « Même type » ou « Couverture ».
List<MoveTag> moveTags(Move move, List<PokeType> types) {
  final archetype = move.archetype;
  final known = archetype == null ? null : _archetypes[archetype];
  return <MoveTag>[
    if (archetype != null)
      MoveTag(
        'archetype',
        known?.$1 ?? archetype,
        known?.$2 ?? 'Catégorie donnée par PvPoke.',
      ),
    if (types.contains(move.type))
      const MoveTag(
        'stab',
        'Même type',
        'Du même type que ce Pokémon : dégâts ×1,2.',
      )
    else
      const MoveTag(
        'coverage',
        'Couverture',
        'D\'un autre type que ce Pokémon : elle touche des adversaires que '
            'ses attaques de même type touchent mal, sans le bonus ×1,2.',
      ),
  ];
}

/// Dégâts de base par point d'énergie d'une attaque chargée (bonus de même
/// type compris), ou `null` sans coût connu.
double? damagePerEnergy(Move move, List<PokeType> types) =>
    move.isFast || move.energy <= 0
        ? null
        : moveDamage(move, types) / move.energy;

/// Dégâts de base par tour (0,5 s) d'une attaque immédiate (bonus de même
/// type compris).
double? damagePerTurn(Move move, List<PokeType> types) =>
    !move.isFast || move.turns <= 0 ? null : moveDamage(move, types) / move.turns;

/// Énergie rapportée par tour (0,5 s) d'une attaque immédiate, ou `null`
/// sans énergie connue.
double? energyPerTurn(Move move) => !move.isFast || move.energyGain <= 0
    ? null
    : move.energyGain / move.turns;

/// Durée d'une attaque immédiate en secondes (0,5 s par tour).
double durationSeconds(Move move) => move.turns * 0.5;
