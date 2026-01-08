// providers/auth_provider.dart
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  UserModel? _currentUser;
  bool _isLoading = false;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;

  // PAS DE SINGLETON pour Provider !
  // Retirez le singleton si vous l'avez
  // AuthProvider();

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

      if (isLoggedIn) {
        final userString = prefs.getString('user_data');
        if (userString != null) {
          final Map<String, dynamic> userMap = jsonDecode(userString);
          _currentUser = UserModel.fromMap(userMap);
          notifyListeners();
        }
      }
    } catch (e) {
      if (kDebugMode) print('Erreur initialisation AuthProvider: $e');
    }
  }

  Future<void> saveUser(UserModel user) async {
    _currentUser = user;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('user_data', jsonEncode(user.toMap()));

    notifyListeners();
  }

  Future<void> logout() async {
    // 1. Déconnecter l'utilisateur de Firebase
    await FirebaseAuth.instance.signOut();

    // 2. Mettre à jour l'état interne de l'application
    _currentUser = null;

    // 3. Nettoyer les données locales
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
    await prefs.remove(
        'user_data'); // Assurez-vous que c'est la bonne clé ('user_data' et non 'userId')
    await prefs.remove('userId'); // Retirez les deux au cas où

    // 4. Notifier l'application que l'état a changé !
    notifyListeners();
  }

  void setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }
}
