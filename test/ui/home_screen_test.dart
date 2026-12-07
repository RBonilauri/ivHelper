import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/app.dart';
import 'package:ivhelper/core/moves.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/core/roles.dart';
import 'package:ivhelper/core/species_repository.dart';
import 'package:ivhelper/core/stats.dart';
import 'package:ivhelper/settings/settings_controller.dart';
import 'package:ivhelper/ui/search_field.dart';
import 'package:ivhelper/ui/type_badge.dart';

import '../support/fake_account_files.dart';
import '../support/fake_meta.dart';
import '../support/fake_overlay.dart';
import '../support/fake_update.dart';

SpeciesRepository _repository() => SpeciesRepository(const <Species>[
      Species(
        dex: 663,
        nameFr: 'Flambusard',
        base: BaseStats(176, 155, 186),
        types: <PokeType>[PokeType.fire, PokeType.flying],
        fastMoves: <String>['INCINERATE'],
        chargedMoves: <String>['BRAVE_BIRD'],
      ),
      Species(dex: 661, nameFr: 'Passerouge', base: BaseStats(95, 80, 128)),
    ]);

MoveBook _moves() => MoveBook(const <Move>[
      Move(
        id: 'INCINERATE',
        nameFr: 'Calcination',
        type: PokeType.fire,
        isFast: true,
        power: 20,
        energyGain: 20,
        turns: 5,
      ),
      Move(
        id: 'BRAVE_BIRD',
        nameFr: 'Rapace',
        type: PokeType.flying,
        isFast: false,
        power: 130,
        energy: 55,
        effects: <StatChange>[
          StatChange(target: StatTarget.self, defense: -3),
        ],
      ),
    ]);

Future<void> _pumpApp(
  WidgetTester tester, {
  String? meta,
  int currentBuild = 0,
  FakeAccountFiles? files,
  String? gameDataUpdated,
  FakeOverlayLauncher? overlay,
  FakeLaunchActions? launchActions,
  SpeciesRepository? repository,
}) async {
  tester.view.physicalSize = const Size(800, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    IvHelperApp(
      repository: repository ?? _repository(),
      moves: _moves(),
      settings: SettingsController(MemorySettingsStore()),
      metaSource: FakeMetaSource(local: meta ?? fakeMetaJson()),
      updateSource: FakeUpdateSource(latest: releaseJson(5)),
      overlayLauncher: overlay ?? FakeOverlayLauncher(),
      launchActions: launchActions,
      accountFiles: files ?? FakeAccountFiles(),
      currentBuild: currentBuild,
      gameDataUpdated: gameDataUpdated,
    ),
  );
}

