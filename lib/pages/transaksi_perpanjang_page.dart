import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart'; // WAJIB: Tambahkan ini
import '../data/db_helper.dart';

class TransaksiPerpanjangPage extends StatefulWidget {
  const TransaksiPerpanjangPage({super.key});

  @override
  State<TransaksiPerpanjangPage> createState() =>
      _TransaksiPerpanjangPageState();
}

class _TransaksiPerpanjangPageState extends State<TransaksiPerpanjangPage> {
  List<Map<String, dynamic>> _riwayatPerpanjang = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  void _refreshData() async {
    final data = await DatabaseHelper.instance.getAllPerpanjang();
    setState(() {
      _riwayatPerpanjang = data;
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

  // --- LOGIC KIRIM WA PERPANJANGAN (BARU) ---
  void _kirimWAPerpanjang(
    String namaPelanggan,
    String namaProduk,
    double nominal,
    DateTime tglAkhirBaru,
  ) async {
    try {
      // 1. Cari No HP Pelanggan berdasarkan Nama
      final allPelanggan = await DatabaseHelper.instance.getAllPelanggan();
      final detailPelanggan = allPelanggan.firstWhere(
        (p) => p['nama'] == namaPelanggan,
        orElse: () => <String, dynamic>{},
      );

      String noHp = detailPelanggan['no_hp'] ?? '';

      if (noHp.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor HP pelanggan tidak ditemukan!')),
        );
        return;
      }

      // Format 08.. jadi 628..
      if (noHp.startsWith('0')) {
        noHp = '62${noHp.substring(1)}';
      }

      String tglJatuhTempo = DateFormat(
        'dd MMM yyyy',
        'id_ID',
      ).format(tglAkhirBaru);
      String total = _formatCurrency(nominal);

      // 2. Susun Pesan
      String pesan =
          "*KONFIRMASI PERPANJANGAN SEWA*\n\n"
          "Halo Kak *${namaPelanggan}*,\n"
          "Perpanjangan sewa Anda telah kami terima:\n\n"
          "📦 Barang: $namaProduk\n"
          "💰 Nominal: *$total*\n"
          "🗓 Jatuh Tempo Baru: *$tglJatuhTempo*\n\n"
          "Terima kasih telah memperpanjang sewa di ASA Persewaan! 🙏";

      // 3. Buka WhatsApp
      final Uri url = Uri.parse(
        "https://wa.me/$noHp?text=${Uri.encodeComponent(pesan)}",
      );

      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw 'Gagal membuka WhatsApp';
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal kirim WA: $e')));
    }
  }

  // --- FORM INPUT PERPANJANG (BOTTOM SHEET) ---
  void _showFormPerpanjang() {
    final _formKey = GlobalKey<FormState>();
    final _nominalController = TextEditingController();

    List<Map<String, dynamic>> _listTransaksiAktif = [];
    List<dynamic> _listMasterProduk = [];

    int? _selectedTransaksiId;
    String _namaProdukOtomatis = "";
    String _namaPelangganTerpilih = "";

    DateTime _tglAkhirSaatIni = DateTime.now();
    DateTime _tglAkhirBaru = DateTime.now();

    String _jenisPerpanjang = 'Bulanan';
    double _hargaMingguan = 0;
    double _hargaBulanan = 0;

    Future<void> loadData(StateSetter setModalState) async {
      final transData = await DatabaseHelper.instance.getTransaksiBerjalan();
      final prodData = await DatabaseHelper.instance.getProducts();

      setModalState(() {
        _listTransaksiAktif = transData;
        _listMasterProduk = prodData;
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
            if (_listTransaksiAktif.isEmpty) {
              loadData(setModalState);
            }

            void updateKalkulasi() {
              double hargaBaru = 0;
              if (_jenisPerpanjang == 'Mingguan') {
                hargaBaru = _hargaMingguan;
                _tglAkhirBaru = _tglAkhirSaatIni.add(const Duration(days: 7));
              } else {
                hargaBaru = _hargaBulanan;
                _tglAkhirBaru = DateTime(
                  _tglAkhirSaatIni.year,
                  _tglAkhirSaatIni.month + 1,
                  _tglAkhirSaatIni.day,
                );
              }
              setModalState(() {
                _nominalController.text = hargaBaru.toInt().toString();
              });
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
                          "Input Perpanjangan Sewa",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 20),

                        DropdownButtonFormField<int>(
                          decoration: const InputDecoration(
                            labelText: 'Pilih Pelanggan (Status Berjalan)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person_search),
                          ),
                          isExpanded: true,
                          items: _listTransaksiAktif.map((item) {
                            return DropdownMenuItem<int>(
                              value: item['id'],
                              child: Text(
                                "${item['nama_pelanggan']} - ${item['nama_produk']}",
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            var selectedTrx = _listTransaksiAktif.firstWhere(
                              (e) => e['id'] == val,
                            );
                            String namaProd = selectedTrx['nama_produk'];
                            String tglDbStr =
                                selectedTrx['tanggal_akhir'] ??
                                selectedTrx['tanggal_mulai'];
                            DateTime currentExpiry = DateTime.parse(tglDbStr);

                            var masterProd;
                            try {
                              masterProd = _listMasterProduk.firstWhere(
                                (p) => p.name == namaProd,
                              );
                            } catch (e) {
                              masterProd = null;
                            }

                            setModalState(() {
                              _selectedTransaksiId = val;
                              _namaProdukOtomatis = namaProd;
                              _namaPelangganTerpilih =
                                  selectedTrx['nama_pelanggan'];
                              _tglAkhirSaatIni = currentExpiry;

                              if (masterProd != null) {
                                _hargaMingguan = masterProd.weeklyPrice
                                    .toDouble();
                                _hargaBulanan = masterProd.monthlyPrice
                                    .toDouble();
                              } else {
                                _hargaMingguan =
                                    (selectedTrx['harga_sewa'] ?? 0).toDouble();
                                _hargaBulanan = 0;
                              }
                              updateKalkulasi();
                            });
                          },
                          validator: (val) =>
                              val == null ? 'Wajib dipilih' : null,
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          key: ValueKey(_namaProdukOtomatis),
                          initialValue: _namaProdukOtomatis,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Produk yang disewa',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.inventory_2),
                            filled: true,
                            fillColor: Color(0xFFF5F5F5),
                          ),
                        ),
                        const SizedBox(height: 12),

                        const Text(
                          "Durasi Tambahan:",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: RadioListTile<String>(
                                title: const Text("1 Minggu"),
                                value: "Mingguan",
                                groupValue: _jenisPerpanjang,
                                contentPadding: EdgeInsets.zero,
                                onChanged: (val) {
                                  if (_selectedTransaksiId != null) {
                                    setModalState(() {
                                      _jenisPerpanjang = val!;
                                      updateKalkulasi();
                                    });
                                  }
                                },
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<String>(
                                title: const Text("1 Bulan"),
                                value: "Bulanan",
                                groupValue: _jenisPerpanjang,
                                contentPadding: EdgeInsets.zero,
                                onChanged: (val) {
                                  if (_selectedTransaksiId != null) {
                                    setModalState(() {
                                      _jenisPerpanjang = val!;
                                      updateKalkulasi();
                                    });
                                  }
                                },
                              ),
                            ),
                          ],
                        ),

                        TextFormField(
                          controller: _nominalController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Nominal Perpanjang (Rp)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.monetization_on),
                            prefixText: 'Rp ',
                            helperText:
                                "Nominal diambil dari data produk saat ini",
                          ),
                          validator: (val) => (val == null || val.isEmpty)
                              ? 'Wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 12),

                        if (_selectedTransaksiId != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade100),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Simulasi Perpanjangan:",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text("Jatuh Tempo Saat Ini:"),
                                    Text(
                                      DateFormat(
                                        'dd MMM yyyy',
                                      ).format(_tglAkhirSaatIni),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text("Jatuh Tempo BARU:"),
                                    Text(
                                      DateFormat(
                                        'dd MMM yyyy',
                                      ).format(_tglAkhirBaru),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green[800],
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 24),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.purple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                            onPressed: () async {
                              if (_formKey.currentState!.validate()) {
                                double nominal =
                                    double.tryParse(
                                      _nominalController.text.replaceAll(
                                        '.',
                                        '',
                                      ),
                                    ) ??
                                    0;

                                Map<String, dynamic> row = {
                                  'id_transaksi': _selectedTransaksiId,
                                  'tgl_bayar': DateFormat(
                                    'yyyy-MM-dd HH:mm',
                                  ).format(DateTime.now()),
                                  'nominal': nominal,
                                  'keterangan': 'Perpanjang $_jenisPerpanjang',
                                };

                                String tglAkhirBaruStr = DateFormat(
                                  'yyyy-MM-dd',
                                ).format(_tglAkhirBaru);

                                await DatabaseHelper.instance
                                    .prosesPerpanjangan(
                                      row,
                                      _selectedTransaksiId!,
                                      tglAkhirBaruStr,
                                    );

                                if (mounted) {
                                  Navigator.pop(context); // Tutup Form
                                  _refreshData();
                                  // TAMPILKAN HASIL + TOMBOL WA
                                  _showDetailSuccess(
                                    _namaPelangganTerpilih,
                                    _namaProdukOtomatis,
                                    nominal,
                                    _tglAkhirBaru,
                                  );
                                }
                              }
                            },
                            child: const Text("SIMPAN PERPANJANG"),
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

  // --- BOTTOM SHEET DETAIL SUKSES (UPDATED) ---
  void _showDetailSuccess(
    String pelanggan,
    String produk,
    double nominal,
    DateTime tglAkhir,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 60),
              const SizedBox(height: 16),
              const Text(
                "Perpanjangan Berhasil!",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const Divider(height: 30),

              _buildDetailRow("Pelanggan", pelanggan),
              const SizedBox(height: 8),
              _buildDetailRow("Produk", produk),
              const SizedBox(height: 8),
              _buildDetailRow(
                "Nominal",
                _formatCurrency(nominal),
                isBold: true,
              ),
              const SizedBox(height: 8),
              _buildDetailRow(
                "Jatuh Tempo Baru",
                DateFormat('dd MMMM yyyy').format(tglAkhir),
                isBold: true,
                color: Colors.purple,
              ),

              const SizedBox(height: 30),

              // --- TOMBOL WA (BARU) ---
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green, // Warna WA
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () {
                    _kirimWAPerpanjang(pelanggan, produk, nominal, tglAkhir);
                  },
                  icon: const Icon(Icons.chat),
                  label: const Text("Kirim Konfirmasi WA"),
                ),
              ),
              const SizedBox(height: 10),

              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    "Tutup",
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.grey[600])),
        Text(
          value,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            fontSize: 16,
            color: color ?? Colors.black,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Riwayat Perpanjang"),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _riwayatPerpanjang.isEmpty
          ? const Center(child: Text("Belum ada data perpanjangan"))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: _riwayatPerpanjang.length,
              itemBuilder: (context, index) {
                final item = _riwayatPerpanjang[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.purple[50],
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.more_time, color: Colors.purple),
                    ),
                    title: Text(
                      item['nama_pelanggan'] ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("${item['nama_produk']} - ${item['keterangan']}"),
                        Text(
                          item['tgl_bayar'],
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    trailing: Text(
                      _formatCurrency(item['nominal']),
                      style: const TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showFormPerpanjang,
        backgroundColor: Colors.purple,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          "Input Perpanjang",
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}
