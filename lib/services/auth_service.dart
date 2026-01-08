// TODO Implement this library.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // INSCRIPTION EMAIL / MOT DE PASSE
  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = result.user;
      if (user == null) return null;

      final userModel = UserModel(
        uid: user.uid,
        name: name,
        email: email,
        createdAt: DateTime.now(),
        provider: 'email',
      );

      await _firestore.collection('users').doc(user.uid).set(userModel.toMap());

      await _saveUserLocally(userModel);
      return userModel;
    } on FirebaseAuthException catch (e) {
      throw _firebaseErrorMessage(e.code);
    } catch (_) {
      throw "Une erreur inattendue est survenue.";
    }
  }

  // CONNEXION EMAIL / MOT DE PASSE
  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = result.user;
      if (user == null) return null;

      return await getUserFromFirebase(user);
    } on FirebaseAuthException catch (e) {
      throw _firebaseErrorMessage(e.code);
    } catch (_) {
      throw "Une erreur inattendue est survenue.";
    }
  }

  // CONNEXION AVEC GOOGLE
  Future<UserModel?> signInWithGoogle() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();

      // Déconnexion préalable pour forcer le choix du compte
      await googleSignIn.signOut();

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      if (user == null) return null;

      return await getUserFromFirebase(user);
    } catch (e) {
      throw "Erreur lors de la connexion avec Google: $e";
    }
  }

  // Récupérer l'utilisateur à partir de FirebaseAuth et Firestore
  Future<UserModel?> getUserFromFirebase(User firebaseUser) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(firebaseUser.uid)
          .get();
      if (doc.exists) {
        final userModel = UserModel.fromMap(doc.data()!);
        await _saveUserLocally(userModel);
        return userModel;
      } else {
        // Si l'utilisateur n'existe pas dans Firestore, on le crée
        final userModel = UserModel(
          uid: firebaseUser.uid,
          name: firebaseUser.displayName ?? 'Utilisateur',
          email: firebaseUser.email ?? '',
          photoUrl: firebaseUser.photoURL,
          provider: firebaseUser.providerData.isNotEmpty
              ? firebaseUser.providerData.first.providerId
              : 'unknown',
          createdAt: DateTime.now(),
        );
        await _firestore
            .collection('users')
            .doc(firebaseUser.uid)
            .set(userModel.toMap());
        await _saveUserLocally(userModel);
        return userModel;
      }
    } catch (e) {
      throw "Erreur lors de la récupération de l'utilisateur: $e";
    }
  }

  // VERIFIER SI UTILISATEUR EST CONNECTE
  Future<bool> isUserLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('isLoggedIn') ?? false;
  }

  // RECUPERER UTILISATEUR LOCALEMENT
  Future<UserModel?> getLocalUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userString = prefs.getString('user_data');
    if (userString != null) {
      return UserModel.fromMap(jsonDecode(userString));
    }
    return null;
  }

  // SAUVEGARDER UTILISATEUR LOCALEMENT
  Future<void> _saveUserLocally(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('user_data', jsonEncode(user.toMap()));
  }

  // LOGOUT
  Future<void> logout() async {
    // Déconnexion Google explicite lors du logout général aussi
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}

    await _auth.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
    await prefs.remove('user_data');
  }

  // TRADUCTION DES ERREURS FIREBASE
  String _firebaseErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return "Aucun utilisateur trouvé avec cet email.";
      case 'wrong-password':
        return "Mot de passe incorrect.";
      case 'invalid-credential':
        return "Identifiants invalides. Veuillez vérifier votre email et mot de passe.";
      case 'email-already-in-use':
        return "Cet email est déjà utilisé.";
      case 'invalid-email':
        return "Adresse email invalide.";
      case 'weak-password':
        return "Mot de passe trop faible (min. 6 caractères).";
      case 'operation-not-allowed':
        return "L’inscription par email est désactivée.";
      case 'user-disabled':
        return "Ce compte utilisateur a été désactivé.";
      case 'too-many-requests':
        return "Trop de tentatives échouées. Veuillez réessayer plus tard.";
      default:
        return "Erreur d'authentification : $code";
    }
  }
}
