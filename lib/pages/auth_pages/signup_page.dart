import '../../models/input_validation.dart';

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:svg_flutter/svg.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _reEmailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _rePasswordController = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  File? _profileImage;

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null && mounted) {
      setState(() => _profileImage = File(pickedFile.path));
    }
  }

  Future<void> _signUp() async {
    if (_isLoading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);

    try {
      await AuthService().createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        name: _nameController.text.trim(),
        profileImage: _profileImage,
      );

      // Navigate to home page and fetch fresh data
      if (!mounted) return;
      GoRouter.of(context).go('/main');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _reEmailController.dispose();
    _passwordController.dispose();
    _rePasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Create Your Account",
                        style: AppTextStyle.headline2,
                      ),
                      const SizedBox(height: 5),
                      const Text("Sign up to start organizing your workflow"),
                      const SizedBox(height: 30),
                      Center(
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 65,
                              backgroundColor: AppColors.greyColor.withValues(
                                alpha: 0.2,
                              ),
                              backgroundImage: _profileImage != null
                                  ? FileImage(_profileImage!)
                                  : null,
                              child: _profileImage == null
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
                                    FontAwesomeIcons.camera,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                                onPressed: _pickImage,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      CustomTextFormField(
                        label: "Name",
                        hintText: "ex: Nimal",
                        controller: _nameController,
                        validator: (value) => value == null || value.isEmpty
                            ? "Please enter your name"
                            : null,
                        obscureText: false,
                        keyboardType: TextInputType.text,
                      ),
                      const SizedBox(height: 10),
                      CustomTextFormField(
                        label: "Email",
                        hintText: "ex: 3qinfo01@gmail.com",
                        controller: _emailController,
                        validator: validateEmail,
                        obscureText: false,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 10),
                      CustomTextFormField(
                        label: "Re-Enter Email",
                        controller: _reEmailController,
                        validator: (value) {
                          if (value != _emailController.text)
                            return "Emails do not match";
                          return null;
                        },
                        hintText: '',
                        obscureText: false,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 10),
                      CustomTextFormField(
                        label: "Password",
                        hintText: "ex: 3QWorkflow@123",
                        controller: _passwordController,
                        obscureText: true,
                        validator: (value) {
                          if (value == null || value.length < 6) {
                            return "Password must be at least 6 chars";
                          }
                          return null;
                        },
                        keyboardType: TextInputType.visiblePassword,
                      ),
                      const SizedBox(height: 10),
                      CustomTextFormField(
                        label: "Re-Enter Password",
                        controller: _rePasswordController,
                        obscureText: true,
                        validator: (value) {
                          if (value != _passwordController.text)
                            return "Passwords do not match";
                          return null;
                        },
                        hintText: '',
                        keyboardType: TextInputType.visiblePassword,
                      ),
                      const SizedBox(height: 30),
                      CustomButton(text: "Sign Up", onPressed: _signUp),
                      const SizedBox(height: 10),
                      Center(
                        child: CustomTextButton(
                          text: "Already have an account? Sign In",
                          onPressed: () => GoRouter.of(context).go("/"),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withValues(alpha: 0.5),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
