import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/db_helper.dart';
import 'detail_transaksi_page.dart';
import 'pdf_viewer_page.dart';
import '../services/pdf_service.dart';

class TransaksiPage extends StatefulWidget {
  const TransaksiPage({super.key});

  @override
  State<TransaksiPage> createState() => _TransaksiPageState();
}

class _TransaksiPageState extends State<TransaksiPage> {
  List<Map<String, dynamic>> _riwayatTransaksi = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  void _refreshData() async {
    final data = await DatabaseHelper.instance.getAllTransaksi();
    setState(() {
      _riwayatTransaksi = data;
      _isLoading = false;
    });
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  // --- LOGIC BUKA PDF ---
  void _lihatSurat(Map<String, dynamic> trans) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final allPelanggan = await DatabaseHelper.instance.getAllPelanggan();
      final detailPelanggan = allPelanggan.firstWhere(
        (p) => p['nama'] == trans['nama_pelanggan'],
        orElse: () => {},
      );

      final detailProduk = {'name': trans['nama_produk']};

      File pdfFile = await PdfService.generatePerjanjian(
        transaksi: trans,
        produk: detailProduk,
        pelanggan: detailPelanggan,
      );

      if (mounted) {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PdfViewerPage(
              path: pdfFile.path,
              judul: "Surat Sewa - ${trans['nama_pelanggan']}",
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // --- LOGIC KIRIM WA INVOICE (LENGKAP) ---
  void _kirimInvoiceWA(Map<String, dynamic> trans) async {
    _kirimWAGeneric(
      trans,
      "*INVOICE SEWA ASA PERSEWAAN*",
      "Terima kasih telah menyewa. Berikut rinciannya:",
      isPenagihan: false, // Tampilkan rincian lengkap
    );
  }

  // --- LOGIC KIRIM WA PENAGIHAN (HANYA SEWA) ---
  void _kirimPenagihanWA(Map<String, dynamic> trans) async {
    // Hitung tanggal selesai
    DateTime tglSelesai;
    if (trans['tanggal_akhir'] != null) {
      tglSelesai = DateTime.parse(trans['tanggal_akhir']);
    } else {
      DateTime mulai = DateTime.parse(trans['tanggal_mulai']);
      tglSelesai = trans['jenis_sewa'] == 'Mingguan'
          ? mulai.add(const Duration(days: 7))
          : DateTime(mulai.year, mulai.month + 1, mulai.day);
    }
    String strTglSelesai = DateFormat(
      'dd MMMM yyyy',
      'id_ID',
    ).format(tglSelesai);

    _kirimWAGeneric(
      trans,
      "*PENGINGAT MASA SEWA*",
      "Mengingatkan bahwa masa sewa Anda akan/telah berakhir pada *$strTglSelesai*.\nMohon segera melakukan perpanjangan atau pengembalian unit.",
      isPenagihan: true, // Hanya tampilkan biaya sewa
    );
  }

  // --- FUNGSI GENERATE PESAN WA ---
  void _kirimWAGeneric(
    Map<String, dynamic> trans,
    String judul,
    String intro, {
    required bool isPenagihan,
  }) async {
    try {
      final allPelanggan = await DatabaseHelper.instance.getAllPelanggan();
      final detailPelanggan = allPelanggan.firstWhere(
        (p) => p['nama'] == trans['nama_pelanggan'],
        orElse: () => <String, dynamic>{},
      );

      String noHp = detailPelanggan['no_hp'] ?? '';

      if (noHp.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No HP tidak ditemukan')));
        return;
      }

      if (noHp.startsWith('0')) noHp = '62${noHp.substring(1)}';

      String tglMulai = DateFormat(
        'dd MMM yyyy',
        'id_ID',
      ).format(DateTime.parse(trans['tanggal_mulai']));

      // Data Biaya
      double hargaSewa = (trans['harga_sewa'] ?? 0).toDouble();
      double ongkir = (trans['biaya_ongkir'] ?? 0).toDouble();
      double total = (trans['total_biaya'] ?? 0).toDouble();

      // Info Rekening
      String infoRekening =
          "\nPembayaran bisa Cash ataupun transfer kepada a/n ROHMAD ADI SETIYOKO\n"
          "•⁠  ⁠BRI : 006701018153530\n"
          "•⁠  ⁠Mandiri : 9000018064577\n"
          "•⁠  ⁠Bank Jateng : 3005032850\n"
          "•⁠  ⁠BCA : 1222137874\n";

      // LOGIC FORMAT PESAN (RINCIAN VS SIMPLE)
      String bagianBiaya;

      if (isPenagihan) {
        // FORMAT SIMPLE (Untuk Penagihan)
        bagianBiaya = "💰 *Biaya Perpanjang: ${_formatCurrency(hargaSewa)}*";
      } else {
        // FORMAT LENGKAP (Untuk Invoice Awal)
        bagianBiaya =
            "💰 *Rincian Biaya:*\n"
            "   - Sewa: ${_formatCurrency(hargaSewa)}\n"
            "   - Ongkir: ${_formatCurrency(ongkir)}\n"
            "   - Admin & Materai: Rp 15.000\n"
            "------------------------------\n"
            "💵 *TOTAL: ${_formatCurrency(total)}*";
      }

      String pesan =
          "$judul\n\n"
          "Halo Kak *${trans['nama_pelanggan']}*,\n"
          "$intro\n\n"
          "📦 Barang: ${trans['nama_produk']}\n"
          "🗓 Mulai: $tglMulai\n"
          "⏳ Paket: ${trans['jenis_sewa']}\n\n"
          "$bagianBiaya\n"
          "$infoRekening\n"
          "Terima kasih! 🙏";

      final Uri url = Uri.parse(
        "https://wa.me/$noHp?text=${Uri.encodeComponent(pesan)}",
      );
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw 'Gagal membuka WhatsApp';
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error WA: $e')));
    }
  }

  // --- BOTTOM SHEET SUKSES (DENGAN RINCIAN) ---
  void _showSuccessSheet(Map<String, dynamic> trans) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 60),
              const SizedBox(height: 10),
              const Text(
                "Transaksi Berhasil Disimpan!",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(height: 30),

              _rowDetail("Pelanggan", trans['nama_pelanggan']),
              _rowDetail("Produk", trans['nama_produk']),
              const SizedBox(height: 10),
              const Divider(),

              _rowDetail(
                "Harga Sewa",
                _formatCurrency((trans['harga_sewa'] ?? 0).toDouble()),
              ),
              _rowDetail(
                "Biaya Ongkir",
                _formatCurrency((trans['biaya_ongkir'] ?? 0).toDouble()),
              ),
              _rowDetail("Admin & Materai", "Rp 15.000"),
              const Divider(),
              _rowDetail(
                "TOTAL BAYAR",
                _formatCurrency((trans['total_biaya'] ?? 0).toDouble()),
                isBold: true,
                color: Colors.green,
              ),

              const SizedBox(height: 25),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _kirimInvoiceWA(trans),
                      icon: const Icon(Icons.chat),
                      label: const Text("Kirim WA"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _lihatSurat(trans),
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text("Lihat PDF"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "Tutup",
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _rowDetail(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[800],
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              fontSize: isBold ? 16 : 14,
              color: color ?? Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  // --- LOGIC LAINNYA ---
  void _updateStatus(int id, bool isBerjalan, String namaProduk) async {
    String newStatus = isBerjalan ? 'Berjalan' : 'Selesai';
    await DatabaseHelper.instance.updateStatusTransaksi(
      id,
      newStatus,
      namaProduk,
    );
    _refreshData();
  }

  Map<String, dynamic> _getRemainingDays(Map<String, dynamic> item) {
    if (item['status'] == 'Selesai')
      return {'text': 'Selesai', 'color': Colors.grey};

    DateTime tglSelesai;
    if (item['tanggal_akhir'] != null &&
        item['tanggal_akhir'].toString().isNotEmpty) {
      tglSelesai = DateTime.parse(item['tanggal_akhir']);
    } else {
      DateTime tglMulai = DateTime.parse(item['tanggal_mulai']);
      tglSelesai = item['jenis_sewa'] == 'Mingguan'
          ? tglMulai.add(const Duration(days: 7))
          : DateTime(tglMulai.year, tglMulai.month + 1, tglMulai.day);
    }

    DateTime hariIni = DateTime.now();
    DateTime hariIniNetral = DateTime(hariIni.year, hariIni.month, hariIni.day);
    DateTime tglSelesaiNetral = DateTime(
      tglSelesai.year,
      tglSelesai.month,
      tglSelesai.day,
    );
    int selisihHari = tglSelesaiNetral.difference(hariIniNetral).inDays;

    if (selisihHari > 3) {
      return {'text': 'Sisa $selisihHari hari', 'color': Colors.green};
    } else if (selisihHari <= 3 && selisihHari >= 0) {
      return {
        'text': selisihHari == 0
            ? 'Hari ini terakhir'
            : 'Sisa $selisihHari hari',
        'color': Colors.orange,
      };
    } else {
      return {'text': 'Lewat ${selisihHari.abs()} hari', 'color': Colors.red};
    }
  }

  void _showFormTransaksi() {
    final _formKey = GlobalKey<FormState>();
    List<Map<String, dynamic>> _listPelanggan = [];
    List<Map<String, dynamic>> _listProduk = [];
    String? _selectedPelangganNama;
    int? _selectedProdukId;
    Map<String, dynamic>? _selectedProdukData;
    String _jenisSewa = 'Mingguan';
    DateTime _tanggalMulai = DateTime.now();
    bool _pakaiOngkir = false;
    final _ongkirController = TextEditingController(text: '50000');

    Future<void> loadDropdownData(StateSetter setModalState) async {
      final pel = await DatabaseHelper.instance.getAllPelanggan();
      final prod = await DatabaseHelper.instance.getAvailableProducts();
      setModalState(() {
        _listPelanggan = pel;
        _listProduk = prod;
      });
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            if (_listPelanggan.isEmpty && _listProduk.isEmpty)
              loadDropdownData(setModalState);

            double hitungTotal() {
              double hargaDasar = 0;
              if (_selectedProdukData != null) {
                hargaDasar =
                    (_jenisSewa == 'Mingguan'
                            ? _selectedProdukData!['weekly_price']
                            : _selectedProdukData!['monthly_price'])
                        .toDouble();
              }
              double ongkir = _pakaiOngkir
                  ? double.tryParse(
                          _ongkirController.text.replaceAll('.', ''),
                        ) ??
                        0
                  : 0;
              return hargaDasar + ongkir + 15000;
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 16,
                right: 16,
                top: 16,
              ),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.9,
                ),
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            color: Colors.grey[300],
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          "Buat Transaksi Baru",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 20),

                        DropdownButtonFormField<String>(
                          decoration: const InputDecoration(
                            labelText: 'Pilih Pelanggan',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person),
                          ),
                          items: _listPelanggan
                              .map(
                                (item) => DropdownMenuItem(
                                  value: item['nama'].toString(),
                                  child: Text(item['nama']),
                                ),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setModalState(() => _selectedPelangganNama = val),
                          validator: (val) =>
                              val == null ? 'Wajib dipilih' : null,
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          value: _selectedProdukId,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Produk (Tersedia)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.inventory_2),
                          ),
                          items: _listProduk
                              .map(
                                (item) => DropdownMenuItem<int>(
                                  value: item['id'],
                                  child: Text(
                                    "${item['name']} - ${_formatCurrency((item['weekly_price'] ?? 0).toDouble())}/mgg",
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            setModalState(() {
                              _selectedProdukId = val;
                              _selectedProdukData = _listProduk.firstWhere(
                                (prod) => prod['id'] == val,
                              );
                            });
                          },
                          validator: (val) =>
                              val == null ? 'Wajib dipilih' : null,
                        ),
                        const SizedBox(height: 12),

                        const Text(
                          "Masa Sewa:",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: RadioListTile<String>(
                                title: const Text("Mingguan"),
                                value: "Mingguan",
                                groupValue: _jenisSewa,
                                contentPadding: EdgeInsets.zero,
                                onChanged: (val) =>
                                    setModalState(() => _jenisSewa = val!),
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<String>(
                                title: const Text("Bulanan"),
                                value: "Bulanan",
                                groupValue: _jenisSewa,
                                contentPadding: EdgeInsets.zero,
                                onChanged: (val) =>
                                    setModalState(() => _jenisSewa = val!),
                              ),
                            ),
                          ],
                        ),

                        if (_selectedProdukData != null)
                          Container(
                            padding: const EdgeInsets.all(10),
                            color: Colors.blue.shade50,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Harga $_jenisSewa:"),
                                Text(
                                  _formatCurrency(
                                    _jenisSewa == 'Mingguan'
                                        ? (_selectedProdukData!['weekly_price'] ??
                                                  0)
                                              .toDouble()
                                        : (_selectedProdukData!['monthly_price'] ??
                                                  0)
                                              .toDouble(),
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                readOnly: true,
                                controller: TextEditingController(
                                  text: DateFormat(
                                    'dd MMM yyyy',
                                    'id_ID',
                                  ).format(_tanggalMulai),
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Tgl Mulai',
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.calendar_today),
                                ),
                                onTap: () async {
                                  DateTime? picked = await showDatePicker(
                                    context: context,
                                    initialDate: _tanggalMulai,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2030),
                                  );
                                  if (picked != null)
                                    setModalState(() => _tanggalMulai = picked);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        SwitchListTile(
                          title: const Text("Biaya Ongkir"),
                          value: _pakaiOngkir,
                          onChanged: (val) =>
                              setModalState(() => _pakaiOngkir = val),
                        ),
                        if (_pakaiOngkir)
                          TextFormField(
                            controller: _ongkirController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Nominal Ongkir',
                              prefixText: 'Rp ',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => setModalState(() {}),
                          ),

                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.amber.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                color: Colors.amber,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  "Biaya Admin & Materai Rp 15.000 otomatis ditambahkan.",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const Divider(height: 30),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Total Akhir:",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              _formatCurrency(hitungTotal()),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue[800],
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                            onPressed: () async {
                              if (_formKey.currentState!.validate()) {
                                double hargaSewa = _jenisSewa == 'Mingguan'
                                    ? (_selectedProdukData!['weekly_price'] ??
                                              0)
                                          .toDouble()
                                    : (_selectedProdukData!['monthly_price'] ??
                                              0)
                                          .toDouble();
                                double ongkir = _pakaiOngkir
                                    ? double.tryParse(
                                            _ongkirController.text.replaceAll(
                                              '.',
                                              '',
                                            ),
                                          ) ??
                                          0
                                    : 0;
                                double totalAkhir = hargaSewa + ongkir + 15000;

                                String tglMulaiStr = DateFormat(
                                  'yyyy-MM-dd',
                                ).format(_tanggalMulai);
                                DateTime tglSelesaiAwal =
                                    _jenisSewa == 'Mingguan'
                                    ? _tanggalMulai.add(const Duration(days: 7))
                                    : DateTime(
                                        _tanggalMulai.year,
                                        _tanggalMulai.month + 1,
                                        _tanggalMulai.day,
                                      );
                                String tglAkhirStr = DateFormat(
                                  'yyyy-MM-dd',
                                ).format(tglSelesaiAwal);

                                Map<String, dynamic> rowTransaksi = {
                                  'nama_pelanggan': _selectedPelangganNama,
                                  'nama_produk': _selectedProdukData!['name'],
                                  'jenis_sewa': _jenisSewa,
                                  'tanggal_mulai': tglMulaiStr,
                                  'tanggal_akhir': tglAkhirStr,
                                  'harga_sewa': hargaSewa,
                                  'biaya_ongkir': ongkir,
                                  'total_biaya': totalAkhir,
                                  'status': 'Berjalan',
                                };

                                await DatabaseHelper.instance.buatTransaksi(
                                  rowTransaksi,
                                  _selectedProdukData!['id'],
                                );

                                if (mounted) {
                                  Navigator.pop(context); // Tutup Form
                                  _refreshData();
                                  _showSuccessSheet(
                                    rowTransaksi,
                                  ); // Munculkan Sheet Detail
                                }
                              }
                            },
                            child: const Text("SIMPAN"),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Riwayat Transaksi"),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _riwayatTransaksi.isEmpty
          ? const Center(child: Text("Belum ada transaksi"))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: _riwayatTransaksi.length,
              itemBuilder: (context, index) {
                final item = _riwayatTransaksi[index];
                final infoWaktu = _getRemainingDays(item);
                bool isBerjalan = item['status'] == 'Berjalan';

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: InkWell(
                    onTap: () async {
                      final refresh = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              DetailTransaksiPage(transaksi: item),
                        ),
                      );
                      if (refresh == true) _refreshData();
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['nama_pelanggan'],
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    if (isBerjalan)
                                      Text(
                                        infoWaktu['text'],
                                        style: TextStyle(
                                          color: infoWaktu['color'],
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  Transform.scale(
                                    scale: 0.8,
                                    child: Switch(
                                      value: isBerjalan,
                                      activeColor: Colors.blue,
                                      onChanged: (val) => _updateStatus(
                                        item['id'],
                                        val,
                                        item['nama_produk'],
                                      ),
                                    ),
                                  ),
                                  Text(
                                    isBerjalan ? "Berjalan" : "Selesai",
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isBerjalan
                                          ? Colors.blue
                                          : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const Divider(),
                          Row(
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  "${item['nama_produk']} (${item['jenis_sewa']})",
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "Mulai: ${DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(item['tanggal_mulai']))}",
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // --- BARIS TOMBOL AKSI & TOTAL ---
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // GROUP TOMBOL KIRI
                              Row(
                                children: [
                                  // Tombol Surat
                                  InkWell(
                                    onTap: () => _lihatSurat(item),
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.red[50],
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.red.shade200,
                                        ),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(
                                            Icons.picture_as_pdf,
                                            size: 14,
                                            color: Colors.red,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            "Surat",
                                            style: TextStyle(
                                              color: Colors.red,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Tombol Tagih (BARU)
                                  InkWell(
                                    onTap: () => _kirimPenagihanWA(item),
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange[50],
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.orange.shade200,
                                        ),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(
                                            Icons.notifications,
                                            size: 14,
                                            color: Colors.orange,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            "Tagih",
                                            style: TextStyle(
                                              color: Colors.orange,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              // TOTAL KANAN
                              Text(
                                _formatCurrency(item['total_biaya']),
                                style: TextStyle(
                                  color: Colors.green[700],
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showFormTransaksi,
        backgroundColor: Colors.blue[800],
        icon: const Icon(Icons.add_shopping_cart, color: Colors.white),
        label: const Text("Sewa Baru", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
