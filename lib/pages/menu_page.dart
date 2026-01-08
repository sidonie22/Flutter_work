import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/user_model.dart'; // Changé d'import
import '../providers/auth_provider.dart';

/// ==========================
/// Modèle Product
/// ==========================
class Product {
  final String id;
  final String nom;
  final String prix;
  final DateTime date;
  final String? addedBy;

  Product({
    required this.id,
    required this.nom,
    required this.prix,
    required this.date,
    this.addedBy,
  });

  // Dans votre classe Product (fichier menu_page.dart)

  // Dans votre classe Product (fichier menu_page.dart)

  // Renommons la méthode pour mieux refléter son rôle polyvalent
  factory Product.fromMap(Map<String, dynamic> data, {String? id}) {
    return Product(
      // Si l'id est passé en paramètre, on l'utilise, sinon on le cherche dans la map
      id: id ?? data['id'] ?? '',
      nom: data['nom'] ?? '',
      prix: data['prix']?.toString() ?? '0',

      // ✅ LA CORRECTION EST ICI : On utilise une fonction d'aide
      date: _parseProductDate(data['date']),

      addedBy: data['addedBy'],
    );
  }

  // On garde l'ancienne méthode pour la compatibilité avec le code existant (StreamBuilder)
  // Elle appelle simplement la nouvelle méthode plus robuste.
  factory Product.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Product.fromMap(data, id: doc.id);
  }

  String get formattedDate {
    final dt = date;
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String get formattedPrice {
    try {
      final price = double.tryParse(prix);
      return price != null ? '${price.toStringAsFixed(2)} €' : prix;
    } catch (e) {
      return prix;
    }
  }
}

// Fonction d'aide pour parser la date d'un produit
// Elle est en dehors de la classe Product
DateTime _parseProductDate(dynamic dateValue) {
  if (dateValue == null) {
    // Si la date est nulle, on retourne la date actuelle pour éviter un crash
    return DateTime.now();
  }
  if (dateValue is Timestamp) {
    // Si ça vient de Firestore, on convertit le Timestamp en DateTime.
    return dateValue.toDate();
  }
  if (dateValue is String) {
    // Si ça vient d'un JSON (SharedPreferences), on parse la chaîne.
    return DateTime.parse(dateValue);
  }

  // Si le format n'est ni null, ni Timestamp, ni String, on retourne la date actuelle
  return DateTime.now();
}

/// ==========================
/// Page Menu
/// ==========================
class MenuPage extends StatefulWidget {
  final UserModel user; // Changé de UserDetails à UserModel
  const MenuPage({super.key, required this.user});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final TextEditingController _nomController = TextEditingController();
  final TextEditingController _prixController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final CollectionReference _produits = FirebaseFirestore.instance.collection(
    'produits',
  );

  bool _isLoading = false;
  bool _showAddForm = false;

