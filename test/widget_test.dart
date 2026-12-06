import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/widgets/project_team.dart';
import 'package:_3q_workflow/widgets/user_avatar.dart';
import 'package:_3q_workflow/widgets/focus_panel.dart';
import 'package:_3q_workflow/widgets/appearance_button.dart';
import 'package:provider/provider.dart';
import 'package:_3q_workflow/main.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('App entry widget can be constructed', () {
    expect(
      MyApp(appearance: ValueNotifier(ThemeMode.system)),
      isA<StatefulWidget>(),
    );
  });

  testWidgets('Appearance changes from light to dark and back', (tester) async {
    final appearance = ValueNotifier(ThemeMode.light);
    addTearDown(appearance.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appearance,
        child: ValueListenableBuilder(
          valueListenable: appearance,
          builder: (_, mode, _) => MaterialApp(
            themeMode: mode,
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            home: Scaffold(appBar: AppBar(actions: const [AppearanceButton()])),
          ),
        ),
      ),
    );
    for (final (label, brightness) in [
      ('Dark', Brightness.dark),
      ('Light', Brightness.light),
    ]) {
      await tester.tap(find.byTooltip('Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<ThemeMode>, label),
      );
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(AppearanceButton))).brightness,
        brightness,
      );
    }
  });

  testWidgets('Focus panel aligns with both edges at narrow and wide sizes', (
    tester,
  ) async {
    const panel = FocusPanel(icon: Icons.checklist, title: 'Today’s Work');
    for (final width in [280.0, 680.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [panel],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(FocusPanel)).width, width);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Project team groups assignments and caps card avatars at three',
    (tester) async {
      final tasks = [
        for (final name in ['Asha', 'Asha', 'Kasun', 'Nimal', 'Sadamali'])
          TaskModel(
            title: 'Task for $name',
            startDate: DateTime(2026),
            endDate: DateTime(2026),
            assignedUserId: name,
            assignedUserName: name,
          ),
      ];
      Future<void> show(bool compact) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProjectTeam(tasks: tasks, compact: compact),
          ),
        ),
      );
      await show(true);
      expect(find.byType(UserAvatar), findsNWidgets(3));
      expect(find.text('+1'), findsOneWidget);
      await show(false);
      expect(find.byType(UserAvatar), findsNWidgets(4));
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('2 tasks'), findsOneWidget);
    },
  );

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
