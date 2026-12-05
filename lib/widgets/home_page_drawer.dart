import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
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
              backgroundImage: user.profilePictureUrl.isNotEmpty
                  ? NetworkImage(user.profilePictureUrl)
                  : null,
              child: user.profilePictureUrl.isEmpty
                  ? const Icon(Icons.person, color: Colors.white)
                  : null,
            ),
            decoration: BoxDecoration(color: AppColors.primaryColor),
          ),
          // ListTile(
          //   leading: const Icon(Icons.person),
          //   title: const Text('Profile'),
          //   onTap: () {
          //     Navigator.pop(context);
          //     onProfileTap?.call();
          //   },
          // ),
          // ListTile(
          //   leading: const Icon(Icons.settings),
          //   title: const Text('Settings'),
          //   onTap: () {
          //     Navigator.pop(context);
          //     onSettingsTap?.call();
          //   },
          // ),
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

// Drawer using provider
Widget buildDrawerWithProvider(
  BuildContext context, {
  required VoidCallback onSignOut,
  VoidCallback? onProfileTap,
  VoidCallback? onSettingsTap,
  List<Widget>? additionalTiles,
}) {
  return Consumer<HomeDataProvider>(
    builder: (context, provider, _) {
      if (provider.loading) {
        return const Drawer(child: Center(child: CircularProgressIndicator()));
      }

      if (provider.error != null) {
        return Drawer(child: Center(child: Text('Error: ${provider.error}')));
      }

      final user = provider.user;
      if (user == null)
        return const Drawer(child: Center(child: Text('Please sign in.')));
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
