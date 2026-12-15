import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tino/core/theme/tino_theme.dart';
import 'package:tino/features/settings/presentation/settings_rows.dart';

/// As linhas de Ajustes tiram os filhos da semântica; o toque do leitor de
/// tela (TalkBack) tem de chegar à linha.
void main() {
  testWidgets('leitor de tela liga a chave e abre o link', (tester) async {
    final semantics = tester.ensureSemantics();
    var on = false;
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTinoLightTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                SettingsSwitchRow(
                  title: 'Vibração',
                  value: on,
                  onChanged: (v) => setState(() => on = v),
                ),
                SettingsLinkRow(
                  title: 'Sobre o Tino',
                  onPressed: () => opened++,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final row = find.bySemanticsLabel('Vibração');
    expect(
      tester.getSemantics(row),
      isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true),
    );
    tester.semantics.tap(find.semantics.byLabel('Vibração'));
    await tester.pumpAndSettle();
    expect(on, isTrue);
    expect(
      tester.getSemantics(row),
      isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
    );

    tester.semantics.tap(find.semantics.byLabel('Sobre o Tino'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    semantics.dispose();
  });
}
