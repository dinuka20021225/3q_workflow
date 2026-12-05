import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class AppearanceButton extends StatelessWidget {
  const AppearanceButton({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<ValueNotifier<ThemeMode>?>();
    if (appearance == null) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: appearance,
      builder: (context, mode, _) => PopupMenuButton<ThemeMode>(
        tooltip: 'Appearance',
        icon: Icon(
          Theme.of(context).brightness == Brightness.dark
              ? Icons.dark_mode_outlined
              : Icons.light_mode_outlined,
        ),
        onSelected: (mode) => appearance.value = mode,
        itemBuilder: (_) => [
          for (final (value, label) in const [
            (ThemeMode.system, 'Use device setting'),
            (ThemeMode.light, 'Light'),
            (ThemeMode.dark, 'Dark'),
          ])
            CheckedPopupMenuItem(
              value: value,
              checked: mode == value,
              child: Text(label),
            ),
        ],
      ),
    );
  }
}
