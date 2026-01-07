import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '/pages/login_page.dart';
import '/pages/menu_page.dart';
import '../providers/auth_provider.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Initialiser le AuthProvider
    await Provider.of<AuthProvider>(context, listen: false).initialize();
    setState(() => _isInitializing = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        // Vérifier si utilisateur connecté
        if (authProvider.currentUser == null) {
          return const LoginPage();
        }

        // Utilisateur connecté - afficher MenuPage
        return MenuPage(user: authProvider.currentUser!);
      },
    );
  }
}
