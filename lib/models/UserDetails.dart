import 'package:cloud_firestore/cloud_firestore.dart';

class UserDetails {
  final String uid;
  final String email;
  final String name;
  final Timestamp? createdAt;
  final String? photoUrl;
  final String? provider;

  UserDetails({
    required this.uid,
    required this.email,
    required this.name,
    this.createdAt,
    this.photoUrl,
    this.provider,
  });

  factory UserDetails.fromMap(Map<String, dynamic> data) {
    return UserDetails(
      uid: data['uid'] ?? '',
      email: data['email'] ?? '',
      name: data['name'] ?? 'Utilisateur',
      createdAt: data['createdAt'],
      photoUrl: data['photoUrl'],
      provider: data['provider'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
      'provider': provider,
      'createdAt': createdAt,
    };
  }
}
