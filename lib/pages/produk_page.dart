import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../data/db_helper.dart';
import '../models/produk_model.dart';

class ProdukPage extends StatefulWidget {
  const ProdukPage({super.key});

  @override
  State<ProdukPage> createState() => _ProdukPageState();
}

class _ProdukPageState extends State<ProdukPage> {
  List<Product> _products = [];
  List<String> _suggestionTypes = [];
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  @override
  void initState() {
    super.initState();
    _refreshProductList();
  }

  void _refreshProductList() async {
    final data = await _dbHelper.getProducts();
    final types = await _dbHelper.getProductTypes();
    setState(() {
      _products = data;
      _suggestionTypes = types;
    });
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  // --- LOGIC HITUNG PENGHASILAN (BARU) ---
  Future<Map<String, double>> _getProductIncome(String productName) async {
    final db = await _dbHelper.database;

    // 1. Hitung Total Transaksi Awal (Sewa + Ongkir + Admin)
    final resTrans = await db.rawQuery(
      "SELECT SUM(total_biaya) as total FROM transaksi WHERE nama_produk = ?",
      [productName],
    );
    double totalAwal = (resTrans.first['total'] as num?)?.toDouble() ?? 0.0;

    // 2. Hitung Total Perpanjangan
    // Kita perlu join karena tabel perpanjang tidak simpan nama produk, cuma id_transaksi
    final resExt = await db.rawQuery(
      '''
      SELECT SUM(p.nominal) as total 
      FROM riwayat_perpanjang p
      JOIN transaksi t ON p.id_transaksi = t.id
      WHERE t.nama_produk = ?
    ''',
      [productName],
    );
    double totalPerpanjang = (resExt.first['total'] as num?)?.toDouble() ?? 0.0;

    return {
      'awal': totalAwal,
      'perpanjang': totalPerpanjang,
      'total': totalAwal + totalPerpanjang,
    };
  }

  void _deleteProduct(int id) async {
    await _dbHelper.deleteProduct(id);
    if (mounted) {
      Navigator.pop(context);
      _refreshProductList();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Produk berhasil dihapus')));
    }
  }

  // --- FORM SHEET (TAMBAH & EDIT) ---
  void _showProductFormSheet({Product? product}) {
    final bool isEdit = product != null;
    final _formKey = GlobalKey<FormState>();

    final TextEditingController _nameController = TextEditingController(
      text: isEdit ? product.name : '',
    );
    final TextEditingController _serialController = TextEditingController(
      text: isEdit ? product.serialNumber : '',
    );

    final TextEditingController _priceController = TextEditingController(
      text: isEdit ? product.purchasePrice.toInt().toString() : '',
    );
    final TextEditingController _weeklyPriceController = TextEditingController(
      text: isEdit ? product.weeklyPrice.toInt().toString() : '',
    );
    final TextEditingController _monthlyPriceController = TextEditingController(
      text: isEdit ? product.monthlyPrice.toInt().toString() : '',
    );

    final TextEditingController _dateController = TextEditingController();

    String? _selectedType = isEdit ? product.type : null;
    List<String> _selectedImages = isEdit ? List.from(product.photoPaths) : [];

    DateTime _selectedDate = isEdit
        ? DateTime.tryParse(product.purchaseDate) ?? DateTime.now()
        : DateTime.now();
    _dateController.text = DateFormat('yyyy-MM-dd').format(_selectedDate);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            double parsePrice(String text) {
              if (text.isEmpty) return 0.0;
              String cleanText = text.replaceAll(RegExp(r'[^0-9]'), '');
              return double.tryParse(cleanText) ?? 0.0;
            }

            Future<void> _pickImageSource() async {
              showModalBottomSheet(
                context: context,
                builder: (ctx) => SafeArea(
                  child: Wrap(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.camera_alt),
                        title: const Text('Kamera'),
                        onTap: () async {
                          Navigator.pop(ctx);
                          final XFile? img = await ImagePicker().pickImage(
                            source: ImageSource.camera,
                          );
                          if (img != null)
                            setModalState(() => _selectedImages.add(img.path));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.photo_library),
                        title: const Text('Galeri'),
                        onTap: () async {
                          Navigator.pop(ctx);
                          final List<XFile> imgs = await ImagePicker()
                              .pickMultiImage();
                          if (imgs.isNotEmpty)
                            setModalState(
                              () => _selectedImages.addAll(
                                imgs.map((e) => e.path),
                              ),
                            );
                        },
                      ),
                    ],
                  ),
                ),
              );
            }

            Future<void> _pickDate() async {
              DateTime? picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setModalState(() {
                  _selectedDate = picked;
                  _dateController.text = DateFormat(
                    'yyyy-MM-dd',
                  ).format(picked);
                });
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 16,
                right: 16,
                top: 16,
              ),
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isEdit ? "Edit Produk" : "Tambah Produk Baru",
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),

                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nama Barang *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'Nama barang wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      Autocomplete<String>(
                        optionsBuilder: (TextEditingValue val) {
                          if (val.text == '')
                            return const Iterable<String>.empty();
                          return _suggestionTypes.where(
                            (opt) => opt.toLowerCase().contains(
                              val.text.toLowerCase(),
                            ),
                          );
                        },
                        onSelected: (selection) => _selectedType = selection,
                        fieldViewBuilder:
                            (
                              context,
                              typeController,
                              focusNode,
                              onEditingComplete,
                            ) {
                              if (isEdit &&
                                  typeController.text.isEmpty &&
                                  _selectedType != null) {
                                typeController.text = _selectedType!;
                              }
                              typeController.addListener(() {
                                _selectedType = typeController.text;
                              });
                              return TextFormField(
                                controller: typeController,
                                focusNode: focusNode,
                                onEditingComplete: onEditingComplete,
                                decoration: const InputDecoration(
                                  labelText: 'Jenis Barang *',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'Jenis barang wajib diisi'
                                    : null,
                              );
                            },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _serialController,
                        decoration: const InputDecoration(
                          labelText: 'No Seri',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _dateController,
                              readOnly: true,
                              onTap: _pickDate,
                              decoration: const InputDecoration(
                                labelText: 'Tgl Beli',
                                border: OutlineInputBorder(),
                                suffixIcon: Icon(Icons.calendar_today),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _priceController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Harga Beli *',
                                border: OutlineInputBorder(),
                                prefixText: 'Rp ',
                              ),
                              validator: (val) => val == null || val.isEmpty
                                  ? 'Wajib diisi'
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      const Text(
                        "Harga Sewa",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _weeklyPriceController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Per Minggu *',
                                border: OutlineInputBorder(),
                                prefixText: 'Rp ',
                              ),
                              validator: (val) => val == null || val.isEmpty
                                  ? 'Wajib diisi'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _monthlyPriceController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Per Bulan *',
                                border: OutlineInputBorder(),
                                prefixText: 'Rp ',
                              ),
                              validator: (val) => val == null || val.isEmpty
                                  ? 'Wajib diisi'
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Foto (${_selectedImages.length})",
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          TextButton.icon(
                            onPressed: _pickImageSource,
                            icon: const Icon(Icons.add_a_photo),
                            label: const Text("Tambah"),
                          ),
                        ],
                      ),
                      if (_selectedImages.isNotEmpty)
                        SizedBox(
                          height: 80,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedImages.length,
                            itemBuilder: (context, index) {
                              return Stack(
                                children: [
                                  Container(
                                    width: 80,
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.grey),
                                      image: DecorationImage(
                                        image: FileImage(
                                          File(_selectedImages[index]),
                                        ),
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 8,
                                    child: GestureDetector(
                                      onTap: () => setModalState(
                                        () => _selectedImages.removeAt(index),
                                      ),
                                      child: const Icon(
                                        Icons.cancel,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 24),

                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: Colors.blue[800],
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          if (_formKey.currentState!.validate()) {
                            if (_selectedType == null ||
                                _selectedType!.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Jenis barang wajib diisi'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                              return;
                            }

                            try {
                              final tempProduct = Product(
                                id: isEdit ? product.id : null,
                                name: _nameController.text,
                                type: _selectedType!,
                                serialNumber: _serialController.text,
                                purchaseDate: _dateController.text,
                                purchasePrice: parsePrice(
                                  _priceController.text,
                                ),
                                weeklyPrice: parsePrice(
                                  _weeklyPriceController.text,
                                ),
                                monthlyPrice: parsePrice(
                                  _monthlyPriceController.text,
                                ),
                                photoPaths: _selectedImages,
                                status: isEdit ? product.status : 1,
                              );

                              if (isEdit) {
                                await _dbHelper.updateProduct(tempProduct);
                              } else {
                                await _dbHelper.insertProduct(tempProduct);
                              }

                              if (context.mounted) {
                                Navigator.pop(context);
                                if (isEdit) Navigator.pop(context);
                                _refreshProductList();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isEdit
                                          ? 'Produk diperbarui'
                                          : 'Produk disimpan',
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text("Error: $e"),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Mohon lengkapi semua kolom bertanda *',
                                ),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          }
                        },
                        child: Text(isEdit ? "UPDATE PRODUK" : "SIMPAN PRODUK"),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --- DETAIL SHEET ---
  void _showDetailProductSheet(Product product) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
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
                      // Galeri Foto
                      if (product.photoPaths.isNotEmpty)
                        SizedBox(
                          height: 250,
                          child: PageView.builder(
                            itemCount: product.photoPaths.length,
                            itemBuilder: (context, index) {
                              return Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  image: DecorationImage(
                                    image: FileImage(
                                      File(product.photoPaths[index]),
                                    ),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                child: Align(
                                  alignment: Alignment.bottomRight,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    margin: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      "${index + 1}/${product.photoPaths.length}",
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        )
                      else
                        Container(
                          height: 150,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.image_not_supported,
                                size: 50,
                                color: Colors.grey,
                              ),
                              Text("Tidak ada foto"),
                            ],
                          ),
                        ),

                      const SizedBox(height: 20),

                      // Header Info
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              product.name,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: product.status == 1
                                  ? Colors.green[100]
                                  : Colors.red[100],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              product.status == 1 ? "Tersedia" : "Terpakai",
                              style: TextStyle(
                                color: product.status == 1
                                    ? Colors.green[800]
                                    : Colors.red[800],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      Text(
                        "Jenis: ${product.type}",
                        style: TextStyle(color: Colors.grey[700], fontSize: 16),
                      ),

                      // --- INFORMASI PENGHASILAN (BARU) ---
                      const SizedBox(height: 20),
                      FutureBuilder<Map<String, double>>(
                        future: _getProductIncome(product.name),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          final data = snapshot.data!;

                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.monetization_on,
                                      color: Colors.green[800],
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      "Total Penghasilan",
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green[900],
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(color: Colors.green),
                                const SizedBox(height: 4),
                                _buildIncomeRow(
                                  "Transaksi Awal",
                                  data['awal']!,
                                ),
                                _buildIncomeRow(
                                  "Perpanjangan",
                                  data['perpanjang']!,
                                ),
                                const Divider(),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      "TOTAL BERSIH",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      _formatCurrency(data['total']!),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.green[800],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      const Divider(height: 30),

                      // Informasi Detail
                      _buildDetailRow(
                        Icons.qr_code,
                        "No Seri",
                        product.serialNumber.isNotEmpty
                            ? product.serialNumber
                            : "-",
                      ),
                      const SizedBox(height: 15),
                      _buildDetailRow(
                        Icons.monetization_on,
                        "Harga Beli",
                        _formatCurrency(product.purchasePrice),
                      ),
                      const SizedBox(height: 15),

                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            _buildDetailRow(
                              Icons.calendar_view_week,
                              "Sewa Mingguan",
                              _formatCurrency(product.weeklyPrice),
                            ),
                            const SizedBox(height: 10),
                            _buildDetailRow(
                              Icons.calendar_month,
                              "Sewa Bulanan",
                              _formatCurrency(product.monthlyPrice),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 15),
                      _buildDetailRow(
                        Icons.date_range,
                        "Tanggal Beli",
                        product.purchaseDate,
                      ),

                      const SizedBox(height: 40),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text("Hapus Produk?"),
                                    content: Text(
                                      "Anda yakin ingin menghapus ${product.name}?",
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text("Batal"),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(context);
                                          _deleteProduct(product.id!);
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
                                _showProductFormSheet(product: product);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue[800],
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
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey[600]),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            Text(
              value,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildIncomeRow(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[800])),
          Text(_formatCurrency(amount)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Daftar Produk"),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
      ),
      body: _products.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 80,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Belum ada produk.",
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  TextButton(
                    onPressed: () => _showProductFormSheet(),
                    child: const Text("Tambah Sekarang"),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: _products.length,
              itemBuilder: (context, index) {
                final item = _products[index];
                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: InkWell(
                    onTap: () => _showDetailProductSheet(item),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                            image: item.photoPaths.isNotEmpty
                                ? DecorationImage(
                                    image: FileImage(
                                      File(item.photoPaths.first),
                                    ),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: item.photoPaths.isEmpty
                              ? const Icon(Icons.image, color: Colors.grey)
                              : null,
                        ),
                        title: Text(
                          item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${item.type} • ${item.serialNumber}",
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[700],
                              ),
                            ),
                            Text(
                              _formatCurrency(item.purchasePrice),
                              style: TextStyle(
                                color: Colors.blue[800],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: item.status == 1
                                    ? Colors.green[100]
                                    : Colors.red[100],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: item.status == 1
                                      ? Colors.green
                                      : Colors.red,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                item.status == 1 ? "Tersedia" : "Terpakai",
                                style: TextStyle(
                                  color: item.status == 1
                                      ? Colors.green[800]
                                      : Colors.red[800],
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProductFormSheet(),
        backgroundColor: Colors.blue[800],
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          "Tambah Produk",
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}
