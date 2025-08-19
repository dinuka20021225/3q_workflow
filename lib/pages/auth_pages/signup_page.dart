import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:svg_flutter/svg.dart';

import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/services/auth_service.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  // Form key
  final _formKey = GlobalKey<FormState>();

  // loading state
  bool _isLoading = false;

  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _reEnterEmailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _reEnterPasswordController =
      TextEditingController();

  final ImagePicker _picker = ImagePicker();
  File? _profileImage;

  // Auth service
  final AuthService _authService = AuthService();

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _signUp() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isLoading = true);

      try {
        await _authService.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
          name: _nameController.text.trim(),
          profileImage: _profileImage,
        );

        // Navigate to main page after successful signup
        GoRouter.of(context).go('/mainPage');
      } catch (e) {
        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _reEnterEmailController.dispose();
    _passwordController.dispose();
    _reEnterPasswordController.dispose();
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
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Create Your Account",
                            style: AppTextStyle.headline2),
                        const SizedBox(height: 5),
                        const Text("Sign up to start organizing your workflow"),
                        const SizedBox(height: 30),

                        // Profile Image Picker
                        Center(
                          child: Stack(
                            children: [
                              CircleAvatar(
                                radius: 65,
                                backgroundColor:
                                    AppColors.greyColor.withOpacity(0.2),
                                backgroundImage: _profileImage != null
                                    ? FileImage(_profileImage!)
                                    : null,
                                child: _profileImage == null
                                    ? SvgPicture.asset(
                                        "lib/assets/user-regular-full.svg",
                                        width: 45,
                                        color: AppColors.darkPrimaryColor,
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

                        // Form Fields
                        CustomTextFormField(
                          label: "Name",
                          hintText: "ex: Nimal",
                          controller: _nameController,
                          obscureText: false,
                          keyboardType: TextInputType.text,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return "Please enter your name";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),

                        CustomTextFormField(
                          label: "Email",
                          hintText: "ex: 3qinfo01@gmail.com",
                          controller: _emailController,
                          obscureText: false,
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return "Please enter your email";
                            } else if (!RegExp(r'^[^@]+@[^@]+\.[^@]+')
                                .hasMatch(value)) {
                              return "Please enter a valid email address";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),

                        CustomTextFormField(
                          label: "Re-Enter Email",
                          hintText: "",
                          controller: _reEnterEmailController,
                          obscureText: false,
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return "Please re-enter your email";
                            } else if (value != _emailController.text) {
                              return "Emails do not match";
                            } else if (!RegExp(r'^[^@]+@[^@]+\.[^@]+')
                                .hasMatch(value)) {
                              return "Please enter a valid email address";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),

                        CustomTextFormField(
                          label: "Password",
                          hintText: "ex: 3QWorkflow@123",
                          controller: _passwordController,
                          obscureText: true,
                          keyboardType: TextInputType.visiblePassword,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return "Please enter your password";
                            } else if (value.length < 6) {
                              return "Password must be at least 6 characters long";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),

                        CustomTextFormField(
                          label: "Re-Enter Password",
                          hintText: "",
                          controller: _reEnterPasswordController,
                          obscureText: true,
                          keyboardType: TextInputType.visiblePassword,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return "Please re-enter your password";
                            } else if (value != _passwordController.text) {
                              return "Passwords do not match";
                            } else if (value.length < 6) {
                              return "Password must be at least 6 characters long";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 30),

                        CustomButton(
                          text: "Sign Up",
                          onPressed: () {
                            if (!_isLoading) {
                              _signUp();
                            }
                          },
                        ),
                        const SizedBox(height: 10),

                        Center(
                          child: CustomTextButton(
                            text: "Already have an account? Sign In",
                            onPressed: () {
                              GoRouter.of(context).go("/");
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(
                child: CircularProgressIndicator(
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.primaryColor),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
