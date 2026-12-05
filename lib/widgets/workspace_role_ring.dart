import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';

(String, IconData, Color) _roleStyle(BuildContext context, WorkspaceRole role) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (role) {
    WorkspaceRole.owner => (
      'Owner',
      Icons.workspace_premium_outlined,
      dark ? const Color(0xFFF4CE81) : const Color(0xFF805100),
    ),
    WorkspaceRole.departmentHead => (
      'Dept. Head',
      Icons.shield_outlined,
      dark ? const Color(0xFFA9C8FF) : const Color(0xFF1555A3),
    ),
    WorkspaceRole.member => (
      'Member',
      Icons.person_outline,
      dark ? const Color(0xFFA6E8C9) : const Color(0xFF246849),
    ),
    WorkspaceRole.unassigned => (
      'Unassigned',
      Icons.person_add_alt_outlined,
      dark ? const Color(0xFFCACCD4) : const Color(0xFF555D6A),
    ),
  };
}

class WorkspaceRoleRing extends StatelessWidget {
  const WorkspaceRoleRing({super.key, required this.role, required this.child});

  final WorkspaceRole role;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = _roleStyle(context, role);
    return Tooltip(
      message: label,
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(width: 2, color: color),
            ),
            child: child,
          ),
          PositionedDirectional(
            bottom: 0,
            end: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                shape: BoxShape.circle,
                border: Border.all(color: color),
              ),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(icon, color: color, size: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
