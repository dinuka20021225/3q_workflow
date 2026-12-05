class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
  @override
  String toString() => message;
}

String mapFirebaseAuthSignInException(String errorCode) {
  switch (errorCode) {
    // signInWithEmailAndPassword
    case 'wrong-password':
      return 'The password is invalid or the account does not have a password set.';
    case 'invalid-email':
      return 'The email address is not valid.';
    case 'user-disabled':
      return 'The user corresponding to the given email has been disabled.';
    case 'user-not-found':
      return 'No user corresponding to the given email was found.';

    // createUserWithEmailAndPassword
    case 'email-already-in-use':
      return 'An account already exists with the given email address.';
    case 'operation-not-allowed':
      return 'Email/password accounts are not enabled. Enable them in the Firebase Console.';
    case 'weak-password':
      return 'The password provided is not strong enough.';

    // signInWithCredential
    case 'account-exists-with-different-credential':
      return 'An account already exists with the email address provided. Sign in using one of the returned providers.';
    case 'invalid-credential':
      return 'Your login information is incorrect or has expired. Please try again.';

    case 'invalid-verification-code':
      return 'The verification code is not valid.';
    case 'invalid-verification-id':
      return 'The verification ID is not valid.';

    // reauthenticateWithCredential
    case 'user-mismatch':
      return 'The credential given does not correspond to the user.';

    // signInWithEmailLink
    case 'expired-action-code':
      return 'The OTP in the email link has expired.';

    case 'network-request-failed':
      return 'Unable to connect. Check your internet connection and try again.';
    case 'too-many-requests':
      return 'Too many sign-in attempts. Please wait and try again.';
    case 'invalid-login-credentials':
      return 'The email or password is incorrect. Please try again.';
    case 'requires-recent-login':
      return 'Please sign in again before making this change.';
    default:
      return 'Unable to complete the request ($errorCode). Please try again.';
  }
}
// mapFirebaseAuthSignInException
