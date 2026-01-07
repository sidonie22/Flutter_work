// TODO Implement this library.
import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final Timestamp? createdAt;
  final String? photoUrl;
  final String? provider;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    this.createdAt,
    this.photoUrl,
    this.provider,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'photoUrl': photoUrl,
      'provider': provider,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? 'Utilisateur',
      createdAt: map['createdAt'],
      photoUrl: map['photoUrl'],
      provider: map['provider'],
    );
  }
}
