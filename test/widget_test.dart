import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:office_forge/main.dart';

void main() {
  testWidgets('OfficeForge validates key and generates XML',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OfficeForgeApp());

    expect(find.text('OfficeForge'), findsOneWidget);
    expect(find.text('DEPLOYMENT CONFIGURATION (ODT)'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'ABCDE-12345-FGHIJ-67890-KLMNP',
    );
    await tester.tap(find.text('Validate Key'));
    await tester.pump();

    expect(find.text('ACTIVATION STATUS: KEY FORMAT VALID'), findsOneWidget);

    final genBtn = find.text('Generate configuration.xml');
    await tester.ensureVisible(genBtn);
    await tester.pumpAndSettle();
    await tester.tap(genBtn);
    await tester.pumpAndSettle();

    expect(find.text('Generated configuration.xml'), findsOneWidget);
  });
}
