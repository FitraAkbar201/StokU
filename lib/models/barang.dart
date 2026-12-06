class Barang {
  final String id;
  String nama;
  String kategori;
  double harga;
  int stok;
  String? deskripsi;
  final String? createdAt;
  final String? updatedAt;

  Barang({
    required this.id,
    required this.nama,
    required this.kategori,
    required this.harga,
    required this.stok,
    this.deskripsi,
    this.createdAt,
    this.updatedAt,
  });

  static double _parseHarga(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      final hasil = double.tryParse(value);

      if (hasil != null) {
        return hasil;
      }
    }

    throw FormatException('Format harga barang tidak valid.');
  }

  static int _parseStok(dynamic value) {
    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      final hasil = int.tryParse(value);

      if (hasil != null) {
        return hasil;
      }
    }

    throw FormatException('Format stok barang tidak valid.');
  }

  factory Barang.fromJson(Map<String, dynamic> json) {
    return Barang(
      id: json['id']?.toString() ?? '',
      nama: json['nama']?.toString() ?? '',
      kategori: json['kategori']?.toString() ?? '',
      harga: _parseHarga(json['harga']),
      stok: _parseStok(json['stok']),
      deskripsi: json['deskripsi']?.toString(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }

  factory Barang.fromLocalJson(Map<String, dynamic> json) {
    return Barang.fromJson(json);
  }

  Map<String, dynamic> toInsertJson({required String userId}) {
    return {
      'user_id': userId,
      'nama': nama,
      'kategori': kategori,
      'harga': harga,
      'stok': stok,
      'deskripsi': deskripsi,
    };
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'nama': nama,
      'kategori': kategori,
      'harga': harga,
      'stok': stok,
      'deskripsi': deskripsi,
    };
  }

  Map<String, dynamic> toLocalJson({required String userId}) {
    return {
      'id': id,
      'user_id': userId,
      'nama': nama,
      'kategori': kategori,
      'harga': harga,
      'stok': stok,
      'deskripsi': deskripsi,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
