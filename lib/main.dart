import 'package:shared_preferences/shared_preferences.dart';

import 'constants/workflow_theme.dart';

import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/routers/router.dart';
import 'package:_3q_workflow/services/workspace_service.dart';
// calendar_date_picker2 looks up the Flutter Material localization type.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    as flutter
    show DefaultMaterialLocalizations, Theme, ThemeData;
import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart'; // <- import provider package

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final preferences = SharedPreferencesAsync();
  final saved = await preferences.getString('appearance');
  final appearance = ValueNotifier(
    ThemeMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => ThemeMode.system,
    ),
  );
  appearance.addListener(
    () => preferences.setString('appearance', appearance.value.name),
  );
  runApp(
    ChangeNotifierProvider.value(
      value: appearance,
      child: MyApp(appearance: appearance),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.appearance});
  final ValueNotifier<ThemeMode> appearance;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final _session = HomeDataProvider(workspace: WorkspaceService());
  late final _router = createAppRouter(_session);
  late final _light = workflowTheme(Brightness.light);
  late final _dark = workflowTheme(Brightness.dark);
  final _calendarLight = flutter.ThemeData.light();
  final _calendarDark = flutter.ThemeData.dark();

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _session,
      child: ValueListenableBuilder(
        valueListenable: widget.appearance,
        builder: (context, mode, _) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          // The task calendar uses Flutter Material alongside material_ui.
          localizationsDelegates: const [
            flutter.DefaultMaterialLocalizations.delegate,
          ],
          theme: _light,
          darkTheme: _dark,
          themeMode: mode,
          builder: (context, child) => flutter.Theme(
            data: Theme.of(context).brightness == Brightness.dark
                ? _calendarDark
                : _calendarLight,
            child: child!,
          ),
          routerConfig: _router,
        ),
      ),
    );
  }
}
