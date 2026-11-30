import 'package:material_ui/material_ui.dart';

/// Onglet Outils : table des types, chaînes de recherche, superposition et
/// réglages, en grandes cartes.
class ToolsScreen extends StatelessWidget {
  /// Crée l'onglet.
  const ToolsScreen({
    super.key,
    required this.onOpenTypes,
    required this.onOpenSearch,
    required this.onStartOverlay,
    required this.onOpenSettings,
  });

  /// Ouvre la table des types.
  final VoidCallback onOpenTypes;

  /// Ouvre les chaînes de recherche.
  final VoidCallback onOpenSearch;

  /// Lance la pastille.
  final VoidCallback onStartOverlay;

  /// Ouvre le menu des réglages, du compte et des mises à jour.
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Outils')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _ToolCard(
              key: const ValueKey<String>('tool-overlay'),
              icon: Icons.picture_in_picture_alt,
              color: const Color(0xFFF2B800),
              title: 'Superposition',
              subtitle:
                  'Pastille par-dessus Pokémon GO : lit l\'écran et donne le rang',
              onTap: onStartOverlay,
            ),
            _ToolCard(
              key: const ValueKey<String>('tool-search'),
              icon: Icons.manage_search,
              color: const Color(0xFF2F7DE1),
              title: 'Chaînes de recherche',
              subtitle:
                  'Texte à coller dans Pokémon GO pour trouver tes candidats',
              onTap: onOpenSearch,
            ),
            _ToolCard(
              key: const ValueKey<String>('tool-types'),
              icon: Icons.grid_view,
              color: const Color(0xFFE5578B),
              title: 'Table des types',
              subtitle: 'Forces et faiblesses des 18 types',
              onTap: onOpenTypes,
            ),
            _ToolCard(
              key: const ValueKey<String>('tool-settings'),
              icon: Icons.tune,
              color: const Color(0xFF8E4FD1),
              title: 'Réglages',
              subtitle: 'Affichage, police, compte et mises à jour',
              onTap: onOpenSettings,
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
