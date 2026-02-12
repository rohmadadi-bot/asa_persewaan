import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import '../data/db_helper.dart';
import '../services/pdf_service.dart';
import 'pdf_viewer_page.dart';

class DetailTransaksiPage extends StatefulWidget {
  final Map<String, dynamic> transaksi;

  const DetailTransaksiPage({super.key, required this.transaksi});

  @override
  State<DetailTransaksiPage> createState() => _DetailTransaksiPageState();
}

class _DetailTransaksiPageState extends State<DetailTransaksiPage> {
  late Map<String, dynamic> _transaksiSaatIni;
  Map<String, dynamic>? _detailPelanggan;
  String? _buktiFotoPath;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _transaksiSaatIni = widget.transaksi;
    _loadDetailPelanggan();
  }

  Future<void> _loadDetailPelanggan() async {
    final allPelanggan = await DatabaseHelper.instance.getAllPelanggan();
    try {
      final pelanggan = allPelanggan.firstWhere(
        (p) => p['nama'] == _transaksiSaatIni['nama_pelanggan'],
      );
      setState(() {
        _detailPelanggan = pelanggan;
      });
    } catch (e) {
      // Handle jika pelanggan tidak ditemukan
    }
  }

  // --- LOGIC FORM EDIT (BOTTOM SHEET) ---
  void _tampilkanFormEdit() {
    final _formKey = GlobalKey<FormState>();
    List<Map<String, dynamic>> _listPelanggan = [];
    Map<String, dynamic>? _dataProdukAsli;

    String? _selectedPelangganNama = _transaksiSaatIni['nama_pelanggan'];
    String _jenisSewa = _transaksiSaatIni['jenis_sewa'];
    String _statusSewa = _transaksiSaatIni['status'];
    DateTime _tanggalMulai = DateTime.parse(_transaksiSaatIni['tanggal_mulai']);

    double ongkirAwal = (_transaksiSaatIni['biaya_ongkir'] ?? 0).toDouble();
    bool _pakaiOngkir = ongkirAwal > 0;
    final _ongkirController = TextEditingController(
      text: ongkirAwal.toInt().toString(),
    );

    Future<void> loadDropdownData(StateSetter setModalState) async {
      final pel = await DatabaseHelper.instance.getAllPelanggan();
      final allProduk = await DatabaseHelper.instance.getProducts();
      try {
        final produkKetemu = allProduk.firstWhere(
          (p) => p.name == _transaksiSaatIni['nama_produk'],
        );
        _dataProdukAsli = produkKetemu.toMap();
      } catch (e) {
        _dataProdukAsli = null;
      }
      setModalState(() {
        _listPelanggan = pel;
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
            if (_listPelanggan.isEmpty) loadDropdownData(setModalState);

            double getHargaSewaSaja() {
              if (_dataProdukAsli != null) {
                return _jenisSewa == 'Mingguan'
                    ? (_dataProdukAsli!['weekly_price'] ?? 0).toDouble()
                    : (_dataProdukAsli!['monthly_price'] ?? 0).toDouble();
              }
              return (_transaksiSaatIni['harga_sewa'] ?? 0).toDouble();
            }

            double hitungTotal() {
              double hargaDasar = getHargaSewaSaja();
              double ongkir = _pakaiOngkir
                  ? double.tryParse(
                          _ongkirController.text.replaceAll('.', ''),
                        ) ??
                        0
                  : 0;
              // INGAT: Logic ini mengikuti TransaksiPage, apakah mau otomatis +15rb lagi atau tidak?
              // Biasanya Edit Data HANYA mengubah data dasar, jadi saya biarkan murni harga+ongkir.
              // Jika ingin +15rb, tambahkan disini.
              return hargaDasar + ongkir;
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
                          "Edit Data Transaksi",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 20),

                        DropdownButtonFormField<String>(
                          value: _selectedPelangganNama,
                          decoration: const InputDecoration(
                            labelText: 'Pelanggan',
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

                        TextFormField(
                          initialValue: _transaksiSaatIni['nama_produk'],
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Produk (Tidak dapat diubah)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.inventory_2),
                            filled: true,
                            fillColor: Color(0xFFF5F5F5),
                          ),
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: _statusSewa,
                          decoration: const InputDecoration(
                            labelText: 'Status Transaksi',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.flag),
                          ),
                          items: ['Berjalan', 'Selesai']
                              .map(
                                (String val) => DropdownMenuItem(
                                  value: val,
                                  child: Text(
                                    val,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: val == 'Berjalan'
                                          ? Colors.blue
                                          : Colors.green,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setModalState(() => _statusSewa = val!),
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
                          onChanged: (val) => setModalState(() {
                            _pakaiOngkir = val;
                            if (!val) _ongkirController.text = "0";
                          }),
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

                        const Divider(height: 30),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Total Baru:",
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
                                double hargaSewaFinal = getHargaSewaSaja();
                                double ongkirFinal = _pakaiOngkir
                                    ? double.tryParse(
                                            _ongkirController.text.replaceAll(
                                              '.',
                                              '',
                                            ),
                                          ) ??
                                          0
                                    : 0;

                                Map<String, dynamic> dataUpdate = {
                                  'id': _transaksiSaatIni['id'],
                                  'nama_pelanggan': _selectedPelangganNama,
                                  'nama_produk':
                                      _transaksiSaatIni['nama_produk'],
                                  'jenis_sewa': _jenisSewa,
                                  'tanggal_mulai': DateFormat(
                                    'yyyy-MM-dd',
                                  ).format(_tanggalMulai),
                                  'harga_sewa': hargaSewaFinal,
                                  'biaya_ongkir': ongkirFinal,
                                  'total_biaya': hargaSewaFinal + ongkirFinal,
                                  'status': _statusSewa,
                                };

                                await DatabaseHelper.instance.updateTransaksi(
                                  dataUpdate,
                                );
                                Map<String, dynamic> transaksiTerupdate =
                                    Map.from(_transaksiSaatIni);
                                transaksiTerupdate.addAll(dataUpdate);

                                if (mounted) {
                                  setState(() {
                                    _transaksiSaatIni = transaksiTerupdate;
                                  });
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Perubahan berhasil disimpan!',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              }
                            },
                            child: const Text("SIMPAN PERUBAHAN"),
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

  // --- LOGIC HITUNG SISA HARI & WARNA ---
  Map<String, dynamic> _getSisaHariInfo() {
    if (_transaksiSaatIni['status'] == 'Selesai') {
      return {'text': 'Selesai', 'color': Colors.grey, 'value': 0};
    }

    DateTime tglSelesai;
    if (_transaksiSaatIni['tanggal_akhir'] != null) {
      tglSelesai = DateTime.parse(_transaksiSaatIni['tanggal_akhir']);
    } else {
      DateTime mulai = DateTime.parse(_transaksiSaatIni['tanggal_mulai']);
      if (_transaksiSaatIni['jenis_sewa'] == 'Mingguan') {
        tglSelesai = mulai.add(const Duration(days: 7));
      } else {
        tglSelesai = DateTime(mulai.year, mulai.month + 1, mulai.day);
      }
    }

    DateTime now = DateTime.now();
    DateTime dateOnlyNow = DateTime(now.year, now.month, now.day);
    DateTime dateOnlyEnd = DateTime(
      tglSelesai.year,
      tglSelesai.month,
      tglSelesai.day,
    );

    int sisaHari = dateOnlyEnd.difference(dateOnlyNow).inDays;

    Color color;
    String text;

    if (sisaHari > 3) {
      color = Colors.green;
      text = "$sisaHari Hari Lagi";
    } else if (sisaHari > 0 && sisaHari <= 3) {
      color = Colors.orange;
      text = "$sisaHari Hari Lagi (Segera)";
    } else if (sisaHari == 0) {
      color = Colors.red;
      text = "Jatuh Tempo HARI INI";
    } else {
      color = Colors.red;
      text = "Lewat ${sisaHari.abs()} Hari";
    }

    return {'text': text, 'color': color, 'value': sisaHari};
  }

  // --- FITUR UPLOAD BUKTI ---
  Future<void> _ambilFoto(ImageSource source) async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );
      if (photo != null) {
        setState(() {
          _buktiFotoPath = photo.path;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Foto berhasil diambil')));
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    }
  }

  void _showPilihanUpload() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.pop(ctx);
                _ambilFoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Ambil dari Galeri'),
              onTap: () {
                Navigator.pop(ctx);
                _ambilFoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- HELPER FORMATTING ---
  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  String _hitungWaktuHabis() {
    if (_transaksiSaatIni['tanggal_akhir'] != null) {
      return DateFormat(
        'dd MMMM yyyy',
        'id_ID',
      ).format(DateTime.parse(_transaksiSaatIni['tanggal_akhir']));
    }
    DateTime mulai = DateTime.parse(_transaksiSaatIni['tanggal_mulai']);
    if (_transaksiSaatIni['jenis_sewa'] == 'Mingguan') {
      return DateFormat(
        'dd MMMM yyyy',
        'id_ID',
      ).format(mulai.add(const Duration(days: 7)));
    } else {
      return DateFormat(
        'dd MMMM yyyy',
        'id_ID',
      ).format(DateTime(mulai.year, mulai.month + 1, mulai.day));
    }
  }

  // --- FITUR LIHAT PDF ---
  void _lihatSurat() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final detailProduk = {'name': _transaksiSaatIni['nama_produk']};
      final pelangganData =
          _detailPelanggan ?? {'nama': _transaksiSaatIni['nama_pelanggan']};

      File pdfFile = await PdfService.generatePerjanjian(
        transaksi: _transaksiSaatIni,
        produk: detailProduk,
        pelanggan: pelangganData,
      );

      if (mounted) {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PdfViewerPage(
              path: pdfFile.path,
              judul: "Surat - ${_transaksiSaatIni['nama_pelanggan']}",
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

  // --- FITUR KIRIM WA INVOICE ---
  void _kirimInvoiceWA() async {
    _kirimWAGeneric(
      "*INVOICE SEWA ASA PERSEWAAN*",
      "Berikut rincian sewa Anda",
    );
  }

  // --- FITUR KIRIM WA PENAGIHAN ---
  void _kirimPenagihanWA() async {
    String tglSelesai = _hitungWaktuHabis();
    _kirimWAGeneric(
      "*PENGINGAT MASA SEWA*",
      "Mengingatkan bahwa masa sewa Anda akan/telah berakhir pada *$tglSelesai*.\nMohon segera melakukan perpanjangan atau pengembalian unit.",
    );
  }

  // --- FUNGSI GENERATE PESAN WA ---
  void _kirimWAGeneric(String judul, String intro) async {
    try {
      String noHp = _detailPelanggan?['no_hp'] ?? '';
      if (noHp.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor HP pelanggan tidak ditemukan!')),
        );
        return;
      }
      if (noHp.startsWith('0')) noHp = '62${noHp.substring(1)}';

      String tglMulai = DateFormat(
        'dd MMM yyyy',
        'id_ID',
      ).format(DateTime.parse(_transaksiSaatIni['tanggal_mulai']));
      String total = _formatCurrency(
        (_transaksiSaatIni['total_biaya'] ?? 0).toDouble(),
      );

      // REKENING PEMBAYARAN
      String infoRekening =
          "\nPembayaran bisa Cash ataupun transfer kepada a/n ROHMAD ADI SETIYOKO\n"
          "•⁠  ⁠BRI : 006701018153530\n"
          "•⁠  ⁠Mandiri : 9000018064577\n"
          "•⁠  ⁠Bank Jateng : 3005032850\n"
          "•⁠  ⁠BCA : 1222137874\n";

      String pesan =
          "$judul\n\n"
          "Halo Kak *${_transaksiSaatIni['nama_pelanggan']}*,\n"
          "$intro\n\n"
          "📦 Barang: ${_transaksiSaatIni['nama_produk']}\n"
          "🗓 Mulai: $tglMulai\n"
          "⏳ Paket: ${_transaksiSaatIni['jenis_sewa']}\n"
          "💰 Total: *$total*\n"
          "$infoRekening\n"
          "Terima kasih! 🙏";

      final Uri url = Uri.parse(
        "https://wa.me/$noHp?text=${Uri.encodeComponent(pesan)}",
      );
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw 'Could not launch $url';
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  // --- LOGIC TOGGLE STATUS ---
  void _quickUpdateStatus(bool isBerjalan) async {
    String newStatus = isBerjalan ? 'Berjalan' : 'Selesai';
    await DatabaseHelper.instance.updateStatusTransaksi(
      _transaksiSaatIni['id'],
      newStatus,
      _transaksiSaatIni['nama_produk'],
    );
    setState(() {
      Map<String, dynamic> updated = Map.from(_transaksiSaatIni);
      updated['status'] = newStatus;
      _transaksiSaatIni = updated;
    });
  }

  void _konfirmasiHapus(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Hapus Transaksi?"),
        content: const Text(
          "Menghapus transaksi akan mengembalikan status barang menjadi 'Tersedia'.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Batal"),
          ),
          TextButton(
            onPressed: () async {
              await DatabaseHelper.instance.hapusTransaksi(
                _transaksiSaatIni['id'],
                _transaksiSaatIni['nama_produk'],
              );
              if (mounted) {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              }
            },
            child: const Text("Hapus", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // --- BUILD UI ---
  @override
  Widget build(BuildContext context) {
    bool isBerjalan = _transaksiSaatIni['status'] == 'Berjalan';
    final sisaInfo = _getSisaHariInfo();

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("Detail Transaksi"),
        centerTitle: true,
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, true),
        ),
        // --- TOMBOL EDIT (DI POJOK KANAN ATAS) ---
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: "Edit Transaksi",
            onPressed: _tampilkanFormEdit,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- 1. STATUS CARD ---
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isBerjalan
                                ? Colors.blue[50]
                                : Colors.green[50],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isBerjalan ? Icons.sync : Icons.check_circle,
                            color: isBerjalan ? Colors.blue : Colors.green,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Status Sewa",
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              _transaksiSaatIni['status'],
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: isBerjalan
                                    ? Colors.blue[800]
                                    : Colors.green[800],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Switch(
                      value: isBerjalan,
                      activeColor: Colors.blue,
                      onChanged: (val) => _quickUpdateStatus(val),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // --- 2. DETAIL PENYEWA ---
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                "Informasi Penyewa",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildDetailRow(
                      Icons.person,
                      "Nama",
                      _transaksiSaatIni['nama_pelanggan'],
                    ),
                    const Divider(),
                    _buildDetailRow(
                      Icons.credit_card,
                      "NIK",
                      _detailPelanggan?['nik'] ?? '-',
                    ),
                    const Divider(),
                    _buildDetailRow(
                      Icons.phone,
                      "No HP",
                      _detailPelanggan?['no_hp'] ?? '-',
                    ),
                    const Divider(),
                    _buildDetailRow(
                      Icons.location_on,
                      "Alamat",
                      "${_detailPelanggan?['alamat'] ?? '-'}, ${_detailPelanggan?['kecamatan'] ?? ''}",
                    ),

                    if (_detailPelanggan != null &&
                        _detailPelanggan!['foto_ktp'] != null &&
                        _detailPelanggan!['foto_ktp'].toString().isNotEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          const Text(
                            "Foto KTP:",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (_) => Dialog(
                                  child: Image.file(
                                    File(_detailPelanggan!['foto_ktp']),
                                  ),
                                ),
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(_detailPelanggan!['foto_ktp']),
                                height: 150,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (ctx, err, stack) => Container(
                                  height: 100,
                                  color: Colors.grey[200],
                                  child: const Center(
                                    child: Text(
                                      "Gagal memuat foto KTP",
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // --- 3. DETAIL BARANG & WAKTU ---
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                "Detail Barang & Waktu",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildDetailRow(
                      Icons.inventory_2,
                      "Nama Barang",
                      _transaksiSaatIni['nama_produk'],
                    ),
                    const Divider(),
                    _buildDetailRow(
                      Icons.timer,
                      "Paket Sewa",
                      _transaksiSaatIni['jenis_sewa'],
                    ),
                    const Divider(),
                    _buildDetailRow(
                      Icons.calendar_today,
                      "Tanggal Mulai",
                      DateFormat('dd MMMM yyyy', 'id_ID').format(
                        DateTime.parse(_transaksiSaatIni['tanggal_mulai']),
                      ),
                    ),
                    const Divider(),
                    _buildDetailRow(
                      Icons.event_available,
                      "Estimasi Selesai",
                      _hitungWaktuHabis(),
                      isValueBold: true,
                    ),
                    const Divider(),
                    // Sisa Hari
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.access_time_filled,
                          size: 20,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Sisa Masa Sewa",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (sisaInfo['color'] as Color)
                                      .withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: sisaInfo['color']),
                                ),
                                child: Text(
                                  sisaInfo['text'],
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: sisaInfo['color'],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // --- 4. PEMBAYARAN ---
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildDetailRow(
                      Icons.price_change,
                      "Harga Sewa",
                      _formatCurrency(
                        (_transaksiSaatIni['harga_sewa'] ?? 0).toDouble(),
                      ),
                    ),
                    const Divider(),
                    _buildDetailRow(
                      Icons.local_shipping,
                      "Biaya Ongkir",
                      _formatCurrency(
                        (_transaksiSaatIni['biaya_ongkir'] ?? 0).toDouble(),
                      ),
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.payments, size: 20, color: Colors.green),
                            SizedBox(width: 12),
                            Text(
                              "Total Bayar",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        Text(
                          _formatCurrency(
                            (_transaksiSaatIni['total_biaya'] ?? 0).toDouble(),
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // --- 5. BUKTI DUKUNG SEWA ---
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                "Bukti Dukung Sewa",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_buktiFotoPath != null)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(_buktiFotoPath!),
                              width: double.infinity,
                              height: 200,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: CircleAvatar(
                              backgroundColor: Colors.white,
                              child: IconButton(
                                icon: const Icon(
                                  Icons.edit,
                                  color: Colors.blue,
                                ),
                                onPressed: _showPilihanUpload,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      GestureDetector(
                        onTap: _showPilihanUpload,
                        child: Container(
                          width: double.infinity,
                          height: 150,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.grey[300]!,
                              style: BorderStyle.solid,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo,
                                size: 40,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "Upload Foto Bukti (Unit/Serah Terima)",
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // --- 6. TOMBOL AKSI UTAMA ---
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _lihatSurat,
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text("PDF"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[50],
                      foregroundColor: Colors.red,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.red.shade200),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _kirimInvoiceWA,
                    icon: const Icon(Icons.receipt_long),
                    label: const Text("Invoice WA"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[50],
                      foregroundColor: Colors.green,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.green.shade200),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // TOMBOL TAGIHAN WA
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _kirimPenagihanWA,
                icon: const Icon(Icons.notifications_active),
                label: const Text("Kirim Tagihan / Pengingat WA"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange[50],
                  foregroundColor: Colors.orange[800],
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: Colors.orange.shade200),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _konfirmasiHapus(context),
                icon: const Icon(Icons.delete_outline),
                label: const Text("Hapus Transaksi"),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value, {
    bool isValueBold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isValueBold
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: valueColor ?? Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
