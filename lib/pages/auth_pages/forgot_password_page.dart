import 'package:_3q_workflow/widgets/appearance_button.dart';

import '../../models/input_validation.dart';

import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final TextEditingController _emailController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // Method to show success dialog
  void _showSuccessDialog(String email) {
    UtilsFunctions().showDialogBox(
      context: context,
      title: 'Success',
      content:
          'A password reset link has been sent to $email. Please check your inbox.',
      icon: FontAwesomeIcons.circleCheck,
    );
  }

  // Method to show error dialog
  void _showErrorDialog(String error) {
    UtilsFunctions().showDialogBox(
      context: context,
      title: 'Error',
      content: error,
      icon: FontAwesomeIcons.triangleExclamation,
    );
  }

  // Method to send password reset link
  Future<void> _sendPasswordResetLink(String email) async {
    if (_isLoading) return;
    try {
      if (_formKey.currentState!.validate()) {
        setState(() {
          _isLoading = true;
        });

        await AuthService().resetPassword(email.trim());
        if (!mounted) return;

        setState(() {
          _isLoading = false;
        });

        _showSuccessDialog(email);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _showErrorDialog('Failed to send reset link: $error');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        actions: const [AppearanceButton()],
        title: const Text('Forgot Password'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CustomTextFormField(
                    controller: _emailController,
                    label: "Email",
                    obscureText: false,
                    validator: validateEmail,
                    hintText: '3qinfo01@gmail.com',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 30),
                  if (_isLoading)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: CircularProgressIndicator(
                        color: Theme.of(context).primaryColor,
                      ),
                    )
                  else
                    CustomButton(
                      text: "Send Reset Link",
                      onPressed: () {
                        _sendPasswordResetLink(_emailController.text);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
