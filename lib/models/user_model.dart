import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String? photoUrl;
  final String provider;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastLogin;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    this.photoUrl,
    required this.provider,
    this.createdAt,
    this.updatedAt,
    this.lastLogin,
  });

  /// ✅ Usine UNIFIÉE pour gérer les données de Firestore ET de SharedPreferences (JSON).
  ///
  /// Cette méthode est plus robuste car elle gère les différents formats de date
  /// que l'on peut recevoir.
  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'],
      email: map['email'],
      name: map['name'],
      photoUrl: map['photoUrl'],
      provider: map['provider'],
      // On utilise la fonction d'aide pour parser les dates en toute sécurité
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt']),
      lastLogin: _parseDate(map['lastLogin']),
    );
  }

  /// ✅ Convertit le modèle en Map, prête pour Firestore et SharedPreferences.
  /// Les dates sont converties en chaînes au format ISO 8601, un format standard.
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
      'provider': provider,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'lastLogin': lastLogin?.toIso8601String(),
    };
  }
}

/// Helper function (fonction d'aide) pour parser la date.
/// Elle est maintenant en dehors de la classe pour être "statique" et privée au fichier.
DateTime? _parseDate(dynamic dateValue) {
  if (dateValue == null) {
    return null; // Si la date est nulle dans la base de données, on retourne null.
  }
  if (dateValue is Timestamp) {
    // Si ça vient de Firestore, on convertit le Timestamp en DateTime.
    return dateValue.toDate();
  }
  if (dateValue is String) {
    // Si ça vient d'un JSON (SharedPreferences), on parse la chaîne.
    return DateTime.parse(dateValue);
  }

  // Si le format n'est ni null, ni Timestamp, ni String, on lève une erreur
  // pour faciliter le débogage.
  throw ArgumentError('Format de date non supporté: ${dateValue.runtimeType}');
}
