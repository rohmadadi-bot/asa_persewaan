import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../data/db_helper.dart';

class PelangganPage extends StatefulWidget {
  const PelangganPage({super.key});

  @override
  State<PelangganPage> createState() => _PelangganPageState();
}

class _PelangganPageState extends State<PelangganPage> {
  // --- STATE VARIABLES ---
  List<Map<String, dynamic>> _listPelanggan = [];
  bool _isLoading = true;

  // State Form
  bool _isAmbilDariText = false;
  String? _imagePath;
  int? _selectedId; // ID untuk keperluan Edit

  // --- CONTROLLERS ---
  final _rawTextController = TextEditingController();
  final _namaController = TextEditingController();
  final _nikController = TextEditingController();
  final _hpController = TextEditingController();
  final _usahaController = TextEditingController();
  final _alamatController = TextEditingController();
  final _kotaController = TextEditingController();
  final _kecController = TextEditingController();
  final _lokasiController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _refreshPelangganList();
  }

  // --- DATABASE FUNCTIONS ---
  void _refreshPelangganList() async {
    final data = await DatabaseHelper.instance.getAllPelanggan();
    setState(() {
      _listPelanggan = data;
      _isLoading = false;
    });
  }

  // Logic Simpan (Bisa Insert Baru atau Update)
  void _simpanPelanggan() async {
    if (_namaController.text.isNotEmpty) {
      Map<String, dynamic> row = {
        'nama': _namaController.text,
        'nik': _nikController.text,
        'no_hp': _hpController.text,
        'nama_usaha': _usahaController.text,
        'alamat': _alamatController.text,
        'kota': _kotaController.text,
        'kecamatan': _kecController.text,
        'link_lokasi': _lokasiController.text,
        'image_path': _imagePath ?? '',
      };

      if (_selectedId != null) {
        // UPDATE MODE
        row['id'] = _selectedId; // Sertakan ID untuk where clause
        await DatabaseHelper.instance.updatePelanggan(row);
      } else {
        // INSERT MODE
        await DatabaseHelper.instance.insertPelanggan(row);
      }

      if (mounted) {
        Navigator.pop(context); // Tutup form
        _clearForm();
        _refreshPelangganList();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _selectedId != null ? 'Data Diperbarui!' : 'Data Tersimpan!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama wajib diisi!'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Logic Hapus
  void _deleteData(int id) async {
    await DatabaseHelper.instance.deletePelanggan(id);
    if (mounted) {
      Navigator.pop(context); // Tutup detail sheet
      _refreshPelangganList();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data berhasil dihapus'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // --- HELPER FUNCTIONS ---
  void _clearForm() {
    _selectedId = null; // Reset ID
    _rawTextController.clear();
    _namaController.clear();
    _nikController.clear();
    _hpController.clear();
    _usahaController.clear();
    _alamatController.clear();
    _kotaController.clear();
    _kecController.clear();
    _lokasiController.clear();
    setState(() {
      _isAmbilDariText = false;
      _imagePath = null;
    });
  }

  // Parsing WA
  void _parseWhatsAppForm(String text) {
    List<String> lines = text.split('\n');
    String getValue(String key) {
      for (String line in lines) {
        String cleanLine = line.trim();
        if (cleanLine.toLowerCase().startsWith(key.toLowerCase())) {
          List<String> parts = cleanLine.split(':');
          if (parts.length > 1) {
            String value = parts.sublist(1).join(':').trim();
            if (value.isEmpty || value.startsWith('*')) return '';
            return value;
          }
        }
      }
      return '';
    }

    _namaController.text = getValue('*Nama*');
    _nikController.text = getValue('*NIK*');
    _hpController.text = getValue('*No Hp*');
    _usahaController.text = getValue('*Nama Usaha*');
    _alamatController.text = getValue('*Alamat*');
    _kotaController.text = getValue('*Kabupaten/Kota*');
    _kecController.text = getValue('*Kec*');
    _lokasiController.text = getValue('*Link Lokasi*');
  }

  Future<void> _pasteText() async {
    ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data != null && data.text != null) {
      setState(() {
        _rawTextController.text = data.text!;
      });
      _parseWhatsAppForm(data.text!);
    }
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _imagePath = image.path;
      });
    }
  }

  // --- UI 1: DETAIL SHEET (Pelanggan di-klik) ---
  void _showDetailSheet(Map<String, dynamic> data) {
    // FIX BUG: Handle null safety agar tidak muncul tulisan "null - null"
    String kota = (data['kota'] ?? '').toString().trim();
    String kecamatan = (data['kecamatan'] ?? '').toString().trim();

    // Logika gabung: hanya tampilkan pemisah " / " jika keduanya ada isinya
    String lokasiGabung = '';
    if (kota.isNotEmpty && kecamatan.isNotEmpty) {
      lokasiGabung = "$kota / Kec. $kecamatan";
    } else if (kota.isNotEmpty) {
      lokasiGabung = kota;
    } else if (kecamatan.isNotEmpty) {
      lokasiGabung = "Kec. $kecamatan";
    } else {
      lokasiGabung = "-";
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                // Handle bar
                Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      // FOTO
                      Center(
                        child: Container(
                          height: 150,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(12),
                            image:
                                data['image_path'] != null &&
                                    data['image_path'].isNotEmpty
                                ? DecorationImage(
                                    image: FileImage(File(data['image_path'])),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child:
                              (data['image_path'] == null ||
                                  data['image_path'].isEmpty)
                              ? const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.person,
                                      size: 60,
                                      color: Colors.grey,
                                    ),
                                    Text("Tidak ada foto"),
                                  ],
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // NAMA & DETAIL
                      Text(
                        data['nama'],
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        "NIK: ${data['nik'] ?? '-'}",
                        style: TextStyle(color: Colors.grey[600]),
                        textAlign: TextAlign.center,
                      ),
                      const Divider(height: 30),

                      _buildDetailRow(Icons.phone, "No HP", data['no_hp']),
                      _buildDetailRow(Icons.store, "Usaha", data['nama_usaha']),
                      _buildDetailRow(Icons.home, "Alamat", data['alamat']),

                      // BAGIAN YANG DIPERBAIKI
                      _buildDetailRow(
                        Icons.location_city,
                        "Kota/Kec",
                        lokasiGabung,
                      ),

                      _buildDetailRow(Icons.map, "Lokasi", data['link_lokasi']),

                      const SizedBox(height: 40),

                      // TOMBOL ACTION (EDIT & HAPUS)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text("Hapus Pelanggan?"),
                                    content: Text(
                                      "Yakin ingin menghapus ${data['nama']}?",
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text("Batal"),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          _deleteData(data['id']);
                                        },
                                        child: const Text(
                                          "Hapus",
                                          style: TextStyle(color: Colors.red),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              icon: const Icon(Icons.delete, color: Colors.red),
                              label: const Text(
                                "Hapus",
                                style: TextStyle(color: Colors.red),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.red),
                              ),
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context); // Tutup detail
                                _showFormInput(
                                  pelangganEdit: data,
                                ); // Buka form edit
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.edit),
                              label: const Text("Edit"),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.orange),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  value.isNotEmpty ? value : "-",
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- UI 2: FORM INPUT (Tambah & Edit) ---
  void _showFormInput({Map<String, dynamic>? pelangganEdit}) {
    // Jika Mode Edit: Isi Controller dengan data lama
    if (pelangganEdit != null) {
      _selectedId = pelangganEdit['id'];
      _namaController.text = pelangganEdit['nama'] ?? '';
      _nikController.text = pelangganEdit['nik'] ?? '';
      _hpController.text = pelangganEdit['no_hp'] ?? '';
      _usahaController.text = pelangganEdit['nama_usaha'] ?? '';
      _alamatController.text = pelangganEdit['alamat'] ?? '';
      _kotaController.text = pelangganEdit['kota'] ?? '';
      _kecController.text = pelangganEdit['kecamatan'] ?? '';
      _lokasiController.text = pelangganEdit['link_lokasi'] ?? '';
      _imagePath = pelangganEdit['image_path'];
      _isAmbilDariText = false; // Matikan mode WA saat edit
    } else {
      _clearForm(); // Bersihkan jika tambah baru
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            Future<void> modalPasteText() async {
              await _pasteText();
              setModalState(() {});
            }

            Future<void> modalPickImage() async {
              await _pickImage();
              setModalState(() {});
            }

            Future<void> pasteLokasi() async {
              ClipboardData? data = await Clipboard.getData(
                Clipboard.kTextPlain,
              );
              if (data != null) {
                _lokasiController.text = data.text!;
                setModalState(() {});
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 16,
                right: 16,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pelangganEdit != null
                          ? 'Edit Data Pelanggan'
                          : 'Tambah Pelanggan Baru',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Toggle WA hanya muncul jika Tambah Baru
                    if (pelangganEdit == null) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: SwitchListTile(
                          title: const Text(
                            "Ambil dari Text (WA)",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: const Text("Isi form otomatis copas WA"),
                          value: _isAmbilDariText,
                          activeColor: Colors.blue,
                          onChanged: (val) {
                            setModalState(() {
                              _isAmbilDariText = val;
                            });
                          },
                        ),
                      ),
                      if (_isAmbilDariText) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _rawTextController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'Tempel teks WA disini...',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.paste),
                              onPressed: modalPasteText,
                            ),
                          ),
                          onChanged: (val) => _parseWhatsAppForm(val),
                        ),
                        const Divider(height: 30),
                      ],
                    ],
                    const SizedBox(height: 10),

                    // FIELDS
                    _buildTextField(
                      _namaController,
                      'Nama Lengkap',
                      Icons.person,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            _nikController,
                            'NIK',
                            Icons.badge,
                            inputType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildTextField(
                            _hpController,
                            'No Hp',
                            Icons.phone,
                            inputType: TextInputType.phone,
                          ),
                        ),
                      ],
                    ),
                    _buildTextField(
                      _usahaController,
                      'Nama Usaha',
                      Icons.store,
                    ),
                    _buildTextField(_alamatController, 'Alamat', Icons.home),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            _kotaController,
                            'Kab/Kota',
                            Icons.location_city,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildTextField(
                            _kecController,
                            'Kecamatan',
                            Icons.map,
                          ),
                        ),
                      ],
                    ),
                    _buildTextField(
                      _lokasiController,
                      'Link Lokasi',
                      Icons.pin_drop,
                      suffix: IconButton(
                        icon: const Icon(Icons.paste, color: Colors.blue),
                        onPressed: pasteLokasi,
                      ),
                    ),

                    const SizedBox(height: 10),
                    // UPLOAD IMAGE
                    InkWell(
                      onTap: modalPickImage,
                      child: Container(
                        width: double.infinity,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade400),
                        ),
                        child: _imagePath != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.file(
                                  File(_imagePath!),
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo, color: Colors.grey),
                                  Text("Upload Foto"),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // BUTTON SAVE
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _simpanPelanggan,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: Text(
                          pelangganEdit != null ? 'UPDATE DATA' : 'SIMPAN DATA',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType inputType = TextInputType.text,
    Widget? suffix,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: inputType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20, color: Colors.orange),
          suffixIcon: suffix,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 12,
            horizontal: 12,
          ),
          isDense: true,
        ),
      ),
    );
  }

  // --- MAIN SCREEN ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Pelanggan'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _listPelanggan.isEmpty
          ? const Center(child: Text("Belum ada data pelanggan"))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: _listPelanggan.length,
              itemBuilder: (context, index) {
                final data = _listPelanggan[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  elevation: 2,
                  child: InkWell(
                    // KLIK ITEM -> BUKA DETAIL BOTTOM SHEET
                    onTap: () => _showDetailSheet(data),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.orange.shade100,
                        backgroundImage:
                            data['image_path'] != null &&
                                data['image_path'].isNotEmpty
                            ? FileImage(File(data['image_path']))
                            : null,
                        child:
                            (data['image_path'] == null ||
                                data['image_path'].isEmpty)
                            ? Text(
                                data['nama'][0].toUpperCase(),
                                style: const TextStyle(color: Colors.orange),
                              )
                            : null,
                      ),
                      title: Text(
                        data['nama'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(data['alamat'] ?? '-'),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showFormInput(), // Tanpa parameter = Tambah Baru
        backgroundColor: Colors.orange,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Tambah", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
