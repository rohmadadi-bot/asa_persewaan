class Transaksi {
  final int? id;
  final String namaPelanggan;
  final String namaProduk;
  final String jenisSewa; // "Mingguan" atau "Bulanan"
  final String tanggalMulai;
  final double hargaSewa; // Harga dasar barang
  final double biayaOngkir;
  final double totalBiaya;
  final String status; // "Berjalan", "Selesai"

  Transaksi({
    this.id,
    required this.namaPelanggan,
    required this.namaProduk,
    required this.jenisSewa,
    required this.tanggalMulai,
    required this.hargaSewa,
    required this.biayaOngkir,
    required this.totalBiaya,
    this.status = 'Berjalan',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama_pelanggan': namaPelanggan,
      'nama_produk': namaProduk,
      'jenis_sewa': jenisSewa,
      'tanggal_mulai': tanggalMulai,
      'harga_sewa': hargaSewa,
      'biaya_ongkir': biayaOngkir,
      'total_biaya': totalBiaya,
      'status': status,
    };
  }

  factory Transaksi.fromMap(Map<String, dynamic> map) {
    return Transaksi(
      id: map['id'],
      namaPelanggan: map['nama_pelanggan'],
      namaProduk: map['nama_produk'],
      jenisSewa: map['jenis_sewa'],
      tanggalMulai: map['tanggal_mulai'],
      hargaSewa: map['harga_sewa'],
      biayaOngkir: map['biaya_ongkir'],
      totalBiaya: map['total_biaya'],
      status: map['status'],
    );
  }
}
