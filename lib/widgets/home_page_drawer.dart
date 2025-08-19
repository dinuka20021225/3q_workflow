import 'package:flutter/material.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/models/user_model.dart';

class CustomDrawer extends StatelessWidget {
  final UserModel user;
  final VoidCallback onSignOut;
  final VoidCallback? onProfileTap;
  final VoidCallback? onSettingsTap;
  final List<Widget>? additionalTiles;

  const CustomDrawer({
    Key? key,
    required this.user,
    required this.onSignOut,
    this.onProfileTap,
    this.onSettingsTap,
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
            currentAccountPicture: CircleAvatar(
              backgroundImage: NetworkImage(user.profilePictureUrl),
            ),
            decoration: BoxDecoration(
              color: AppColors.primaryColor,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profile'),
            onTap: () {
              Navigator.pop(context);
              onProfileTap?.call();
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('Settings'),
            onTap: () {
              Navigator.pop(context);
              onSettingsTap?.call();
            },
          ),
          // Add any additional tiles if provided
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

// Usage example with FutureBuilder
Widget buildDrawerWithFuture(
  BuildContext context, {
  required Future<Map<String, dynamic>> loadDataFuture,
  required VoidCallback onSignOut,
  VoidCallback? onProfileTap,
  VoidCallback? onSettingsTap,
  List<Widget>? additionalTiles,
}) {
  return FutureBuilder(
    future: loadDataFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Drawer(child: Center(child: CircularProgressIndicator()));
      }

      if (snapshot.hasError) {
        return Drawer(
          child: Center(
            child: Text('Error: ${snapshot.error}'),
          ),
        );
      }

      if (!snapshot.hasData) {
        return const Drawer(
          child: Center(child: Text('No data available')),
        );
      }

      final user = snapshot.data!['user'] as UserModel;

      return CustomDrawer(
        user: user,
        onSignOut: onSignOut,
        onProfileTap: onProfileTap,
        onSettingsTap: onSettingsTap,
        additionalTiles: additionalTiles,
      );
    },
  );
}
