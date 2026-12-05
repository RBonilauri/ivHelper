import 'dart:convert';

import 'package:ivhelper/state/meta_controller.dart';

/// Méta minimale : Flambusard en tête de la ligue super ([withAltaria] :
/// Altaria, Dragon/Vol, en deuxième ; [roles] et [altariaRoles] : notes
/// de rôle PvPoke).
String fakeMetaJson({
  String updated = '2026-11-20',
  String name = 'Flambusard',
  String species = 'Flambusard',
  List<String> best = const <String>['Florges'],
  bool withAltaria = false,
  List<Object?> megaMaster = const <Object?>[],
  List<Object?> megaGreat = const <Object?>[],
  List<Object?>? cups,
  List<num>? roles,
  List<num>? altariaRoles,
}) =>
    jsonEncode(<String, Object?>{
      'updated': updated,
      'source': 'PvPoke',
      'leagues': <String, Object?>{
        'great': <Object?>[
          <String, Object?>{
            'rank': 1,
            'name': name,
            'species': species,
            'shadow': false,
            'types': <String>['fire', 'flying'],
            'score': 91.5,
            'fast': <String, String>{
              'id': 'INCINERATE',
              'name': 'Calcination',
              'type': 'fire',
            },
            'charged': <Object?>[
              <String, String>{
                'id': 'BRAVE_BIRD',
                'name': 'Rapace',
                'type': 'flying',
              },
            ],
            'bestMatchups': best,
            'worstMatchups': <String>['Altaria'],
            if (roles != null) 'roles': roles,
          },
          if (withAltaria)
            <String, Object?>{
              'rank': 2,
              'name': 'Altaria',
              'species': 'Altaria',
              'shadow': false,
              'types': <String>['dragon', 'flying'],
              'score': 88,
              'fast': <String, String>{
                'id': 'DRAGON_BREATH',
                'name': 'Draco-Souffle',
                'type': 'dragon',
              },
              'charged': <Object?>[
                <String, String>{
                  'id': 'MOONBLAST',
                  'name': 'Pouvoir Lunaire',
                  'type': 'fairy',
                },
              ],
              'bestMatchups': <String>['Flambusard'],
              'worstMatchups': <String>['Florges'],
              if (altariaRoles != null) 'roles': altariaRoles,
            },
        ],
        'ultra': <Object?>[],
        'master': <Object?>[],
        'megaGreat': megaGreat,
        'megaMaster': megaMaster,
      },
      if (cups != null) 'cups': cups,
    });

/// Coupe minimale pour `meta.json` : [entries] en détail, [order] (par
/// défaut leurs noms) pour tout le classement.
Map<String, Object?> fakeCup({
  required String key,
  required String title,
  int cp = 1500,
  bool current = false,
  List<String> rules = const <String>['1\u00a0500 PC au plus'],
  List<Map<String, Object?>> entries = const <Map<String, Object?>>[],
  List<String>? order,
}) =>
    <String, Object?>{
      'key': key,
      'title': title,
      'cp': cp,
      'current': current,
      'rules': rules,
      'entries': entries,
      'order': order ?? <String>[for (final e in entries) e['name']! as String],
    };

/// Entrée de méta minimale (Feu/Vol, Calcination et Rapace).
Map<String, Object?> fakeMetaEntry({
  int rank = 1,
  String name = 'Flambusard',
  String? species = 'Flambusard',
  bool shadow = false,
  List<String> types = const <String>['fire', 'flying'],
}) =>
    <String, Object?>{
      'rank': rank,
      'name': name,
      'species': species,
      'shadow': shadow,
      'types': types,
      'score': 90,
      'fast': <String, String>{
        'id': 'INCINERATE',
        'name': 'Calcination',
        'type': 'fire',
      },
      'charged': <Object?>[
        <String, String>{'id': 'BRAVE_BIRD', 'name': 'Rapace', 'type': 'flying'},
      ],
      'bestMatchups': <String>[],
      'worstMatchups': <String>[],
    };

/// Source de méta en mémoire, sans réseau.
class FakeMetaSource implements MetaSource {
  /// Crée la source ; [remote] `null` simule une absence de réseau.
  FakeMetaSource({required this.local, this.remote});

  /// Méta incluse dans l'app.
  final String local;

  /// Méta en ligne, ou `null` hors ligne.
  String? remote;

  /// Nombre d'appels au réseau.
  int fetches = 0;

  @override
  Future<String> bundled() async => local;

  @override
  Future<String> fetch() async {
    fetches++;
    final r = remote;
    if (r == null) throw Exception('hors ligne');
    return r;
  }
}