  late UserModel _currentUser; // Changé de UserDetails à UserModel

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
  }

  /// ==========================
  /// Méthodes CRUD
  /// ==========================
  Future<void> _ajouterProduit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    FocusScope.of(context).unfocus();

    try {
      await _produits.add({
        'nom': _nomController.text.trim(),
        'prix': _prixController.text.trim(),
        'date': FieldValue.serverTimestamp(),
        'addedBy': _currentUser.uid,
        'addedByName': _currentUser.name,
      });

      _showSnackBar('Produit ajouté avec succès !', Colors.green);

      _nomController.clear();
      _prixController.clear();
      setState(() => _showAddForm = false);
    } catch (e) {
      _showSnackBar("Erreur lors de l'ajout: $e", Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _supprimerProduit(String productId) async {
    final confirm = await _showConfirmationDialog(
      title: 'Confirmer la suppression',
      content: 'Voulez-vous vraiment supprimer ce produit ?',
      confirmText: 'Supprimer',
      confirmColor: Colors.red,
    );

    if (confirm == true) {
      try {
        await _produits.doc(productId).delete();
        _showSnackBar('Produit supprimé', Colors.green);
      } catch (e) {
        _showSnackBar('Erreur lors de la suppression: $e', Colors.red);
      }
    }
  }

  void _modifierProduit(Product product) {
    _nomController.text = product.nom;
    _prixController.text = product.prix;
    setState(() => _showAddForm = true);
  }

  Future<void> _logout() async {
    final confirm = await _showConfirmationDialog(
      title: 'Déconnexion',
      content: 'Voulez-vous vraiment vous déconnecter ?',
      confirmText: 'Déconnexion',
      confirmColor: Colors.red,
    );

    if (confirm == true) {
      // On récupère l'instance d'AuthProvider
      // listen: false est important ici car nous sommes dans une méthode, pas dans le build.
      final authProvider = Provider.of<AuthProvider>(context, listen: false);

      // On appelle la méthode centralisée de déconnexion.
      await authProvider.logout();
    }
  }

  /// ==========================
  /// Widgets utilitaires
  /// ==========================
  Future<bool?> _showConfirmationDialog({
    required String title,
    required String content,
    required String confirmText,
    Color confirmColor = Colors.blue,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmText, style: TextStyle(color: confirmColor)),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String? _validateNom(String? value) {
    if (value == null || value.isEmpty) return 'Veuillez entrer un nom';
    if (value.length < 2) return 'Le nom doit faire au moins 2 caractères';
    return null;
  }

  String? _validatePrix(String? value) {
    if (value == null || value.isEmpty) return 'Veuillez entrer un prix';
    final price = double.tryParse(value);
    if (price == null) return 'Veuillez entrer un nombre valide';
    if (price <= 0) return 'Le prix doit être supérieur à 0';
    return null;
  }

  /// ==========================
  /// Widgets UI
  /// ==========================
  Widget _buildProductItem(Product product) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          leading: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '€',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColor,
                ),
              ),
            ),
          ),
          title: Text(
            product.nom,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                product.formattedPrice,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                product.formattedDate,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(Icons.edit, color: Colors.blue[600]),
                onPressed: () => _modifierProduit(product),
                tooltip: 'Modifier',
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => _supprimerProduit(product.id),
                tooltip: 'Supprimer',
              ),
            ],
          ),
        ),
      );

  Widget _buildProductForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Text(
              _nomController.text.isEmpty
                  ? 'Ajouter un produit'
                  : 'Modifier le produit',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nomController,
              decoration: const InputDecoration(
                labelText: "Nom du produit",
                prefixIcon: Icon(Icons.shopping_bag),
                border: OutlineInputBorder(),
              ),
              validator: _validateNom,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _prixController,
              decoration: const InputDecoration(
                labelText: "Prix (€)",
                prefixIcon: Icon(Icons.euro),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              validator: _validatePrix,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      _nomController.clear();
                      _prixController.clear();
                      setState(() => _showAddForm = false);
                    },
                    child: const Text('Annuler'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _ajouterProduit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(Colors.white),
                            ),
                          )
                        : const Text('Enregistrer'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            const Text(
              'Aucun produit',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Commencez par ajouter votre premier produit',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => setState(() => _showAddForm = true),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un produit'),
            ),
          ],
        ),
      );

  Widget _buildStatistics() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        border: Border(top: BorderSide(color: Colors.grey[200]!)),
      ),
      child: StreamBuilder<QuerySnapshot>(
        stream: _produits.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox();

          final count = snapshot.data!.docs.length;
          double total = 0;

          for (var doc in snapshot.data!.docs) {
            final price = double.tryParse(
              (doc.data() as Map<String, dynamic>)['prix']?.toString() ?? '0',
            );
            total += price ?? 0;
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(
                icon: Icons.inventory,
                label: 'Total produits',
                value: count.toString(),
              ),
              Container(height: 30, width: 1, color: Colors.grey[300]),
              _buildStatItem(
                icon: Icons.euro,
                label: 'Valeur totale',
                value: '${total.toStringAsFixed(2)} €',
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.grey[600]),
              const SizedBox(width: 4),
              Text(
                value,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        ],
      );

  /// ==========================
  /// BUILD PRINCIPAL
  /// ==========================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_currentUser.name, style: const TextStyle(fontSize: 18)),
            Text(
              'Bienvenue !',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: _showProfileInfo,
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          setState(() => _showAddForm = !_showAddForm);
          if (!_showAddForm) {
            _nomController.clear();
            _prixController.clear();
          }
        },
        child: Icon(_showAddForm ? Icons.close : Icons.add),
      ),
      body: Column(
        children: [
          if (_showAddForm) _buildProductForm(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _produits.orderBy('date', descending: true).snapshots(),
              builder: (context, snapshot) {
                // En attente
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                // Si erreur
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Erreur: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red),
                    ),
                  );
                }

                // Récupération des documents
                final docs = snapshot.data?.docs ?? [];

                // Aucun document
                if (docs.isEmpty) return _buildEmptyState();

                // Conversion sécurisée en Product
                final products = <Product>[];
                for (var doc in docs) {
                  print(doc.data());
                  try {
                    products.add(Product.fromFirestore(doc));
                  } catch (e) {
                    debugPrint(
                      'Impossible de convertir le document ${doc.id}: $e',
                    );
                  }
                }

                if (products.isEmpty) return _buildEmptyState();

                // Liste des produits
                return RefreshIndicator(
                  onRefresh: () async => setState(() {}),
                  child: ListView.builder(
                    padding: const EdgeInsets.only(top: 16, bottom: 80),
                    itemCount: products.length,
                    itemBuilder: (context, index) =>
                        _buildProductItem(products[index]),
                  ),
                );
              },
            ),
          ),
          _buildStatistics(),
        ],
      ),
    );
  }

  void _showProfileInfo() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 60,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                // Photo de profil
                if (_currentUser.photoUrl != null &&
                    _currentUser.photoUrl!.isNotEmpty)
                  CircleAvatar(
                    backgroundImage: NetworkImage(_currentUser.photoUrl!),
                    radius: 30,
                  )
                else
                  CircleAvatar(
                    backgroundColor: Theme.of(context).primaryColor,
                    radius: 30,
                    child: Text(
                      _currentUser.name.isNotEmpty
                          ? _currentUser.name[0].toUpperCase()
                          : 'U',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentUser.name, // Utilisation de name
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _currentUser.email,
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),
                      if (_currentUser.provider != null)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _currentUser.provider == 'google'
                                ? Colors.blue[50]
                                : Colors.green[50],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _currentUser.provider == 'google'
                                ? 'Connecté avec Google'
                                : 'Connecté avec Email',
                            style: TextStyle(
                              fontSize: 10,
                              color: _currentUser.provider == 'google'
                                  ? Colors.blue[800]
                                  : Colors.green[800],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (_currentUser.createdAt != null)
              Row(
                children: [
                  Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Text(
                    _formatDate(_currentUser.createdAt!),
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fermer'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return 'Membre depuis ${date.day}/${date.month}/${date.year}';
  }
}
