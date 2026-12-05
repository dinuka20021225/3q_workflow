import 'package:material_ui/material_ui.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/models/user_model.dart';

import 'user_avatar.dart';

class CustomDrawer extends StatelessWidget {
  final UserModel user;
  final VoidCallback onSignOut;
  final VoidCallback? onProfileTap;
  final List<Widget>? additionalTiles;

  const CustomDrawer({
    Key? key,
    required this.user,
    required this.onSignOut,
    this.onProfileTap,
    this.additionalTiles,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          UserAccountsDrawerHeader(
            accountName: Text(user.name),
            accountEmail: Text(user.email),
            currentAccountPicture: UserAvatar.forUser(user, radius: 36),
            decoration: BoxDecoration(color: AppColors.primaryColor),
          ),
          if (onProfileTap != null)
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Profile'),
              onTap: () {
                Navigator.pop(context);
                onProfileTap!();
              },
            ),
          if (additionalTiles != null) ...additionalTiles!,
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign Out'),
            onTap: () {
              Navigator.pop(context);
              onSignOut();
            },
          ),
        ],
      ),
    );
  }
}