/// Ouvre le détail de la chargée [moveId], vérifie ses compteurs avec
/// l'immédiate [fastId] et la légende, puis referme.
Future<void> _countsIn(
  WidgetTester tester,
  String moveId,
  String fastId,
  String counts,
) async {
  final line = find.byKey(ValueKey<String>('charge-bars-$moveId'));
  await tester.ensureVisible(line);
  await tester.tap(line);
  await tester.pumpAndSettle();
  expect(
    tester
        .widget<Text>(find.byKey(ValueKey<String>('move-counts-$fastId')))
        .data,
    counts,
  );
  expect(find.byKey(const ValueKey<String>('info-energy-count')),
      findsOneWidget);
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('l\'écran d\'accueil invite à saisir un Pokémon', (tester) async {
    await _pumpApp(tester);
    expect(find.text('ivHelper'), findsOneWidget);
    expect(find.text('Rang 2 246'), findsNothing);
  });

  testWidgets('saisir un nom affiche les résultats Super et Hyper',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    expect(find.text('Flambusard · n° 663'), findsOneWidget);
    expect(find.text('Rang 2 246'), findsOneWidget);
  });

  testWidgets('saisir un numéro de Pokédex fonctionne aussi', (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, '663');
    await tester.pumpAndSettle();
    expect(find.text('Flambusard · n° 663'), findsOneWidget);
  });

  testWidgets('un nom inconnu affiche un message sans résultat',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Zorglub');
    await tester.pumpAndSettle();
    expect(find.text('Espèce inconnue'), findsOneWidget);
    // Seul l'onglet « Rang » de la barre du bas : aucun résultat affiché.
    expect(
      find.textContaining('Rang').evaluate().length,
      find
          .descendant(
            of: find.byType(NavigationBar),
            matching: find.textContaining('Rang'),
          )
          .evaluate()
          .length,
    );
  });

  testWidgets('baisser l\'IV d\'attaque change le rang', (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Diminuer Atk'));
    await tester.pumpAndSettle();
    expect(find.text('Rang 2 246'), findsNothing);
  });

  testWidgets('par défaut, niveau max 50 et tous les IV : 15/15/15 rang 1 en hyper',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    final level = tester.widget<SegmentedButton<double>>(
      find.byType(SegmentedButton<double>),
    );
    expect(level.selected, <double>{50});
    final floor = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(floor.selected, <int>{0});
    await tester.tap(find.text('Hyper'));
    await tester.pumpAndSettle();
    expect(find.text('Rang 1'), findsOneWidget);
  });

  testWidgets('Min 10/10/10 relève les IV et restreint le classement',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Min 10/10/10'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sur 216'), findsOneWidget);
  });

  testWidgets('le bouton Paramètres ouvre la barre latérale', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    expect(find.text('Mode d\'affichage'), findsOneWidget);
    expect(find.textContaining('Taille de police'), findsOneWidget);
  });

  testWidgets('choisir Nuit passe l\'application en mode sombre',
      (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuit'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('le menu ouvre la table des types', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Table des types'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('type-pick-normal')),
      findsOneWidget,
    );
  });

  testWidgets('le team builder analyse un Pokémon choisi', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey<String>('nav-team')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('slot-0')),
        matching: find.byType(TextField),
      ),
      'Flambus',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flambusard').last);
    await tester.pumpAndSettle();
    expect(find.text('Roche ×2,56'), findsOneWidget);
    expect(find.text('Plante ×0,39'), findsOneWidget);
    expect(find.text('Bilan de l\'équipe'), findsOneWidget);
    // Rubriques du bilan ouvertes par défaut.
    await tester.scrollUntilVisible(
      find.text('Aucune attaque choisie'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Aucune attaque choisie'), findsOneWidget);
  });

  testWidgets('la méta propose d\'ajouter à l\'équipe et de voir les IV',
      (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    // Date et état dans le « i » : pas d'erreur, donc rien en clair.
    expect(find.textContaining('mis à jour le'), findsNothing);
    // Le « i » de la date est dans la barre du haut, pas dans la liste.
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byKey(const ValueKey<String>('info-meta-date')),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && (w.message ?? '').contains('mis à jour le 20/11/2026'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('meta-1')));
    await tester.pumpAndSettle();
    expect(find.text('Pires adversaires'), findsOneWidget);
    expect(find.text('Altaria'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('info-meta-source')), findsOneWidget);
    expect(find.textContaining('Source : classement'), findsNothing);
    expect(find.text('Ta défense \u22123'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('charge-bars-BRAVE_BIRD')),
      findsOneWidget,
    );

    await tester.tap(find.text('Ajouter à mon équipe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Emplacement 1 · vide'));
    await tester.pumpAndSettle();
    expect(
      find.text('Flambusard ajouté à l\'emplacement 1'),
      findsOneWidget,
    );

    await tester.tap(find.text('Voir le rang de mes IV'));
    await tester.pumpAndSettle();
    expect(find.text('Flambusard · n° 663'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('barre d\'onglets : Rang, Collection, Méta, Équipe, Outils',
      (tester) async {
    await _pumpApp(tester);
    for (final key in <String>[
      'nav-rank',
      'nav-collection',
      'nav-meta',
      'nav-team',
      'nav-tools',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOneWidget, reason: key);
    }
    // Rang par défaut.
    expect(find.text('Pokémon (nom ou numéro)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('collection-search')), findsOneWidget);
    expect(find.text('Pokémon (nom ou numéro)'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('nav-team')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('best-team')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('nav-tools')));
    await tester.pumpAndSettle();
    for (final key in <String>[
      'tool-overlay',
      'tool-search',
      'tool-types',
      'tool-settings',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOneWidget, reason: key);
    }
    await tester.tap(find.byKey(const ValueKey<String>('tool-types')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('type-pick-fire')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // Réglages : le menu s'ouvre depuis les outils.
    await tester.tap(find.byKey(const ValueKey<String>('tool-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Mode d\'affichage'), findsOneWidget);
    // Le menu ne mène plus à la collection, à la méta ni à l'équipe.
    expect(find.text('Ma collection'), findsNothing);
    expect(find.text('Team builder'), findsNothing);
    await tester.tapAt(const Offset(10, 300));
    await tester.pumpAndSettle();

    // Retour Android : revient à l'onglet Rang.
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Pokémon (nom ou numéro)'), findsOneWidget);
  });

  testWidgets('fiche Pokémon demandée par la pastille', (tester) async {
    final actions = FakeLaunchActions(pendingPokemon: 'Flambusard');
    await _pumpApp(tester, launchActions: actions);
    await tester.pumpAndSettle();
    expect(find.text('N° 663'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // Appli déjà ouverte : nouvelle demande.
    actions.firePokemon('Flambusard (Obscur)');
    await tester.pumpAndSettle();
    expect(find.text('N° 663'), findsOneWidget);
  });

  testWidgets('fiche Pokémon : depuis l\'accueil et depuis la fiche méta',
      (tester) async {
    await _pumpApp(tester);
    expect(find.byKey(const ValueKey<String>('open-pokemon')), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('open-pokemon')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('pokemon-header')), findsOneWidget);
    expect(find.text('N° 663'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('meta-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('meta-open-pokemon')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('pokemon-header')), findsOneWidget);
    expect(find.text('N° 663'), findsOneWidget);
  });

  testWidgets('enregistrer avec ligue et options, filtrer, voir, supprimer',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Max 51 (ami)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hyper'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('save-rank')),
      findsOneWidget,
    );
    expect(find.textContaining('Rang 21 ·'), findsOneWidget);
    await tester.tap(find.text('Shiny'));
    await tester.tap(find.text('XXL'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    expect(
      find.text('Flambusard 15/15/15 enregistré (Hyper, rang 21)'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 1'), findsOneWidget);
    expect(find.text('Hyper · rang 21'), findsOneWidget);
    expect(find.text('XXL'), findsOneWidget);
    // Filtres repliés par défaut.
    expect(find.text('Rang d\'IV'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('filters-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Super'));
    await tester.pumpAndSettle();
    expect(find.text('0 Pokémon sur 1'), findsOneWidget);
    await tester.tap(find.text('Toutes'));
    await tester.tap(find.byKey(const ValueKey<String>('iv-rank-50')));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('iv-rank-10')));
    await tester.pumpAndSettle();
    expect(find.text('0 Pokémon sur 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('iv-rank-all')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Afficher en mosaïque'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Afficher en liste'), findsOneWidget);
    await tester.tap(find.text('Flambusard'));
    await tester.pumpAndSettle();
    expect(find.text('Hyper · rang 21'), findsOneWidget);
    expect(find.text('Shiny'), findsOneWidget);

    await tester.tap(find.byTooltip('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ce Pokémon ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Hyper · rang 21'), findsOneWidget);
    await tester.tap(find.byTooltip('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Aucun Pokémon enregistré'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('un rang 1 porte le badge doré', (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Master'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    // Une seule étiquette dorée, sans badge « ★ Rang 1 » en doublon.
    expect(find.text('★ Master · rang 1'), findsOneWidget);
    expect(find.text('★ Rang 1'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('la fiche méta surligne les Pokémon possédés', (tester) async {
    await _pumpApp(
      tester,
      meta: fakeMetaJson(best: <String>['Florges', 'Flambusard (Obscur)']),
    );
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('meta-1')),
        matching: find.textContaining('Dans ta collection · rang'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('meta-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('owned-Flambusard (Obscur)')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('owned-Florges')), findsNothing);
    expect(find.text('En jaune : tu l\'as dans ta collection'), findsNothing);
    expect(find.byTooltip('En jaune : tu l\'as dans ta collection'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('une nouvelle version s\'affiche et s\'installe', (tester) async {
    await _pumpApp(tester, currentBuild: 3);
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle version 1.0.5 disponible'), findsOneWidget);
    await tester.tap(find.text('Mettre à jour'));
    await tester.pumpAndSettle();
    expect(
      find.text('Confirme l\'installation dans la fenêtre d\'Android.'),
      findsOneWidget,
    );
  });

  testWidgets('une compilation locale ne cherche pas de mise à jour',
      (tester) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('update-banner')), findsNothing);
  });

  testWidgets('enregistrer un doublon : confirmation, mise à jour ou '
      'enregistrement quand même', (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    final dialog = find.byKey(const ValueKey<String>('duplicate-dialog'));

    Future<void> save({bool costume = false}) async {
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      if (costume) {
        await tester.tap(find.text('Costume'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('Enregistrer dans la collection'));
      await tester.tap(find.text('Enregistrer dans la collection'));
      await tester.pumpAndSettle();
    }

    Future<void> count(int n) async {
      await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
      await tester.pumpAndSettle();
      expect(find.text('$n Pokémon sur $n'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('nav-rank')));
      await tester.pumpAndSettle();
    }

    await save();
    expect(dialog, findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    // Identique : Annuler ou Enregistrer quand même.
    await save();
    expect(dialog, findsOneWidget);
    expect(find.text('Déjà dans ta collection'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('duplicate-update')), findsNothing);
    expect(find.byKey(const ValueKey<String>('duplicate-save')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('duplicate-cancel')));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    await count(1);

    // Une info en plus : Mettre à jour complète celui de la collection.
    await save(costume: true);
    expect(dialog, findsOneWidget);
    expect(find.textContaining('sans : costume'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('duplicate-update')));
    await tester.pumpAndSettle();
    expect(find.textContaining('mis à jour'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await count(1);

    // Une info en moins : prévenu, puis enregistré quand même.
    await save();
    expect(dialog, findsOneWidget);
    expect(find.textContaining('avec en plus : costume'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('duplicate-update')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('duplicate-save')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await count(2);
  });

  testWidgets('importer un Pokémon de la collection dans l\'équipe, une fois',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Costume'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav-team')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Importer de ma collection').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flambusard').last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Importé de ta collection'), findsOneWidget);
    expect(find.text('Roche ×2,56'), findsOneWidget);

    await tester.ensureVisible(find.text('Importer de ma collection').at(1));
    await tester.tap(find.text('Importer de ma collection').at(1));
    await tester.pumpAndSettle();
    expect(find.text('Déjà dans l\'équipe'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('importer de ma collection : recherche et ligue', (tester) async {
    await _pumpApp(tester);
    for (final league in <String?>[null, 'Hyper']) {
      await tester.enterText(find.byType(TextField).first, 'Flambusard');
      await tester.pumpAndSettle();
      if (league != null) {
        await tester.tap(find.text(league));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer dans la collection'));
      await tester.tap(find.text('Enregistrer dans la collection'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey<String>('nav-team')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importer de ma collection').first);
    await tester.pumpAndSettle();

    final superRow = find.textContaining('Super · rang');
    final hyperRow = find.textContaining('Hyper · rang');
    // Seulement les Pokémon de la ligue du team builder (Super par défaut).
    expect(superRow, findsOneWidget);
    expect(hyperRow, findsNothing);
    expect(find.byKey(const ValueKey<String>('import-league-ultra')), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('import-board')))
          .data,
      'Ligue Super',
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('team-league-ultra')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importer de ma collection').first);
    await tester.pumpAndSettle();
    expect(superRow, findsNothing);
    expect(hyperRow, findsOneWidget);

    // Recherche dans le nom (accents et majuscules ignorés).
    final search = find.descendant(
      of: find.byKey(const ValueKey<String>('import-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(search, 'FLAMB');
    await tester.pumpAndSettle();
    expect(hyperRow, findsOneWidget);
    await tester.enterText(search, 'altaria');
    await tester.pumpAndSettle();
    expect(hyperRow, findsNothing);
    expect(find.byKey(const ValueKey<String>('import-empty')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
  });

  testWidgets('la méta ne marque pas un Pokémon tagué dans une autre ligue',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hyper'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dans ta collection'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('méta : le badge « Dans ta collection » tient dans son fond',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    // Écran étroit : le texte passait sous la note et sortait du fond jaune.
    tester.view.physicalSize = const Size(330, 2200);
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    final badge = find.byKey(const ValueKey<String>('owned-badge'));
    expect(badge, findsOneWidget);
    final text = find.descendant(
      of: badge,
      matching: find.textContaining('Dans ta collection'),
    );
    final box = tester.getRect(badge);
    final label = tester.getRect(text);
    expect(label.right, lessThanOrEqualTo(box.right));
    expect(label.bottom, lessThanOrEqualTo(box.bottom));
  });

  testWidgets('le bandeau « Voir » disparaît après 5 secondes', (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('le bilan d\'équipe montre la couverture offensive',
      (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey<String>('nav-team')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('slot-0')),
        matching: find.byType(TextField),
      ),
      'Flambus',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flambusard').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byKey(const ValueKey<String>('slot-0')),
            matching: find.text('Aucune'),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calcination').last);
    await tester.pumpAndSettle();
    expect(find.text('Super efficace contre (4/18)'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('stat-coverage')),
        matching: find.text('4/18'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('le menu d\'enregistrement met les attaques méta en gras, sans ★',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('meta-moves')), findsNothing);
    expect(find.text('Utiliser'), findsNothing);
    // Flambusard n'est classé qu'en Super dans la méta de test : en Master,
    // ses attaques de la méta Super restent en gras.
    await tester.tap(find.text('Master').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aucune').first);
    await tester.pumpAndSettle();
    final calcination = find.text('Calcination').last;
    expect(
      tester.widget<Text>(calcination).style?.fontWeight,
      FontWeight.w800,
    );
    expect(find.byIcon(Icons.star), findsNothing);
  });

  testWidgets('saisie des IV : barre à toucher et saisie rapide',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    final bar = find.byKey(const ValueKey<String>('iv-bar-Atk'));
    await tester.tapAt(tester.getCenter(bar));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('iv-value-Atk'))).data,
      '8',
    );
    await tester.tap(find.text('Max 51 (ami)'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('quick-iv')),
      '13/15/15',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hyper'));
    await tester.pumpAndSettle();
    expect(find.text('Rang 1'), findsOneWidget);
  });

  testWidgets('sans recherche, les dernières recherches sont proposées',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Diminuer PV'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();
    expect(find.text('Dernières recherches'), findsOneWidget);
    await tester.tap(find.text('Flambusard · 15/15/14'));
    await tester.pumpAndSettle();
    expect(find.text('Flambusard · n° 663'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('iv-value-PV'))).data,
      '14',
    );
  });

  testWidgets('collection : filtre de type en un appui', (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('filters-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('type-filter-fire')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('type-filter-water')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('type-filter-flying')));
    await tester.pumpAndSettle();
    expect(find.text('Types · 1 choisi'), findsOneWidget);
    expect(find.text('1 Pokémon sur 1'), findsOneWidget);
    await tester.tap(find.text('Tous les types'));
    await tester.pumpAndSettle();
    expect(find.text('Types (touche pour filtrer)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('le menu lance la superposition', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Superposition'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pastille lancée'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('la croix efface la recherche du Pokémon', (tester) async {
    await _pumpApp(tester);
    expect(find.byTooltip('Effacer'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    expect(find.text('Flambusard · n° 663'), findsOneWidget);
    await tester.tap(find.byTooltip('Effacer').first);
    await tester.pumpAndSettle();
    expect(find.text('Flambusard · n° 663'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '',
    );
    expect(find.byTooltip('Effacer'), findsNothing);
  });

  testWidgets('la superposition est en bas des entrées du menu', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    final overlay = tester.getTopLeft(find.text('Superposition')).dy;
    for (final other in <String>[
      'Table des types',
      'Chaînes de recherche',
    ]) {
      expect(overlay, greaterThan(tester.getTopLeft(find.text(other)).dy));
    }
  });

  testWidgets('la fiche de la collection range les attaques par catégorie',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aucune').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calcination').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aucune').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rapace').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flambusard').first);
    await tester.pumpAndSettle();

    expect(find.text('Immédiate'), findsOneWidget);
    expect(find.text('Chargée(s)'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Immédiate')).dy,
      lessThan(tester.getTopLeft(find.text('Calcination')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Chargée(s)')).dy,
      lessThan(tester.getTopLeft(find.text('Rapace')).dy),
    );
    expect(
      tester.widget<Text>(find.text('Calcination')).style?.fontWeight,
      FontWeight.w800,
    );
    expect(find.text('20'), findsOneWidget);
    expect(find.text('130'), findsOneWidget);
    // Dégâts de base pour Flambusard (Feu/Vol) : même type ×1,2.
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('move-damage-INCINERATE')))
          .data,
      '24',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('move-damage-BRAVE_BIRD')))
          .data,
      '156',
    );
    expect(find.textContaining('puissance'), findsNothing);
    // Compteurs d'énergie avec l'immédiate enregistrée, dans le détail.
    expect(
      find.byKey(const ValueKey<String>('energy-count-BRAVE_BIRD')),
      findsNothing,
    );
    await _countsIn(tester, 'BRAVE_BIRD', 'INCINERATE', '3 · 3 · 3');
    // Barres d'énergie de la couleur du type et effet sur les stats.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('charge-bars-BRAVE_BIRD')),
        matching: find.byKey(const ValueKey<String>('charge-bar')),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('charge-bars-INCINERATE')),
      findsNothing,
    );
    expect(find.text('Ta défense \u22123'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('méta : filtres de type, de type d\'attaque et possédés',
      (tester) async {
    await _pumpApp(tester, meta: fakeMetaJson(withAltaria: true));
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();

    final flambusard = find.byKey(const ValueKey<String>('meta-1'));
    final altaria = find.byKey(const ValueKey<String>('meta-2'));
    expect(flambusard, findsOneWidget);
    expect(altaria, findsOneWidget);
    // Feu et Vol : fond en dégradé d'un type vers l'autre.
    final ink = find.descendant(of: flambusard, matching: find.byType(Ink));
    expect(ink, findsWidgets);
    expect(
      (tester.widget<Ink>(ink.first).decoration! as BoxDecoration).gradient,
      isA<LinearGradient>(),
    );

    // Filtres repliés par défaut : seule la recherche est visible.
    expect(find.byKey(const ValueKey<String>('meta-owned')), findsNothing);
    // Un espace sépare la recherche de la liste, filtres repliés.
    final gap = tester.getRect(find.byKey(const ValueKey<String>('meta-1'))).top -
        tester.getRect(find.byType(SearchField)).bottom;
    expect(gap, greaterThanOrEqualTo(10));
    expect(find.byKey(const ValueKey<String>('meta-type-dragon')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('meta-filters-toggle')));
    await tester.pumpAndSettle();

    // Possédés dans la ligue affichée.
    await tester.tap(find.byKey(const ValueKey<String>('meta-owned')));
    await tester.pumpAndSettle();
    expect(flambusard, findsOneWidget);
    expect(altaria, findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('meta-owned')));
    await tester.pumpAndSettle();

    // Types en ligne dans le panneau, comme dans la collection.
    await tester.tap(find.byKey(const ValueKey<String>('meta-type-dragon')));
    await tester.pumpAndSettle();
    expect(flambusard, findsNothing);
    expect(altaria, findsOneWidget);
    expect(find.text('Types du Pokémon · 1 choisi'), findsOneWidget);
    // Plusieurs types cochés : un seul suffit.
    await tester.tap(find.byKey(const ValueKey<String>('meta-type-fire')));
    await tester.pumpAndSettle();
    expect(flambusard, findsOneWidget);
    expect(altaria, findsOneWidget);
    expect(find.text('Types du Pokémon · 2 choisis'), findsOneWidget);
    await tester.tap(find.text('Tous les types').first);
    await tester.pumpAndSettle();
    expect(find.text('Types du Pokémon · 2 choisis'), findsNothing);

    // Type d'attaque.
    await tester.tap(find.byKey(const ValueKey<String>('meta-move-flying')));
    await tester.pumpAndSettle();
    expect(flambusard, findsOneWidget);
    expect(altaria, findsNothing);
  });

  testWidgets('filtre par rôle : liste méta et collection', (tester) async {
    await _pumpApp(
      tester,
      meta: fakeMetaJson(
        withAltaria: true,
        // Flambusard : Chargeur et Régularité ; Altaria : Relais et Ouvreur.
        roles: <num>[87.7, 86.6, 91, 94.6, 85.1, 94],
        altariaRoles: <num>[92, 80, 95, 70, 75, 90],
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));

    // Méta : une pastille par rôle, avec le nombre de Pokémon.
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    final flambusard = find.byKey(const ValueKey<String>('meta-1'));
    final altaria = find.byKey(const ValueKey<String>('meta-2'));
    await tester.tap(find.byKey(const ValueKey<String>('meta-filters-toggle')));
    await tester.pumpAndSettle();
    // Les nombres suivent les autres filtres (ici, le type Dragon).
    await tester.tap(find.byKey(const ValueKey<String>('meta-type-dragon')));
    await tester.pumpAndSettle();
    expect(find.text('Chargeur (0)'), findsOneWidget);
    expect(find.text('Ouvreur (1)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('meta-type-dragon')));
    await tester.pumpAndSettle();
    expect(find.text('Chargeur (1)'), findsOneWidget);
    final lead = find.byKey(const ValueKey<String>('meta-role-lead'));
    await tester.ensureVisible(lead);
    expect(find.text('Ouvreur (1)'), findsOneWidget);
    expect(find.text('Finisseur (0)'), findsOneWidget);
    await tester.tap(lead);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(lead).selected, isTrue);
    expect(flambusard, findsNothing);
    expect(altaria, findsOneWidget);
    expect(find.text('Rôles · 1 choisi'), findsOneWidget);
    // Plusieurs rôles : un seul suffit.
    final charger = find.byKey(const ValueKey<String>('meta-role-charger'));
    await tester.ensureVisible(charger);
    await tester.tap(charger);
    await tester.pumpAndSettle();
    expect(flambusard, findsOneWidget);
    expect(altaria, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('meta-role-lead')));
    await tester.pumpAndSettle();
    expect(flambusard, findsOneWidget);
    expect(altaria, findsNothing);
    expect(
      find.byKey(const ValueKey<String>('info-meta-role-filter')),
      findsOneWidget,
    );

    // Collection : rôles de la ligue du tag (Super).
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('filters-toggle')));
    await tester.pumpAndSettle();
    final ownedCharger =
        find.byKey(const ValueKey<String>('role-filter-charger'));
    await tester.ensureVisible(ownedCharger);
    expect(find.text('Chargeur (1)'), findsOneWidget);
    // Les nombres suivent la ligue choisie (rien en Hyper), zéros affichés.
    final hyper = find.byKey(const ValueKey<String>('league-filter-ultra'));
    await tester.ensureVisible(hyper);
    await tester.tap(hyper);
    await tester.pumpAndSettle();
    expect(find.text('Chargeur (0)'), findsOneWidget);
    expect(find.text('Ouvreur (0)'), findsOneWidget);
    final allLeagues = find.byKey(const ValueKey<String>('league-filter-all'));
    await tester.ensureVisible(allLeagues);
    await tester.tap(allLeagues);
    await tester.pumpAndSettle();
    await tester.ensureVisible(ownedCharger);
    expect(find.text('Chargeur (1)'), findsOneWidget);
    await tester.tap(ownedCharger);
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 1'), findsOneWidget);
    await tester.tap(ownedCharger);
    await tester.pumpAndSettle();
    final ownedLead = find.byKey(const ValueKey<String>('role-filter-lead'));
    await tester.ensureVisible(ownedLead);
    await tester.tap(ownedLead);
    await tester.pumpAndSettle();
    expect(find.text('0 Pokémon sur 1'), findsOneWidget);
  });

  testWidgets('la fiche de collection ouvre la fiche méta de sa ligue',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flambusard').first);
    await tester.pumpAndSettle();

    expect(find.text('Rang recalculé à chaque ouverture avec les données actuelles.'), findsNothing);
    expect(
      find.byTooltip('Rang recalculé à chaque ouverture avec les données actuelles.'),
      findsOneWidget,
    );
    final button = find.text('Voir la fiche méta (Super)');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Pires adversaires'), findsOneWidget);
    expect(find.text('Altaria'), findsOneWidget);
  });

  testWidgets('rôles : sur la fiche de collection et la fiche méta, détail au '
      'toucher', (tester) async {
    await _pumpApp(
      tester,
      meta: fakeMetaJson(roles: <num>[87.7, 86.6, 91, 94.6, 85.1, 94]),
    );
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flambusard').first);
    await tester.pumpAndSettle();
    // Ses deux meilleurs rôles en Super (ligue du tag).
    expect(find.byKey(const ValueKey<String>('role-charger')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('role-consistency')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('role-lead')), findsNothing);

    final button = find.text('Voir la fiche méta (Super)');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey<String>('role-charger'));
    expect(chip, findsOneWidget);
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    // Fenêtre d'explication du rôle, puis les six rôles au choix.
    expect(find.byKey(const ValueKey<String>('role-info')), findsOneWidget);
    expect(find.text(PokemonRole.charger.explanation), findsOneWidget);
    expect(find.text('Note PvPoke en Super : 94,6'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('role-info-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('role-detail')), findsOneWidget);
    expect(find.text('Rôles en Super'), findsOneWidget);
    for (final r in PokemonRole.values) {
      expect(
        find.byKey(ValueKey<String>('role-row-${r.key}')),
        findsOneWidget,
      );
      expect(find.text(r.explanation), findsOneWidget);
    }
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('role-score-charger')))
          .data,
      '94,6',
    );
  });

  testWidgets('collection : Top 1 du rang d\'IV et filtre de rang de ligue',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    // Super (n° 1 de la méta factice), puis Hyper (absent de la méta).
    for (final hyper in <bool>[false, true]) {
      if (hyper) {
        await tester.tap(find.text('Hyper'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer dans la collection'));
      await tester.tap(find.text('Enregistrer dans la collection'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
    }
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    expect(find.text('2 Pokémon sur 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('filters-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Rang méta'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('meta-rank-1')));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 2'), findsOneWidget);
    expect(find.text('Super · rang 2246'), findsOneWidget);

    // Combiné au Top 1 d'IV : le 15/15/15 n'est pas rang 1 en Super.
    await tester.tap(find.byKey(const ValueKey<String>('iv-rank-1')));
    await tester.pumpAndSettle();
    expect(find.text('0 Pokémon sur 2'), findsOneWidget);
    // Sans le rang de ligue : au niveau max 50, il est rang 1 en Hyper.
    await tester.tap(find.byKey(const ValueKey<String>('meta-rank-all')));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 2'), findsOneWidget);
    expect(find.text('★ Hyper · rang 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('iv-rank-all')));
    await tester.pumpAndSettle();
    expect(find.text('2 Pokémon sur 2'), findsOneWidget);
  });

  testWidgets('collection : filtres immédiate ET/OU chargée', (tester) async {
    await _pumpApp(tester);
    for (final name in <String>['Flambusard', 'Passerouge']) {
      await tester.enterText(find.byType(TextField).first, name);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer dans la collection'));
      await tester.tap(find.text('Enregistrer dans la collection'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
    }
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    expect(find.text('2 Pokémon sur 2'), findsOneWidget);
    expect(find.text('Attaques'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('filters-toggle')));
    await tester.pumpAndSettle();

    // Immédiate : seules les attaques immédiates sont proposées.
    await tester.tap(find.byKey(const ValueKey<String>('move-filter-fast')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('fast-type-fire')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('fast-type-flying')), findsNothing);
    final search = find.byKey(const ValueKey<String>('move-search-fast'));
    await tester.enterText(
      find.descendant(of: search, matching: find.byType(TextField)),
      'ra',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('move-option-BRAVE_BIRD')),
      findsNothing,
    );
    await tester.enterText(
      find.descendant(of: search, matching: find.byType(TextField)),
      'calci',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('move-option-INCINERATE')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('move-selected-INCINERATE')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(400, 20));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 2'), findsOneWidget);
    expect(find.text('Immédiate (1)'), findsOneWidget);

    // Chargée : types des chargées seulement, puis ET → OU.
    await tester.tap(find.byKey(const ValueKey<String>('move-filter-charged')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('charged-type-fire')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('charged-type-flying')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 20));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 2'), findsOneWidget);

    final op = find.byKey(const ValueKey<String>('move-filter-op'));
    expect(
      find.descendant(of: op, matching: find.text('ET')),
      findsOneWidget,
    );
    await tester.tap(op);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: op, matching: find.text('OU')),
      findsOneWidget,
    );
    expect(find.text('1 Pokémon sur 2'), findsOneWidget);
    await tester.tap(op);
    await tester.pumpAndSettle();
    expect(find.descendant(of: op, matching: find.text('ET')), findsOneWidget);

    await tester.tap(find.text('Effacer les filtres'));
    await tester.pumpAndSettle();
    expect(find.text('2 Pokémon sur 2'), findsOneWidget);
  });

  testWidgets('pas de fiche méta pour un Pokémon absent de la méta de sa ligue',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hyper'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flambusard').first);
    await tester.pumpAndSettle();

    final button = find.widgetWithText(OutlinedButton, 'Absent de la méta Hyper');
    await tester.ensureVisible(button);
    expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
  });

  testWidgets('la mosaïque tient au moins 3 Pokémon par ligne sur un téléphone',
      (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      if (i == 0) {
        await tester.ensureVisible(find.text('Shiny'));
        await tester.tap(find.text('Shiny'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('Enregistrer dans la collection'));
      await tester.tap(find.text('Enregistrer dans la collection'));
      await tester.pumpAndSettle();
      // Le même Pokémon : enregistré quand même, exprès.
      if (i > 0) {
        await tester.tap(find.byKey(const ValueKey<String>('duplicate-save')));
        await tester.pumpAndSettle();
      }
    }
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    // Largeur d'un téléphone pour la collection.
    tester.view.physicalSize = const Size(360, 1600);
    await tester.pumpAndSettle();
    if (find.byTooltip('Afficher en mosaïque').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Afficher en mosaïque'));
      await tester.pumpAndSettle();
    }
    final tiles = find.byWidgetPredicate(
      (w) => w is TypeCard && (w.key is ValueKey<String>) &&
          (w.key! as ValueKey<String>).value.startsWith('collection-'),
    );
    await tester.scrollUntilVisible(
      tiles.first,
      300,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    final rects = tiles.evaluate().map((e) => tester.getRect(find.byWidget(e.widget))).toList();
    expect(rects.length, greaterThanOrEqualTo(3));
    final firstRow = rects.where((r) => (r.top - rects.first.top).abs() < 1).toList();
    expect(firstRow.length, greaterThanOrEqualTo(3));
    for (final r in firstRow) {
      expect(r.width, lessThan(360 / 3));
    }
  });

  testWidgets('exporter puis importer un compte depuis le menu', (tester) async {
    final files = FakeAccountFiles();
    await _pumpApp(tester, files: files);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));

    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    final export = find.text('Exporter mon compte');
    final import = find.text('Importer un compte');
    await tester.ensureVisible(import);
    final version = find.textContaining('Version ');
    // Tout en bas, juste au-dessus de la rubrique des mises à jour.
    expect(tester.getTopLeft(export).dy, lessThan(tester.getTopLeft(version).dy));
    expect(tester.getTopLeft(import).dy, lessThan(tester.getTopLeft(version).dy));
    expect(
      tester.getTopLeft(export).dy,
      greaterThan(tester.getTopLeft(find.text('Superposition')).dy),
    );

    await tester.tap(export);
    await tester.pumpAndSettle();
    expect(files.savedName, startsWith('ivhelper-compte-'));
    expect(files.savedContent, contains('Flambusard'));
    expect(find.text('Compte exporté (1 Pokémon).'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    // Import d'une sauvegarde avec deux Pokémon : remplace après confirmation.
    final saved = jsonDecode(files.savedContent!) as Map<String, Object?>;
    final entries = saved['collection']! as List<Object?>;
    final copy = Map<String, Object?>.of(entries.first! as Map<String, Object?>)
      ..['id'] = 'copie';
    saved['collection'] = <Object?>[...entries, copy];
    files.toPick = jsonEncode(saved);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Importer un compte'));
    await tester.tap(find.text('Importer un compte'));
    await tester.pumpAndSettle();
    expect(find.text('Remplacer ton compte ?'), findsOneWidget);
    await tester.tap(find.text('Importer'));
    await tester.pumpAndSettle();
    expect(find.text('Compte importé (2 Pokémon).'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    expect(find.text('2 Pokémon sur 2'), findsOneWidget);
  });

  testWidgets('un fichier qui n\'est pas une sauvegarde est refusé',
      (tester) async {
    final files = FakeAccountFiles(toPick: 'bonjour');
    await _pumpApp(tester, files: files);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Importer un compte'));
    await tester.tap(find.text('Importer un compte'));
    await tester.pumpAndSettle();
    expect(
      find.text("Ce fichier n'est pas une sauvegarde ivHelper."),
      findsOneWidget,
    );
    expect(find.text('Remplacer ton compte ?'), findsNothing);
  });

  testWidgets('chaînes de recherche : rubrique du menu, espèce et copie',
      (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map<Object?, Object?>)['text']! as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    final entry = find.text('Chaînes de recherche');
    expect(
      tester.getTopLeft(entry).dy,
      lessThan(tester.getTopLeft(find.text('Superposition')).dy),
    );
    await tester.tap(entry);
    await tester.pumpAndSettle();

    // Recherches prêtes à l'emploi, copiables.
    expect(find.text('0-1attaque&3-4défense&3-4PV&PC-1500'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('copy-preset-great')));
    await tester.pumpAndSettle();
    expect(copied.last, '0-1attaque&3-4défense&3-4PV&PC-1500');
    expect(find.text('Chaîne copiée : colle-la dans la recherche du jeu.'), findsOneWidget);

    // Explications dans le « i » du haut, plus sous forme de phrases.
    expect(find.byKey(const ValueKey<String>('info-search-pvp')), findsOneWidget);
    expect(find.textContaining('Copie une chaîne'), findsNothing);
    expect(find.textContaining('Astuce :'), findsNothing);

    // Ligue et top n'apparaissent qu'avec un Pokémon reconnu.
    expect(find.byKey(const ValueKey<String>('search-league-great')), findsNothing);
    expect(find.byKey(const ValueKey<String>('search-top-10')), findsNothing);

    // Pour une espèce, ligue Super et top 10 par défaut.
    await tester.enterText(
      find.byKey(const ValueKey<String>('search-species')).first,
      'Flambusard',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('+flambusard&0-1attaque&3-4défense&2-4PV&PC-1500'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('search-league-ultra')));
    await tester.pumpAndSettle();
    expect(
      find.text('+flambusard&3-4attaque&3-4défense&3-4PV&PC-2500'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('copy-species')));
    await tester.pumpAndSettle();
    expect(copied.last, '+flambusard&3-4attaque&3-4défense&3-4PV&PC-2500');
  });

  testWidgets('chaînes de recherche : générateur avancé à trois états',
      (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map<Object?, Object?>)['text']! as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chaînes de recherche'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('search-tab-advanced')));
    await tester.pumpAndSettle();

    String result() => tester
        .widget<Text>(find.byKey(const ValueKey<String>('adv-result')))
        .data!;
    Future<void> tap(String key) async {
      final f = find.byKey(ValueKey<String>(key));
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    expect(result(), 'Coche des cases pour construire ta recherche.');

    // Types : 1 appui ajoute, 2 excluent, 3 retirent ; OU puis ET.
    await tap('adv-title-types');
    await tap('adv-types-fire');
    expect(result(), 'feu');
    await tap('adv-types-flying');
    expect(result(), 'feu,vol');
    await tap('adv-op-types');
    expect(result(), 'feu&vol');
    await tap('adv-op-types');
    await tap('adv-types-flying');
    expect(result(), 'feu&!vol');
    await tap('adv-types-flying');
    expect(result(), 'feu');

    // Pokémon : famille en tête de la chaîne.
    await tap('adv-title-species');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('adv-species-search')),
        matching: find.byType(TextField),
      ),
      'flamb',
    );
    await tester.pumpAndSettle();
    await tap('adv-add-family-663');
    expect(result(), '+flambusard&feu');

    // Statut : shiny exclu.
    await tap('adv-title-status');
    await tap('adv-status-chromatique');
    await tap('adv-status-chromatique');
    expect(result(), '+flambusard&feu&!chromatique');

    // Attaque chargée Vol, puis attaque par nom.
    await tap('adv-title-move');
    await tap('adv-move-slot');
    await tester.tap(find.text('Chargée'));
    await tester.pumpAndSettle();
    await tap('adv-move-types-charged-flying');
    expect(result(), '+flambusard&feu&!chromatique&@2vol,@3vol');
    await tap('adv-title-moves');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('adv-move-search')),
        matching: find.byType(TextField),
      ),
      'calci',
    );
    await tester.pumpAndSettle();
    await tap('adv-add-move-INCINERATE');
    expect(result(), '+flambusard&feu&!chromatique&@2vol,@3vol&@calcination');

    // PC et date de capture.
    await tap('adv-title-cp');
    await tap('adv-cp-cap-1500');
    await tap('adv-title-date');
    await tap('adv-age-6');
    expect(
      result(),
      '+flambusard&feu&!chromatique&@2vol,@3vol&@calcination&PC-1500&âge0-6',
    );

    await tester.tap(find.byKey(const ValueKey<String>('adv-copy')));
    await tester.pumpAndSettle();
    expect(copied.last, result());

    // Le bandeau « Chaîne copiée » couvre la barre du bas quelques secondes.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('adv-clear')));
    await tester.pumpAndSettle();
    expect(result(), 'Coche des cases pour construire ta recherche.');
  });

  testWidgets('générateur avancé : évaluation et jauges d\'IV cohérentes',
      (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chaînes de recherche'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('search-tab-advanced')));
    await tester.pumpAndSettle();

    String result() => tester
        .widget<Text>(find.byKey(const ValueKey<String>('adv-result')))
        .data!;
    Future<void> tap(String key) async {
      final f = find.byKey(ValueKey<String>(key));
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    RangeSlider slider(String id) => tester
        .widget<RangeSlider>(find.byKey(ValueKey<String>('adv-iv-$id')));
    bool chipEnabled(String key) => tester
        .widget<InputChip>(
          find.descendant(
            of: find.byKey(ValueKey<String>(key)),
            matching: find.byType(InputChip),
          ),
        )
        .isEnabled;

    // Costume avec chanceux, shiny…
    await tap('adv-title-status');
    await tap('adv-status-costume');
    expect(result(), 'costume');
    await tap('adv-status-costume');
    await tap('adv-status-costume');

    // Tailles : choix exclusifs, toujours OU (pas de bouton ET).
    await tap('adv-title-sizes');
    await tap('adv-sizes-xxs');
    await tap('adv-sizes-xxl');
    expect(result(), 'xxs,xxl');
    expect(find.byKey(const ValueKey<String>('adv-op-sizes')), findsNothing);
    await tap('adv-sizes-xxs');
    await tap('adv-sizes-xxs');
    await tap('adv-sizes-xxl');
    await tap('adv-sizes-xxl');
    expect(result(), 'Coche des cases pour construire ta recherche.');

    // 4★ impose 15 partout : jauges bloquées, bornes implicites omises.
    await tap('adv-title-iv');
    await tap('adv-stars-4*');
    expect(result(), '4*');
    expect(slider('atk').onChanged, isNull);
    expect(slider('atk').values, const RangeValues(4, 4));
    expect(find.byKey(const ValueKey<String>('adv-iv-limit')), findsOneWidget);

    // Exclu, puis décoché : les jauges redeviennent libres.
    await tap('adv-stars-4*');
    expect(result(), '!4*');
    expect(slider('atk').onChanged, isNotNull);
    expect(slider('atk').values, const RangeValues(0, 4));
    await tap('adv-stars-4*');
    expect(result(), 'Coche des cases pour construire ta recherche.');

    // Attaque baissée au plus à 6-10 : 4★ devient impossible (grisée).
    final atk = find.byKey(const ValueKey<String>('adv-iv-atk'));
    await tester.ensureVisible(atk);
    await tester.pumpAndSettle();
    final box = tester.getRect(atk);
    await tester.dragFrom(
      Offset(box.right - 24, box.center.dy),
      Offset(-(box.width - 48) / 2, 0),
    );
    await tester.pumpAndSettle();
    expect(slider('atk').values.end, lessThan(4));
    expect(result(), startsWith('0-'));
    expect(chipEnabled('adv-stars-4*'), isFalse);
    expect(chipEnabled('adv-stars-3*'), isTrue);
  });

  testWidgets('le menu affiche la date des données du jeu', (tester) async {
    await _pumpApp(tester, gameDataUpdated: '2026-11-25');
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    final date = find.byKey(const ValueKey<String>('game-data-date'));
    await tester.ensureVisible(date);
    expect(find.text('Données du jeu du 25/11/2026'), findsOneWidget);
  });

  testWidgets('collection : recherche par nom', (tester) async {
    await _pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Flambusard');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    final search = find.descendant(
      of: find.byKey(const ValueKey<String>('collection-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(search, 'passe');
    await tester.pumpAndSettle();
    expect(find.text('0 Pokémon sur 1'), findsOneWidget);
    expect(find.text('Aucun Pokémon ne correspond à ta recherche.'), findsOneWidget);
    await tester.enterText(search, 'FLAMBU');
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Effacer'));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('raccourci ou tuile : lance la pastille et revient au jeu',
      (tester) async {
    final overlay = FakeOverlayLauncher();
    // Appli ouverte par le raccourci : la demande attend l'écran d'accueil.
    final actions = FakeLaunchActions(pending: true);
    await _pumpApp(tester, overlay: overlay, launchActions: actions);
    await tester.pumpAndSettle();
    expect(overlay.starts, 1);
    expect(actions.leaves, 1);
    // Appli déjà ouverte.
    actions.fire();
    await tester.pumpAndSettle();
    expect(overlay.starts, 2);
    expect(actions.leaves, 2);
  });

  testWidgets('raccourci refusé : le message reste dans l\'appli',
      (tester) async {
    final overlay = FakeOverlayLauncher(error: 'La capture d\'écran a été refusée.');
    final actions = FakeLaunchActions();
    await _pumpApp(tester, overlay: overlay, launchActions: actions);
    actions.fire();
    await tester.pumpAndSettle();
    expect(overlay.starts, 1);
    expect(actions.leaves, 0);
    expect(find.text('La capture d\'écran a été refusée.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  SpeciesRepository megaRepository() => SpeciesRepository(const <Species>[
        Species(
          dex: 6,
          nameFr: 'Dracaufeu',
          base: BaseStats(223, 173, 186),
          types: <PokeType>[PokeType.fire, PokeType.flying],
          fastMoves: <String>['INCINERATE'],
          chargedMoves: <String>['BRAVE_BIRD'],
        ),
        Species(
          dex: 6,
          nameFr: 'Méga-Dracaufeu X',
          base: BaseStats(273, 213, 186),
          types: <PokeType>[PokeType.fire, PokeType.dragon],
          fastMoves: <String>['INCINERATE'],
          chargedMoves: <String>['BRAVE_BIRD'],
          megaOf: 'Dracaufeu',
        ),
        Species(
          dex: 6,
          nameFr: 'Méga-Dracaufeu Y',
          base: BaseStats(319, 212, 186),
          types: <PokeType>[PokeType.fire, PokeType.flying],
          fastMoves: <String>['INCINERATE'],
          chargedMoves: <String>['BRAVE_BIRD'],
          megaOf: 'Dracaufeu',
        ),
      ]);

  testWidgets('méta : coupes de la Ligue de combat, celle du moment en tête',
      (tester) async {
    await _pumpApp(
      tester,
      meta: fakeMetaJson(
        cups: <Object?>[
          fakeCup(
            key: 'laic2027gbl-1500',
            title: 'Coupe LAIC 2027',
            current: true,
            rules: <String>['1 500 PC au plus', 'Types exclus : Feu'],
            entries: <Map<String, Object?>>[
              fakeMetaEntry(
                name: 'Altaria',
                species: null,
                types: <String>['dragon', 'flying'],
              ),
            ],
          ),
          fakeCup(
            key: 'retro-1500',
            title: 'Coupe Rétro',
            entries: <Map<String, Object?>>[
              fakeMetaEntry(),
              fakeMetaEntry(
                rank: 2,
                name: 'Tortank',
                species: null,
                types: <String>['water'],
              ),
            ],
          ),
          fakeCup(
            key: 'premier-1500',
            title: 'Coupe Premier',
            entries: <Map<String, Object?>>[
              fakeMetaEntry(name: 'Tortank', species: null),
            ],
          ),
          fakeCup(
            key: 'premier-10000',
            title: 'Coupe Premier',
            cp: 10000,
            entries: <Map<String, Object?>>[
              fakeMetaEntry(name: 'Altaria', species: null),
            ],
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    Finder tile(int rank, String text) => find.descendant(
          of: find.byKey(ValueKey<String>('meta-$rank')),
          matching: find.text(text),
        );
    Finder rules(String text) => find.descendant(
          of: find.byKey(const ValueKey<String>('cup-rules')),
          matching: find.text(text),
        );
    Finder picker(String text) => find.descendant(
          of: find.byKey(const ValueKey<String>('cup-picker')),
          matching: find.text(text),
        );
    Future<void> pick(String name) async {
      await tester.tap(find.byKey(const ValueKey<String>('cup-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey<String>('cup-$name')).last);
      await tester.pumpAndSettle();
    }

    expect(find.byKey(const ValueKey<String>('cup-picker')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('meta-cups')));
    await tester.pumpAndSettle();
    // La coupe du moment d'office, dans un menu (pas de ligne qui défile).
    expect(picker('Coupe LAIC 2027'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey<String>('cup-picker')),
        matching: find.byType(Scrollable),
      ),
      findsNothing,
    );
    // Les ligues qui ont des coupes, Super d'abord (celle des ligues).
    expect(find.byKey(const ValueKey<String>('cup-leagues')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('cup-league-1500')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('cup-league-2500')), findsNothing);
    expect(rules('En cours'), findsOneWidget);
    expect(rules('Types exclus : Feu'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('cup-rules-toggle')));
    await tester.pumpAndSettle();
    expect(rules('Types exclus : Feu'), findsOneWidget);
    expect(tile(1, 'Altaria'), findsOneWidget);

    // Le menu : une entrée par coupe, celle du moment d'abord.
    await tester.tap(find.byKey(const ValueKey<String>('cup-picker')));
    await tester.pumpAndSettle();
    final laic = find.byKey(const ValueKey<String>('cup-laic2027gbl')).last;
    final retro = find.byKey(const ValueKey<String>('cup-retro')).last;
    final premier = find.byKey(const ValueKey<String>('cup-premier')).last;
    expect(tester.getTopLeft(laic).dy, lessThan(tester.getTopLeft(retro).dy));
    expect(tester.getTopLeft(retro).dy,
        lessThan(tester.getTopLeft(premier).dy));
    await tester.tap(retro);
    await tester.pumpAndSettle();
    expect(picker('Coupe Rétro'), findsOneWidget);
    expect(rules('Types exclus : Feu'), findsNothing);
    expect(rules('En cours'), findsNothing);
    expect(tile(1, 'Flambusard'), findsOneWidget);
    expect(tile(2, 'Tortank'), findsOneWidget);

    // Coupe de plusieurs ligues : la même coupe dans l'autre ligue.
    await pick('premier');
    expect(tile(1, 'Tortank'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('cup-league-10000')));
    await tester.pumpAndSettle();
    expect(tile(1, 'Altaria'), findsOneWidget);
    expect(rules('Coupe Premier · Master'), findsOneWidget);
    // En Master, le menu ne propose que les coupes de Master.
    await tester.tap(find.byKey(const ValueKey<String>('cup-picker')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('cup-premier')), findsWidgets);
    expect(find.byKey(const ValueKey<String>('cup-retro')), findsNothing);
    expect(find.byKey(const ValueKey<String>('cup-laic2027gbl')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('cup-premier')).last);
    await tester.pumpAndSettle();

    // Fiche sur un écran étroit : le titre passe à la ligne, sans déborder.
    await tester.tap(find.byKey(const ValueKey<String>('cup-league-1500')));
    await tester.pumpAndSettle();
    expect(picker('Coupe Premier'), findsOneWidget);
    await pick('retro');
    tester.view.physicalSize = const Size(360, 2200);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('meta-1')));
    await tester.pumpAndSettle();
    expect(find.text('Coupe Rétro (Super) · rang 1'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const ValueKey<String>('meta-detail-board'))).right,
      lessThanOrEqualTo(360),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(800, 2200);
    await tester.pumpAndSettle();

    // Retour aux ligues.
    await tester.tap(find.byKey(const ValueKey<String>('meta-cups')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('cup-picker')), findsNothing);
    expect(tile(1, 'Flambusard'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('cup-rules')), findsNothing);
    // Ligues, Méga et Coupes restent au-dessus de la liste, hors défilement.
    for (final key in <String>['meta-cups', 'meta-mega']) {
      expect(
        find.ancestor(
          of: find.byKey(ValueKey<String>(key)),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
        reason: key,
      );
    }
  });

  testWidgets('méta : sans coupe classée, un message', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('meta-cups')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('cups-empty')), findsOneWidget);
  });

  testWidgets('méta : bouton Méga, classement Super méga', (tester) async {
    await _pumpApp(
      tester,
      meta: fakeMetaJson(
        megaGreat: <Object?>[
          fakeMetaEntry(name: 'Méga-Ténéfix', species: null),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    Finder first(String text) => find.descendant(
          of: find.byKey(const ValueKey<String>('meta-1')),
          matching: find.text(text),
        );
    expect(first('Flambusard'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('meta-mega')));
    await tester.pumpAndSettle();
    expect(first('Méga-Ténéfix'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('meta-1')));
    await tester.pumpAndSettle();
    expect(find.text('Super méga · rang 1'), findsOneWidget);
    // Fiche méta : compteurs d'énergie avec l'immédiate de la méta, dans le
    // détail de la chargée.
    await _countsIn(tester, 'BRAVE_BIRD', 'INCINERATE', '3 · 3 · 3');
    // Fiche méta : dégâts de base avec les types de l'entrée (Feu/Vol).
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('move-damage-INCINERATE')))
          .data,
      '24',
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('meta-mega')));
    await tester.pumpAndSettle();
    expect(first('Flambusard'), findsOneWidget);
  });

  testWidgets('méga : enregistrée avec sa forme, reconnue en ligue méga',
      (tester) async {
    await _pumpApp(
      tester,
      repository: megaRepository(),
      meta: fakeMetaJson(
        megaGreat: <Object?>[
          fakeMetaEntry(name: 'Méga-Dracaufeu X', species: 'Méga-Dracaufeu X'),
        ],
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'Méga-Dracaufeu X');
    await tester.pumpAndSettle();
    expect(find.text('Méga-Dracaufeu X · n° 6'), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey<String>('save-mega-Méga-Dracaufeu X'));
    await tester.ensureVisible(chip);
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    // Les deux formes méga se cochent ensemble, dans « Forme ».
    final y = find.byKey(const ValueKey<String>('save-mega-Méga-Dracaufeu Y'));
    expect(tester.widget<FilterChip>(y).selected, isFalse);
    await tester.tap(y);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(y).selected, isTrue);
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    expect(
      tester.getTopLeft(find.text('Forme (facultatif)')).dy,
      lessThan(tester.getTopLeft(chip).dy),
    );
    await tester.ensureVisible(find.text('Enregistrer dans la collection'));
    await tester.tap(find.text('Enregistrer dans la collection'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    // Enregistrée sous Dracaufeu, avec la forme méga jouée.
    await tester.tap(find.byKey(const ValueKey<String>('nav-collection')));
    await tester.pumpAndSettle();
    // Filtre « Méga uniquement ».
    await tester.tap(find.byKey(const ValueKey<String>('filters-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('mega-only')));
    await tester.pumpAndSettle();
    expect(find.text('1 Pokémon sur 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('filters-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dracaufeu').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Méga : Méga-Dracaufeu X, Méga-Dracaufeu Y'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Reconnue dans la ligue Super méga.
    await tester.tap(find.byKey(const ValueKey<String>('nav-meta')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('meta-mega')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dans ta collection'), findsOneWidget);
  });
}
