import 'package:_3q_workflow/widgets/appearance_button.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../provider/home_data_provider.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/loading_status.dart';

class SignoutPage extends StatefulWidget {
  const SignoutPage({super.key});

  @override
  State<SignoutPage> createState() => _SignoutPageState();
}

class _SignoutPageState extends State<SignoutPage> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await AuthService().signOut();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to sign out: $error')));
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final user = data.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        leading: context.canPop()
            ? null
            : BackButton(onPressed: () => context.go('/main')),
        actions: [
          const AppearanceButton(),
          IconButton(
            tooltip: 'Sign Out',
            onPressed: _signingOut ? null : _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (user != null) _ProfileForm(key: ValueKey(user.id), user: user),
          if (_signingOut)
            ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: const LoadingStatus('Signing out…'),
            )
          else if (user == null)
            Center(
              child: data.profileError == null
                  ? const LoadingStatus('Loading your profile…')
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Unable to load your profile: ${data.profileError}',
                        ),
                        TextButton(
                          onPressed: data.retry,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({super.key, required this.user});

  final UserModel user;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(
    text: widget.user.editableFirstName,
  );
  late final _lastName = TextEditingController(
    text: widget.user.editableLastName,
  );
  String? _pendingMessage;

  Future<void> _changeCredentials({required bool email}) async {
    final account = FirebaseAuth.instance.currentUser;
    final currentEmail = account?.email;
    if (account == null || currentEmail == null || _pendingMessage != null)
      return;
    final formKey = GlobalKey<FormState>();
    var currentPassword = '';
    var replacement = '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(email ? 'Change email' : 'Change password'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Current password',
                ),
                obscureText: true,
                onChanged: (value) => currentPassword = value,
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your current password'
                    : null,
              ),
              TextFormField(
                decoration: InputDecoration(
                  labelText: email ? 'New email' : 'New password',
                ),
                obscureText: !email,
                keyboardType: email
                    ? TextInputType.emailAddress
                    : TextInputType.visiblePassword,
                onChanged: (value) => replacement = value,
                validator: (value) => email
                    ? (value == null || !value.contains('@')
                          ? 'Enter a valid email'
                          : null)
                    : (value == null || value.length < 8
                          ? 'Use at least 8 characters'
                          : null),
              ),
            ],
          ),
        ),
        actions: [
          const AppearanceButton(),
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(dialog, true);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(
      () => _pendingMessage = email ? 'Updating email…' : 'Updating password…',
    );
    try {
      await account.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: currentEmail,
          password: currentPassword,
        ),
      );
      if (email) {
        await account.verifyBeforeUpdateEmail(replacement.trim());
      } else {
        await account.updatePassword(replacement);
      }
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              email
                  ? 'Verify the new address using the email we sent.'
                  : 'Password updated.',
            ),
          ),
        );
    } on FirebaseAuthException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Unable to update your sign-in details.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _pendingMessage = null);
    }
  }

  Future<void> _save() async {
    if (_pendingMessage != null || !_formKey.currentState!.validate()) return;
    setState(() => _pendingMessage = 'Saving profile…');
    try {
      await UserService().updateName(
        widget.user.id,
        _firstName.text,
        _lastName.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully.')),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/main');
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to save profile: $error')));
    } finally {
      if (mounted) setState(() => _pendingMessage = null);
    }
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        vertical: 24,
        horizontal: ((MediaQuery.sizeOf(context).width - 520) / 2).clamp(
          20,
          double.infinity,
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            UserAvatar.forUser(widget.user, radius: 38),
            if (context.watch<HomeDataProvider>().departmentNameFor(widget.user)
                case final String name)
              Text(name),
            const SizedBox(height: 20),
            CustomTextFormField(
              label: 'First name',
              hintText: 'Enter your first name',
              controller: _firstName,
              enabled: _pendingMessage == null,
              obscureText: false,
              keyboardType: TextInputType.name,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter your first name'
                  : null,
            ),
            const SizedBox(height: 12),
            CustomTextFormField(
              label: 'Last name',
              hintText: 'Enter your last name',
              controller: _lastName,
              enabled: _pendingMessage == null,
              obscureText: false,
              keyboardType: TextInputType.name,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter your last name'
                  : null,
            ),
            const SizedBox(height: 20),
            if (_pendingMessage case final message?)
              LoadingStatus(message, compact: true),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: _pendingMessage == null ? _save : null,
                child: const Text('Save changes'),
              ),
            ),
            TextButton(
              onPressed: _pendingMessage == null
                  ? () => _changeCredentials(email: true)
                  : null,
              child: const Text('Change email'),
            ),
            TextButton(
              onPressed: _pendingMessage == null
                  ? () => _changeCredentials(email: false)
                  : null,
              child: const Text('Change password'),
            ),
          ],
        ),
      ),
    ),
  );
}
