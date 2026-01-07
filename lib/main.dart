// main.dart
import 'package:firebase_core/firebase_core.dart'; // <- Ajout
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth/auth_wrapper.dart';
import '../providers/auth_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized(); // <- Obligatoire pour Firebase
  await Firebase.initializeApp(); // <- Initialise Firebase

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AuthProvider(), // ton AuthProvider
      child: MaterialApp(
        title: 'Mon Application',
        theme: ThemeData(primarySwatch: Colors.blue),
        debugShowCheckedModeBanner: false,
        home: const AuthWrapper(),
      ),
    );
  }
}
