import 'package:material_ui/material_ui.dart';

import '../state/collection_controller.dart';
import '../state/meta_controller.dart';
import '../state/team_controller.dart';

/// Simulation de combat (squelette).
class BattleScreen extends StatelessWidget {
  /// Crée l'écran.
  const BattleScreen({
    super.key,
    required this.team,
    required this.collection,
    required this.meta,
  });

  /// Ton équipe.
  final TeamController team;

  /// Collection (IV des Pokémon importés).
  final CollectionController collection;

  /// Méta PvPoke (adversaires).
  final MetaController meta;

  @override
  Widget build(BuildContext context) => const Scaffold();
}
