import 'dart:convert';

class Product {
  final int? id;
  final String name;
  final String type;
  final String serialNumber;
  final String purchaseDate;
  final double purchasePrice;
  // --- KOLOM BARU ---
  final double weeklyPrice;
  final double monthlyPrice;
  // ------------------
  final List<String> photoPaths;
  final int status;

  Product({
    this.id,
    required this.name,
    required this.type,
    required this.serialNumber,
    required this.purchaseDate,
    required this.purchasePrice,
    this.weeklyPrice = 0, // Default 0
    this.monthlyPrice = 0, // Default 0
    this.photoPaths = const [],
    this.status = 1,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'serial_number': serialNumber,
      'purchase_date': purchaseDate,
      'purchase_price': purchasePrice,
      // --- SIMPAN KE DB ---
      'weekly_price': weeklyPrice,
      'monthly_price': monthlyPrice,
      // --------------------
      'photo_path': jsonEncode(photoPaths),
      'status': status,
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    List<String> paths = [];
    if (map['photo_path'] != null) {
      try {
        paths = List<String>.from(jsonDecode(map['photo_path']));
      } catch (e) {
        paths = [map['photo_path']];
      }
    }

    return Product(
      id: map['id'],
      name: map['name'],
      type: map['type'],
      serialNumber: map['serial_number'],
      purchaseDate: map['purchase_date'],
      purchasePrice: map['purchase_price'],
      // --- AMBIL DARI DB ---
      // Gunakan (map['...'] ?? 0) agar tidak error jika data lama null
      weeklyPrice: (map['weekly_price'] ?? 0).toDouble(),
      monthlyPrice: (map['monthly_price'] ?? 0).toDouble(),
      // ---------------------
      photoPaths: paths,
      status: map['status'],
    );
  }
}
