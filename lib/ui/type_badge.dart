import 'package:material_ui/material_ui.dart';

import '../core/poke_type.dart';

/// Couleur associée à chaque type.
const Map<PokeType, Color> typeColors = <PokeType, Color>{
  PokeType.normal: Color(0xFF9099A1),
  PokeType.fire: Color(0xFFFF9C54),
  PokeType.water: Color(0xFF4D90D5),
  PokeType.grass: Color(0xFF63BB5B),
  PokeType.electric: Color(0xFFF3D23B),
  PokeType.ice: Color(0xFF74CEC0),
  PokeType.fighting: Color(0xFFCE4069),
  PokeType.poison: Color(0xFFAB6AC8),
  PokeType.ground: Color(0xFFD97746),
  PokeType.flying: Color(0xFF8FA8DD),
  PokeType.psychic: Color(0xFFF97176),
  PokeType.bug: Color(0xFF90C12C),
  PokeType.rock: Color(0xFFC7B78B),
  PokeType.ghost: Color(0xFF5269AC),
  PokeType.dragon: Color(0xFF0A6DC4),
  PokeType.dark: Color(0xFF5A5366),
  PokeType.steel: Color(0xFF5A8EA1),
  PokeType.fairy: Color(0xFFEC8FE6),
};

/// Pictogramme associé à chaque type.
const Map<PokeType, IconData> typeIcons = <PokeType, IconData>{
  PokeType.normal: Icons.radio_button_unchecked,
  PokeType.fire: Icons.local_fire_department,
  PokeType.water: Icons.water_drop,
  PokeType.grass: Icons.eco,
  PokeType.electric: Icons.bolt,
  PokeType.ice: Icons.ac_unit,
  PokeType.fighting: Icons.sports_mma,
  PokeType.poison: Icons.science,
  PokeType.ground: Icons.terrain,
  PokeType.flying: Icons.air,
  PokeType.psychic: Icons.psychology,
  PokeType.bug: Icons.bug_report,
  PokeType.rock: Icons.landscape,
  PokeType.ghost: Icons.nights_stay,
  PokeType.dragon: Icons.cyclone,
  PokeType.dark: Icons.dark_mode,
  PokeType.steel: Icons.hexagon_outlined,
  PokeType.fairy: Icons.auto_awesome,
};

/// Pastille ronde d'un type : couleur du type, pictogramme blanc, anneau
/// optionnel (vert pour une force, rouge pour une faiblesse).
class TypeBadge extends StatelessWidget {
  /// Crée la pastille du type [type].
  const TypeBadge(this.type, {super.key, this.size = 36, this.ring});

  /// Type représenté.
  final PokeType type;

  /// Diamètre en pixels logiques.
  final double size;

