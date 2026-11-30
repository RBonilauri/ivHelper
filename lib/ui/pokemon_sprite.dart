import 'package:material_ui/material_ui.dart';

import '../core/species_repository.dart';
import '../core/sprite.dart';

/// Icône du jeu d'une espèce (shiny si demandé et disponible), téléchargée à
/// l'affichage ; une Poké Ball grise la remplace sans icône, sans espèce ou
/// hors ligne.
class PokemonSprite extends StatelessWidget {
  /// Crée l'icône de [species] en [size] × [size].
  const PokemonSprite(
    this.species, {
    super.key,
    this.size = 40,
    this.shiny = false,
    this.imageKey,
  });

  /// Espèce, ou `null` (Poké Ball).
  final Species? species;

  /// Côté en dp.
  final double size;

  /// Vrai pour l'icône shiny (si le jeu en a une).
  final bool shiny;

  /// Clé de l'image, pour les tests.
  final Key? imageKey;

  @override
  Widget build(BuildContext context) {
    final placeholder = SizedBox(
      width: size,
      height: size,
      child: Icon(
        Icons.catching_pokemon,
        size: size * 0.5,
        color: Theme.of(context)
            .colorScheme
            .onSurfaceVariant
            .withValues(alpha: 0.4),
      ),
    );
    final s = species;
    final url =
        s == null ? null : spriteUrl(s, shiny: shiny) ?? spriteUrl(s);
    if (url == null) return placeholder;
    return Image.network(
      url,
      key: imageKey,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      // Une icône de 256 px suffit à 2× la taille affichée.
      cacheWidth: (size * 3).round(),
      errorBuilder: (_, __, ___) => placeholder,
      semanticLabel: s?.nameFr,
    );
  }
}
