import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/small_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late Future<List<UserModel>> _usersFuture;
  String? _currentUserId;
  bool _isAdmin = false;
  final AuthService _authService = AuthService();
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  TextEditingController _searchController = TextEditingController();
  List<UserModel> _allUsers = [];
  List<UserModel> _filteredUsers = [];

  @override
  void initState() {
    super.initState();
    _currentUserId = _firebaseAuth.currentUser?.uid;
    _checkAdminStatus();
    _usersFuture = _fetchUsers();
  }

  Future<void> _checkAdminStatus() async {
    final isAdmin = await _authService.isAdmin();
    if (mounted) {
      setState(() {
        _isAdmin = isAdmin;
      });
    }
  }

  Future<List<UserModel>> _fetchUsers() async {
    try {
      final snapshot = await _firestore.collection('users').get();
      final allUsers = snapshot.docs
          .map((doc) => UserModel.fromJson({...doc.data(), 'id': doc.id}))
          .toList();

      // Sort: current user first, then admins, then others
      allUsers.sort((a, b) {
        if (a.id == _currentUserId) return -1;
        if (b.id == _currentUserId) return 1;
        if (a.isAdmin && !b.isAdmin) return -1;
        if (!a.isAdmin && b.isAdmin) return 1;
        return a.name.compareTo(b.name);
      });

      if (!mounted) return allUsers;
      // Set both full and filtered lists
      setState(() {
        _allUsers = allUsers;
        _filteredUsers = allUsers;
      });

      return allUsers;
    } catch (e) {
      print("Error fetching users: $e");
      rethrow;
    }
  }

  void _filterUsers(String query) {
    final filtered = _allUsers.where((user) {
      final nameLower = user.name.toLowerCase();
      final queryLower = query.toLowerCase();
      return nameLower.contains(queryLower);
    }).toList();

    setState(() {
      _filteredUsers = filtered;
    });
  }

  Future<void> _deleteUser(UserModel user) async {
    final currentUser = _firebaseAuth.currentUser;
    if (currentUser == null || !_isAdmin) return;

    final isTopAdmin = currentUser.email == 'jiquilts@sltnet.lk';

    // Rule 1: No one can delete themselves
    if (user.id == _currentUserId) return;

    // Rule 2: No one can delete the top admin
    if (user.email == 'jiquilts@sltnet.lk') {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot delete the top admin'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Rule 3: Regular admins can't delete other admins
    if (user.isAdmin && !isTopAdmin) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Only top admin can remove other admins'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirm Deletion'),
          content: Text(
            'Are you sure you want to delete ${user.name}? This will remove all their data including their profile photo. This removes their app profile; it does not delete their sign-in account.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      // Delete user data in a batch to ensure atomic operation
      final batch = _firestore.batch();

      // 1. Delete the user document
      final userRef = _firestore.collection('users').doc(user.id);
      batch.delete(userRef);

      // Commit the batch
      await batch.commit();

      // 3. Delete profile photo from storage if it exists
      if (user.profilePictureUrl.isNotEmpty) {
        try {
          // Extract the path from the URL
          final photoRef = _storage.refFromURL(user.profilePictureUrl);
          await photoRef.delete();
        } catch (e) {
          print("Error deleting profile photo: $e");
        }
      }

      if (context.mounted) {
        setState(() {
          _usersFuture = _fetchUsers();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${user.name} app profile has been removed'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete user: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.whiteColor,
        surfaceTintColor: AppColors.whiteColor,
        title: Text("3Q Users", style: AppTextStyle.headline2),
      ),
      backgroundColor: AppColors.whiteColor,
      body: SafeArea(
        child: FutureBuilder<List<UserModel>>(
          future: _usersFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primaryColor),
              );
            }

            if (snapshot.hasError || !snapshot.hasData) {
              return const Center(child: Text('Failed to load users.'));
            }

            //final users = snapshot.data!;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by username...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: _filterUsers,
                  ),
                ),
                Expanded(
                  child: _filteredUsers.isEmpty
                      ? const Center(child: Text("No users found."))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: _filteredUsers.length,
                          itemBuilder: (context, index) {
                            final user = _filteredUsers[index];
                            final isCurrentUser = user.id == _currentUserId;
                            final displayName = isCurrentUser
                                ? "${user.name} (You)"
                                : user.name;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: isCurrentUser
                                    ? AppColors.onlineColor
                                    : AppColors.whiteColor,
                                border: Border.all(
                                  color: user.isAdmin
                                      ? AppColors.primaryColor
                                      : Colors.transparent,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.blackColor.withValues(
                                      alpha: 0.1,
                                    ),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  children: [
                                    Stack(
                                      children: [
                                        CircleAvatar(
                                          radius: 40,
                                          backgroundImage:
                                              user.profilePictureUrl.isNotEmpty
                                              ? NetworkImage(
                                                  user.profilePictureUrl,
                                                )
                                              : null,
                                          child: user.profilePictureUrl.isEmpty
                                              ? const Icon(
                                                  Icons.person,
                                                  size: 40,
                                                )
                                              : null,
                                        ),
                                        if (user.isAdmin)
                                          Positioned(
                                            bottom: 0,
                                            right: 0,
                                            child: Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: const BoxDecoration(
                                                color: AppColors.primaryColor,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.star,
                                                color: Colors.white,
                                                size: 16,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      displayName,
                                      style: AppTextStyle.headline3,
                                    ),
                                    Text(
                                      user.email,
                                      style: AppTextStyle.bodyText1,
                                    ),
                                    if (_isAdmin &&
                                        !isCurrentUser &&
                                        (user.email != 'jiquilts@sltnet.lk') &&
                                        (!user.isAdmin ||
                                            (_firebaseAuth.currentUser?.email ==
                                                'jiquilts@sltnet.lk')))
                                      SmallButton(
                                        text: "Remove User",
                                        onPressed: () => _deleteUser(user),
                                        icon: FontAwesomeIcons.userXmark,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
