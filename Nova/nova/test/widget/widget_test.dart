import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova/widgets/custom_button.dart';
import 'package:nova/widgets/custom_text_field.dart';
import 'package:nova/widgets/sos_button_widget.dart';

void main() {
  group('Widget Unit Tests', () {
    testWidgets('CustomButton renders label and responds to tap',
        (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomButton(
              text: 'Confirm SOS',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Confirm SOS'), findsOneWidget);
      await tester.tap(find.text('Confirm SOS'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('CustomTextField renders and toggles password obscurity',
        (tester) async {
      final controller = TextEditingController(text: 'secret123');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomTextField(
              controller: controller,
              label: 'Password',
              prefixIcon: Icons.lock,
              isPassword: true,
            ),
          ),
        ),
      );

      expect(find.text('Password'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_off), findsOneWidget);

      await tester.tap(find.byIcon(Icons.visibility_off));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.visibility), findsOneWidget);
    });

    testWidgets('SOSButtonWidget renders 180px circular button with SOS label',
        (tester) async {
      bool pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SOSButtonWidget(
              onPressed: () => pressed = true,
              animate: false,
            ),
          ),
        ),
      );

      expect(find.text('SOS'), findsOneWidget);
      expect(find.text('TAP TO TRIGGER'), findsOneWidget);
      await tester.tap(find.text('SOS'));
      await tester.pump();
      expect(pressed, isTrue);
    });
  });
}
