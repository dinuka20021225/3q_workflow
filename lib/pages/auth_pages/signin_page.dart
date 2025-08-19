import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SigninPage extends StatefulWidget {
  const SigninPage({super.key});

  @override
  State<SigninPage> createState() => _SigninPageState();
}

class _SigninPageState extends State<SigninPage> {
  // form key
  final _formKey = GlobalKey<FormState>();

  // Controllers for text fields
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false; // loading state

  // sign in method
  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isLoading = true;
    });
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();
      await AuthService().signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      // Navigate to main page after successful sign in
      GoRouter.of(context).go('/mainPage');
    } catch (error) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("$error"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      //appBar: AppBar(),
      backgroundColor: AppColors.whiteColor,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset(
                          "lib/assets/Workflow (1).png",
                          width: 70,
                        ),
                        SizedBox(height: 10),
                        Text(
                          "Welcome Back!",
                          style: AppTextStyle.headline1,
                        ),
                        Text("Sign in to continue managing your tasks",
                            style: AppTextStyle.bodyText1),
                        SizedBox(height: 30),
                        CustomTextFormField(
                          hintText: "ex: 3qinfo01@gmail.com",
                          controller: _emailController,
                          obscureText: false,
                          keyboardType: TextInputType.emailAddress,
                          label: "Email",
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
                        SizedBox(height: 10),
                        CustomTextFormField(
                          hintText: "ex: 3QWorkflow@123",
                          controller: _passwordController,
                          obscureText: true,
                          keyboardType: TextInputType.visiblePassword,
                          label: "Password",
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return "Please enter your password";
                            } else if (value.length < 6) {
                              return "Password must be at least 6 characters";
                            }
                            return null;
                          },
                        ),
                        SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            CustomTextButton(
                              text: "Forgot Password?",
                              onPressed: () {
                                GoRouter.of(context).push("/forgotPassword");
                              },
                            ),
                          ],
                        ),
                        SizedBox(height: 10),
                        CustomButton(
                            text: "Sign in",
                            onPressed: () {
                              if (_formKey.currentState!.validate()) {
                                _signIn();
                              }
                            }),
                        SizedBox(height: 40),
                        Row(children: [
                          Expanded(
                            child: Divider(
                              color: AppColors.blackColor,
                              thickness: 1.5,
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            "OR",
                            style: AppTextStyle.bodyText1,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Divider(
                              color: AppColors.blackColor,
                              thickness: 1.5,
                            ),
                          ),
                        ]),
                        SizedBox(height: 30),
                        Text(
                          "Don't have an account?",
                          style: AppTextStyle.bodyText1,
                        ),
                        CustomTextButton(
                          text: 'Create Account',
                          onPressed: () {
                            GoRouter.of(context).go("/signup");
                          },
                        )
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_isLoading)
              Container(
                color: Colors.black.withOpacity(0.5),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.primaryColor),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
