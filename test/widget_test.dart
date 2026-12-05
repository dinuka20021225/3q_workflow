import 'package:_3q_workflow/main.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('App entry widget can be constructed', () {
    expect(const MyApp(), isA<StatelessWidget>());
  });

  testWidgets('Required field validates and accepts user input', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final formKey = GlobalKey<FormState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: CustomTextFormField(
              hintText: 'Enter project name',
              label: 'Project name',
              controller: controller,
              obscureText: false,
              keyboardType: TextInputType.text,
              validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Required' : null,
            ),
          ),
        ),
      ),
    );

    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Website redesign');
    expect(formKey.currentState!.validate(), isTrue);
    await tester.pump();
    expect(find.text('Required'), findsNothing);
    expect(controller.text, 'Website redesign');
  });
}
