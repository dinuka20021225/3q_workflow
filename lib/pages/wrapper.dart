import 'package:_3q_workflow/pages/auth_pages/signin_page.dart';
import 'package:_3q_workflow/pages/main_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

class Wrapper extends StatelessWidget {
  const Wrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(),
          );
        } else if (snapshot.hasData) {
          // User is signed in
          return MainPage();
        } else {
          // User is not signed in
          return SigninPage();
        }
      },
    );
  }
}
