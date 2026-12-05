import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_model.dart';
import '../provider/home_data_provider.dart';
import 'workspace_role_ring.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.userId,
    this.firstName,
    this.lastName,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
  }) : _profile = null;

  UserAvatar.forUser(
    UserModel user, {
    super.key,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
  }) : _profile = user,
       name = user.name,
       userId = user.id,
       firstName = user.firstName,
       lastName = user.lastName;

  final UserModel? _profile;
  final String name;
  final String? userId;
  final String? firstName;
  final String? lastName;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final assignedColor = context.select<HomeDataProvider?, int?>(
      (data) => data?.avatarColor(userId),
    );
    final background = assignedColor == null
        ? backgroundColor
        : Color(assignedColor);
    final foreground = assignedColor == null
        ? foregroundColor
        : background!.computeLuminance() > 0.179
        ? Colors.black
        : Colors.white;
    final parts = firstName != null || lastName != null
        ? [firstName ?? '', lastName ?? '']
        : name.trim().split(RegExp(r'\s+')).take(2);
    final initials = parts
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .map((part) => part.characters.first)
        .join()
        .toUpperCase();

    final role = context.select<HomeDataProvider?, WorkspaceRole?>((data) {
      if (data == null || data.workspace == null) return null;
      if (data.isUnassigned && userId != data.userId) return null;
      final profile = data.userById(userId) ?? _profile;
      return profile == null ? null : data.roleFor(profile);
    });
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: background,
      foregroundColor: foreground,
      child: initials.isEmpty
          ? Icon(Icons.person, size: radius)
          : Padding(
              padding: EdgeInsets.all(radius / 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: radius,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
    );
    return role == null ? avatar : WorkspaceRoleRing(role: role, child: avatar);
  }
}
