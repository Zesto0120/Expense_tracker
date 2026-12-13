
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static Future<void>? _initializeFuture;

  static Future<void> _initializeGoogle() {
    return _initializeFuture ??=
        GoogleSignIn.instance.initialize();
  }

  static Future<UserCredential> signInWithGoogle() async {
    await _initializeGoogle();

    final GoogleSignInAccount googleUser =
        await GoogleSignIn.instance.authenticate();

    final String? idToken =
        googleUser.authentication.idToken;

    if (idToken == null) {
      throw Exception('Google ID token was not received.');
    }

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
    );

    final currentUser = FirebaseAuth.instance.currentUser;
    late UserCredential result;

    if (currentUser != null && currentUser.isAnonymous) {
      try {
        result = await currentUser.linkWithCredential(credential);
      } on FirebaseAuthException catch (e) {
        if (e.code != 'credential-already-in-use') {
          rethrow;
        }

        result = await FirebaseAuth.instance
            .signInWithCredential(credential);
      }
    } else {
      result = await FirebaseAuth.instance
          .signInWithCredential(credential);
    }

    // Save the Google account name to Firebase.
    final name = googleUser.displayName?.trim();

    if (name != null && name.isNotEmpty) {
      await result.user?.updateDisplayName(name);
      await result.user?.reload();
    }

    return result;
  }
}