  /// Couleur de l'anneau, ou `null` pour un anneau blanc discret.
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final color = typeColors[type]!;
    final light = Color.lerp(color, Colors.white, 0.35)!;
    return Tooltip(
      message: type.nameFr,
      child: Semantics(
        label: type.nameFr,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[light, color],
            ),
            border: Border.all(
              color: ring ?? Colors.white.withValues(alpha: 0.85),
              width: size / 14,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: color.withValues(alpha: 0.45),
                blurRadius: size / 6,
                offset: Offset(0, size / 18),
              ),
            ],
          ),
          child: ExcludeSemantics(
            child: Icon(
              typeIcons[type],
              color: Colors.white,
              size: size * 0.55,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastille de type suivie de son nom.
class TypeChip extends StatelessWidget {
  /// Crée l'étiquette du type [type], avec un multiplicateur [factor] facultatif.
  const TypeChip(this.type, {super.key, this.factor});

  /// Type représenté.
  final PokeType type;

  /// Multiplicateur affiché après le nom, ou `null`.
  final double? factor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = factor;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(2, 2, 10, 2),
      decoration: BoxDecoration(
        color: typeColors[type]!.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(child: TypeBadge(type, size: 24)),
          const SizedBox(width: 6),
          Text(
            f == null ? type.nameFr : '${type.nameFr} ${formatFactor(f)}',
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

/// Multiplicateur arrondi à deux décimales, avec une virgule : « ×1,6 ».
String formatFactor(double value) {
  final rounded = (value * 100).round() / 100;
  var text = rounded.toStringAsFixed(2);
  text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '×${text.replaceAll('.', ',')}';
}

/// Fond teinté par le premier de [types], adouci pour garder le texte lisible.
Color typeTint(BuildContext context, List<PokeType> types) {
  final scheme = Theme.of(context).colorScheme;
  if (types.isEmpty) return scheme.surfaceContainerHighest;
  final dark = Theme.of(context).brightness == Brightness.dark;
  return Color.lerp(scheme.surface, typeColors[types.first], dark ? 0.32 : 0.26)!;
}

/// Deux types distincts d'un Pokémon à double type, sinon `null`.
(PokeType, PokeType)? _dual(List<PokeType> types) =>
    types.length > 1 && types[0] != types[1] ? (types[0], types[1]) : null;

/// Couleur de bordure d'un type : sa couleur, à moitié transparente.
Color _borderOf(PokeType type) => typeColors[type]!.withValues(alpha: 0.6);

/// Fond d'un Pokémon à double type (1.3.12, demandé par Pickles) : dégradé du
/// fond teinté du premier type ([typeTint]) vers celui du second, du coin
/// haut gauche au coin bas droit. `null` pour un seul type.
Gradient? typeGradient(BuildContext context, List<PokeType> types) {
  final dual = _dual(types);
  if (dual == null) return null;
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      typeTint(context, <PokeType>[dual.$1]),
      typeTint(context, <PokeType>[dual.$2]),
    ],
  );
}

/// Forme d'une carte teintée par type, arrondie à [radius] : [side] si donné
/// (bordure dorée d'un rang 1, jaune d'un Pokémon possédé), sinon une bordure
/// en dégradé des deux types, sinon de la couleur du type.
ShapeBorder typeShape(
  BuildContext context,
  List<PokeType> types, {
  required double radius,
  BorderSide? side,
}) {
  final shape = BorderRadius.circular(radius);
  if (side != null) {
    return RoundedRectangleBorder(borderRadius: shape, side: side);
  }
  final dual = _dual(types);
  if (dual != null) {
    return GradientOutlineBorder(
      borderRadius: shape,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[_borderOf(dual.$1), _borderOf(dual.$2)],
      ),
    );
  }
  return RoundedRectangleBorder(
    borderRadius: shape,
    side: BorderSide(
      color: types.isEmpty
          ? Theme.of(context).colorScheme.outlineVariant
          : _borderOf(types.first),
    ),
  );
}

/// Bordure arrondie dont le trait est peint en dégradé.
class GradientOutlineBorder extends RoundedRectangleBorder {
  /// Crée la bordure.
  const GradientOutlineBorder({
    required this.gradient,
    super.borderRadius,
    this.width = 1,
  });

  /// Dégradé du trait.
  final Gradient gradient;

  /// Épaisseur du trait.
  final double width;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  GradientOutlineBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) =>
      GradientOutlineBorder(
        gradient: gradient,
        borderRadius: borderRadius ?? this.borderRadius,
        width: side?.width ?? width,
      );

  @override
  GradientOutlineBorder scale(double t) => GradientOutlineBorder(
        gradient: gradient,
        borderRadius: borderRadius * t,
        width: width * t,
      );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => t < 0.5 ? a : this;

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => t < 0.5 ? this : b;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final outer = borderRadius.resolve(textDirection).toRRect(rect);
    canvas.drawDRRect(
      outer,
      outer.deflate(width),
      Paint()..shader = gradient.createShader(rect),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GradientOutlineBorder &&
      other.gradient == gradient &&
      other.width == width &&
      other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(gradient, width, borderRadius);
}

/// Fond en dégradé des deux types sous [child] pour un double type ; [child]
/// seul sinon (le fond de la carte, [typeTint], suffit). À placer dans un
/// `Material` (une carte) : l'effet du toucher reste visible par-dessus.
class TypeTinted extends StatelessWidget {
  /// Crée le fond.
  const TypeTinted({required this.types, required this.child, super.key});

  /// Types du Pokémon.
  final List<PokeType> types;

  /// Contenu.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gradient = typeGradient(context, types);
    if (gradient == null) return child;
    return Ink(decoration: BoxDecoration(gradient: gradient), child: child);
  }
}

/// Carte teintée par les types d'un Pokémon : fond du type, en dégradé pour
/// un double type, et bordure assortie ([typeShape]). Sans type, carte
/// ordinaire bordée de gris.
class TypeCard extends StatelessWidget {
  /// Crée la carte.
  const TypeCard({
    required this.types,
    required this.child,
    this.radius = 16,
    this.side,
    this.margin,
    super.key,
  });

  /// Types du Pokémon.
  final List<PokeType> types;

  /// Rayon des coins.
  final double radius;

  /// Bordure imposée (rang 1, Pokémon possédé), sinon celle des types.
  final BorderSide? side;

  /// Marge autour de la carte.
  final EdgeInsetsGeometry? margin;

  /// Contenu.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: margin,
      color: types.isEmpty ? null : typeTint(context, types),
      clipBehavior: Clip.antiAlias,
      shape: typeShape(context, types, radius: radius, side: side),
      child: TypeTinted(types: types, child: child),
    );
  }
}

/// Fond d'une puce teintée par type : dégradé des deux types derrière [chip]
/// (dont le fond doit être transparent, voir [typeChipColor]).
class TypeChipTint extends StatelessWidget {
  /// Crée le fond.
  const TypeChipTint({required this.types, required this.chip, super.key});

  /// Types du Pokémon.
  final List<PokeType> types;

  /// Puce.
  final Widget chip;

  @override
  Widget build(BuildContext context) {
    final gradient = typeGradient(context, types);
    if (gradient == null) return chip;
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: gradient,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: chip,
    );
  }
}

/// Fond d'une puce teintée : transparent sur un dégradé ([TypeChipTint]),
/// sinon la teinte du type.
Color typeChipColor(BuildContext context, List<PokeType> types) =>
    typeGradient(context, types) == null
        ? typeTint(context, types)
        : Colors.transparent;
