import 'dart:io';

import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:svg_flutter/svg.dart';

class SignoutPage extends StatefulWidget {
  const SignoutPage({super.key});

  @override
  State<SignoutPage> createState() => _SignoutPageState();
}

class _SignoutPageState extends State<SignoutPage> {
  final ImagePicker _picker = ImagePicker();
  File? _profileImage;

  UserModel? _currentUser;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final user = await AuthService().getCurrentUserModel();
      if (!mounted) return;
      setState(() {
        _currentUser = user;
        _nameController.text = user?.name ?? '';
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      _loadError = e.toString();
      print("Error loading user: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null && mounted) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    if (_currentUser == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      String profileImageUrl = _currentUser!.profilePictureUrl;

      if (_profileImage != null) {
        profileImageUrl = await AuthService().uploadProfileImage(
          _profileImage!,
          _currentUser!.id,
        );
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.id)
          .update({
            'name': _nameController.text.trim(),
            'profilePictureUrl': profileImageUrl,
            'updatedAt': FieldValue.serverTimestamp(),
          });

      if (!mounted) return;
      UtilsFunctions().showSnackBar(context, 'Profile updated successfully!');

      await _loadUser();
      if (mounted) GoRouter.of(context).go('/');
    } catch (e) {
      print("Error saving changes: $e");
      if (!mounted) return;
      UtilsFunctions().showSnackBar(context, 'Failed to save changes: $e');
    } finally {
      if (mounted)
        setState(() {
          _isSaving = false;
        });
    }
  }

  Future<void> _signOut() async {
    try {
      await AuthService().signOut();
      if (mounted) GoRouter.of(context).go('/signin');
    } catch (e) {
      print("Error signing out: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to sign out: $e')));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null || (!_isLoading && _currentUser == null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: Center(
          child: Text(
            _loadError ?? 'Your account profile could not be loaded.',
          ),
        ),
      );
    }
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: AppBar(backgroundColor: AppColors.whiteColor, elevation: 0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 65,
                            backgroundColor: AppColors.greyColor.withValues(
                              alpha: 0.2,
                            ),
                            backgroundImage: _profileImage != null
                                ? FileImage(_profileImage!)
                                : (_currentUser!.profilePictureUrl.isNotEmpty
                                          ? NetworkImage(
                                              _currentUser!.profilePictureUrl,
                                            )
                                          : null)
                                      as ImageProvider<Object>?,
                            child:
                                _profileImage == null &&
                                    _currentUser!.profilePictureUrl.isEmpty
                                ? SvgPicture.asset(
                                    "lib/assets/user-regular-full.svg",
                                    width: 45,
                                    colorFilter: const ColorFilter.mode(
                                      AppColors.darkPrimaryColor,
                                      BlendMode.srcIn,
                                    ),
                                  )
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 2,
                            child: IconButton(
                              icon: CircleAvatar(
                                backgroundColor: AppColors.blackColor,
                                child: const FaIcon(
                                  FontAwesomeIcons.pen,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              onPressed: _pickImage,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Form(
                        key: _formKey,
                        child: Column(
                          children: [
                            CustomTextFormField(
                              hintText: "Enter Your Name",
                              controller: _nameController,
                              obscureText: false,
                              keyboardType: TextInputType.text,
                              label: "Edit Name",
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                ElevatedButton(
                                  onPressed: _isSaving ? null : _saveChanges,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryColor,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 12,
                                    ),
                                  ),
                                  child: _isSaving
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.primaryColor,
                                          ),
                                        )
                                      : const Text(
                                          "Save Changes",
                                          style: TextStyle(
                                            color: AppColors.whiteColor,
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Center(
                child: CustomButton(text: "Sign Out", onPressed: _signOut),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
