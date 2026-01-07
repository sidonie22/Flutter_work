// providers/auth_provider.dart
import 'dart:convert';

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
    _currentUser = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
    await prefs.remove('user_data');

    notifyListeners();
  }

  void setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }
}
