import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';
import '../pages/signup_page.dart';
import '../providers/auth_provider.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = false;

  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // ========== MÉTHODES D'INITIALISATION ==========

  Future<void> _loadSavedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEmail = prefs.getString('savedEmail');
      final rememberMe = prefs.getBool('rememberMe') ?? false;

      if (rememberMe && savedEmail != null) {
        setState(() {
          _rememberMe = true;
          emailController.text = savedEmail;
        });
      }
    } catch (e) {
      print('Erreur chargement credentials: $e');
    }
  }

  Future<void> _saveCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setString('savedEmail', emailController.text.trim());
      await prefs.setBool('rememberMe', true);
    } else {
      await prefs.remove('savedEmail');
      await prefs.setBool('rememberMe', false);
    }
  }

  // ========== VALIDATION ==========

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Veuillez entrer votre email';
    }
    if (!value.contains('@') || !value.contains('.')) {
      return 'Format d\'email invalide';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Veuillez entrer votre mot de passe';
    }
    if (value.length < 6) {
      return 'Minimum 6 caractères';
    }
    return null;
  }

  // ========== AUTHENTIFICATION EMAIL ==========

  Future<void> _loginWithEmail() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    authProvider.setLoading(true);

    if (!_formKey.currentState!.validate()) {
      authProvider.setLoading(false);
      return;
    }

    try {
      FocusScope.of(context).unfocus();

      // Sauvegarder les credentials si "Se souvenir de moi"
      await _saveCredentials();

      // Connexion Firebase
      UserCredential cred = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: emailController.text.trim(),
            password: passwordController.text.trim(),
          );

      // Vérifier si l'email est vérifié
      if (!cred.user!.emailVerified) {
        authProvider.setLoading(false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Veuillez vérifier votre email'),
            backgroundColor: Colors.orange,
            action: SnackBarAction(
              label: 'Renvoyer',
              onPressed: () => _resendVerificationEmail(cred.user!),
            ),
          ),
        );
        return;
      }

      // Récupérer les informations Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(cred.user!.uid)
          .get();

      if (!userDoc.exists || userDoc.data() == null) {
        throw Exception('Utilisateur introuvable dans Firestore');
      }

      final currentUser = UserModel.fromMap(
        userDoc.data()! as Map<String, dynamic>,
      );

      // Sauvegarder dans AuthProvider
      await authProvider.saveUser(currentUser);

      // SnackBar de confirmation
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connexion réussie !'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on FirebaseAuthException catch (e) {
      authProvider.setLoading(false);
      _showErrorDialog(_getErrorMessage(e.code));
    } on PlatformException catch (e) {
      authProvider.setLoading(false);
      _showErrorDialog('Erreur système: ${e.message}');
    } catch (e) {
      authProvider.setLoading(false);
      _showErrorDialog('Une erreur inattendue est survenue: $e');
    }
  }

  // ========== AUTHENTIFICATION GOOGLE ==========

  Future<void> _loginWithGoogle() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    authProvider.setLoading(true);

    try {
      // Tentative de déconnexion d'abord
      try {
        await _googleSignIn.signOut();
      } catch (e) {
        print('Erreur lors de la déconnexion Google: $e');
      }

      // Tentative de connexion Google
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        authProvider.setLoading(false);
        return;
      }

      // Obtenir l'authentification
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Créer les credentials Firebase
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Connecter avec Firebase
      final UserCredential userCredential = await FirebaseAuth.instance
          .signInWithCredential(credential);

      final user = userCredential.user;
      if (user == null) {
        throw Exception('Échec de l\'authentification Google');
      }

      // Vérifier si c'est un nouvel utilisateur
      final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;

      // Créer ou mettre à jour le document utilisateur
      final userDoc = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      if (isNewUser) {
        await userDoc.set({
          'uid': user.uid,
          'email': user.email ?? '',
          'name': user.displayName ?? googleUser.displayName ?? 'Utilisateur',
          'photoUrl': user.photoURL ?? googleUser.photoUrl,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'lastLogin': FieldValue.serverTimestamp(),
          'provider': 'google',
        });
      } else {
        await userDoc.update({
          'lastLogin': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // Récupérer les informations Firestore
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!doc.exists || doc.data() == null) {
        throw Exception('Utilisateur introuvable dans Firestore');
      }

      final currentUser = UserModel.fromMap(
        doc.data()! as Map<String, dynamic>,
      );

      // Sauvegarder dans AuthProvider
      await authProvider.saveUser(currentUser);

      // SnackBar de confirmation
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connexion réussie !'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on FirebaseAuthException catch (e) {
      authProvider.setLoading(false);
      _showErrorDialog(_getErrorMessage(e.code));
    } on PlatformException catch (e) {
      authProvider.setLoading(false);
      if (e.code == '10' || e.message?.contains('10') == true) {
        _showErrorDialog(
          'Erreur de configuration Google. Vérifiez:\n'
          '1. Le SHA-1 est ajouté dans Firebase Console\n'
          '2. La connexion Google est activée\n'
          '3. Le package_name correspond dans build.gradle',
        );
      } else {
        _showErrorDialog('Erreur système Google: ${e.message}');
      }
    } catch (e) {
      authProvider.setLoading(false);
      _showErrorDialog('Erreur lors de la connexion Google: $e');
    }
  }

  // ========== UTILITAIRES ==========

  String _getErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return "Aucun compte trouvé avec cet email";
      case 'wrong-password':
        return "Mot de passe incorrect";
      case 'invalid-email':
        return "Adresse email invalide";
      case 'user-disabled':
        return "Ce compte a été désactivé";
      case 'too-many-requests':
        return "Trop de tentatives. Réessayez plus tard";
      case 'network-request-failed':
        return "Erreur réseau. Vérifiez votre connexion internet";
      case 'invalid-credential':
        return "Identifiants invalides";
      default:
        return "Erreur: $code";
    }
  }

  Future<void> _resendVerificationEmail(User user) async {
    try {
      await user.sendEmailVerification();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email de vérification envoyé !'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erreur'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // ========== UI ==========

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String? Function(String?) validator,
    bool obscureText = false,
    bool showObscureToggle = false,
    VoidCallback? onToggleObscure,
    TextInputType keyboardType = TextInputType.text,
    Widget? prefixIcon,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: prefixIcon,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.grey[50],
        suffixIcon: showObscureToggle && onToggleObscure != null
            ? IconButton(
                icon: Icon(
                  obscureText ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: onToggleObscure,
              )
            : null,
      ),
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      textInputAction: TextInputAction.next,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Connexion'), centerTitle: true),
      body: authProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    Icon(
                      Icons.login_rounded,
                      size: 80,
                      color: Theme.of(context).primaryColor,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Content de vous revoir !',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Connectez-vous pour continuer',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 30),

                    // Champ email
                    _buildTextField(
                      controller: emailController,
                      label: 'Email',
                      validator: _validateEmail,
                      keyboardType: TextInputType.emailAddress,
                      prefixIcon: const Icon(Icons.email),
                    ),
                    const SizedBox(height: 15),

                    // Champ mot de passe
                    _buildTextField(
                      controller: passwordController,
                      label: 'Mot de passe',
                      validator: _validatePassword,
                      obscureText: _obscurePassword,
                      showObscureToggle: true,
                      onToggleObscure: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      prefixIcon: const Icon(Icons.lock),
                    ),
                    const SizedBox(height: 10),

                    // Options
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,
                              onChanged: (value) {
                                setState(() {
                                  _rememberMe = value ?? false;
                                });
                              },
                            ),
                            const Text('Se souvenir de moi'),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),

                    // Bouton de connexion
                    ElevatedButton(
                      onPressed: _loginWithEmail,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Se connecter'),
                    ),
                    const SizedBox(height: 20),

                    // Séparateur
                    const Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('Ou'),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Bouton Google
                    OutlinedButton.icon(
                      onPressed: _loginWithGoogle,
                      icon: Image.asset(
                        'assets/google.png',
                        width: 24,
                        height: 24,
                      ),
                      label: const Text('Continuer avec Google'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Lien vers inscription
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('Pas encore de compte ?'),
                        TextButton(
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SignUpPage(),
                              ),
                            );
                          },
                          child: const Text('S\'inscrire'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
