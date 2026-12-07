import 'package:flutter_test/flutter_test.dart';
import 'package:ivhelper/core/poke_type.dart';
import 'package:ivhelper/ui/app_theme.dart';
import 'package:ivhelper/ui/type_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Construit [builder] dans l'appli au thème clair et renvoie son contexte.
Future<BuildContext> _context(WidgetTester tester) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  testWidgets('double type : dégradé du premier type vers le second',
      (tester) async {
    final context = await _context(tester);
    const types = <PokeType>[PokeType.psychic, PokeType.fairy];
    final gradient = typeGradient(context, types);
    expect(gradient, isA<LinearGradient>());
    expect(gradient!.colors, <Color>[
      typeTint(context, const <PokeType>[PokeType.psychic]),
      typeTint(context, const <PokeType>[PokeType.fairy]),
    ]);
    expect(typeGradient(context, const <PokeType>[PokeType.fire]), isNull);
    expect(typeGradient(context, const <PokeType>[]), isNull);
  });

  testWidgets('bordure : dégradé pour un double type, couleur sinon, '
      'imposée si donnée', (tester) async {
    final context = await _context(tester);
    final dual = typeShape(
      context,
      const <PokeType>[PokeType.water, PokeType.flying],
      radius: 16,
    );
    expect(dual, isA<GradientOutlineBorder>());
    final border = dual as GradientOutlineBorder;
    expect(border.gradient.colors, <Color>[
      typeColors[PokeType.water]!.withValues(alpha: 0.6),
      typeColors[PokeType.flying]!.withValues(alpha: 0.6),
    ]);
    expect(border.borderRadius, BorderRadius.circular(16));

    final single =
        typeShape(context, const <PokeType>[PokeType.fire], radius: 20);
    expect(single, isA<RoundedRectangleBorder>());
    expect(
      (single as RoundedRectangleBorder).side.color,
      typeColors[PokeType.fire]!.withValues(alpha: 0.6),
    );

    const gold = BorderSide(color: Color(0xFFD4A62A), width: 3);
    final forced = typeShape(
      context,
      const <PokeType>[PokeType.water, PokeType.flying],
      radius: 16,
      side: gold,
    );
    expect(forced, isA<RoundedRectangleBorder>());
    expect((forced as RoundedRectangleBorder).side, gold);
  });

  testWidgets('fond teinté : un Ink en dégradé seulement pour un double type',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const Material(
          child: Column(
            children: <Widget>[
              TypeTinted(
                key: ValueKey<String>('dual'),
                types: <PokeType>[PokeType.grass, PokeType.poison],
                child: Text('Bulbizarre'),
              ),
              TypeTinted(
                key: ValueKey<String>('single'),
                types: <PokeType>[PokeType.fire],
                child: Text('Salamèche'),
              ),
            ],
          ),
        ),
      ),
    );
    final ink = find.descendant(
      of: find.byKey(const ValueKey<String>('dual')),
      matching: find.byType(Ink),
    );
    expect(ink, findsOneWidget);
    final decoration = tester.widget<Ink>(ink).decoration! as BoxDecoration;
    expect(decoration.gradient, isA<LinearGradient>());
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('single')),
        matching: find.byType(Ink),
      ),
      findsNothing,
    );
  });

  test('Roche : un pictogramme bien distinct de celui du Sol', () {
    expect(typeIcons[PokeType.rock], Icons.diamond);
    expect(typeIcons[PokeType.ground], Icons.terrain);
    expect(typeIcons.values.toSet(), hasLength(PokeType.values.length));
  });
}
