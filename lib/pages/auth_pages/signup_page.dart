import 'package:_3q_workflow/widgets/appearance_button.dart';

import '../../models/input_validation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/routers/route_paths.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';

import '../../widgets/loading_status.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _reEmailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _rePasswordController = TextEditingController();

  Future<void> _signUp() async {
    if (_isLoading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final router = GoRouter.maybeOf(context);
    final uri = router?.routeInformationProvider.value.uri;
    final destination = uri == null ? null : authDestination(uri);
    setState(() => _isLoading = true);

    try {
      await AuthService().createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
      );

      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        router?.go(destination ?? '/main');
      }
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
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _reEmailController.dispose();
    _passwordController.dispose();
    _rePasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(actions: const [AppearanceButton()]),
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: ((MediaQuery.sizeOf(context).width - 440) / 2)
                      .clamp(20, double.infinity),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Create account", style: AppTextStyle.headline2),
                      const SizedBox(height: 5),

                      const SizedBox(height: 24),
                      CustomTextFormField(
                        label: "First name",
                        hintText: "ex: Nimal",
                        controller: _firstNameController,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? "Please enter your first name"
                            : null,
                        obscureText: false,
                        keyboardType: TextInputType.name,
                      ),
                      const SizedBox(height: 10),
                      CustomTextFormField(
                        label: "Last name",
                        hintText: "ex: Perera",
                        controller: _lastNameController,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? "Please enter your last name"
                            : null,
                        obscureText: false,
                        keyboardType: TextInputType.name,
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
                        hintText: "Enter your password",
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
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go(
                                authLocation(
                                  '/signin',
                                  authDestination(
                                    GoRouterState.of(context).uri,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_isLoading)
            Positioned.fill(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: const LoadingStatus('Creating your account…'),
              ),
            ),
        ],
      ),
    );
  }
}
