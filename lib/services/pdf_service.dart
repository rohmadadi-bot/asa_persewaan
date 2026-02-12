import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PdfService {
  static Future<File> generatePerjanjian({
    required Map<String, dynamic> transaksi,
    required Map<String, dynamic> produk,
    required Map<String, dynamic> pelanggan,
  }) async {
    final pdf = pw.Document();

    // 1. LOAD ASSETS
    pw.MemoryImage? logoImage;
    pw.MemoryImage? ttdImage;

    try {
      final imgData = await rootBundle.load('assets/logo.png');
      logoImage = pw.MemoryImage(imgData.buffer.asUint8List());
    } catch (e) {}

    try {
      final ttdData = await rootBundle.load('assets/ttd.png');
      ttdImage = pw.MemoryImage(ttdData.buffer.asUint8List());
    } catch (e) {}

    // 2. FORMAT DATA
    final rupiah = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    DateTime tglMulai = DateTime.parse(transaksi['tanggal_mulai']);
    DateTime tglAkhir;
    if (transaksi['tanggal_akhir'] != null) {
      tglAkhir = DateTime.parse(transaksi['tanggal_akhir']);
    } else {
      tglAkhir = transaksi['jenis_sewa'] == 'Mingguan'
          ? tglMulai.add(const Duration(days: 7))
          : DateTime(tglMulai.year, tglMulai.month + 1, tglMulai.day);
    }

    String strTglMulai = DateFormat('dd MMMM yyyy', 'id_ID').format(tglMulai);
    String strTglAkhir = DateFormat('dd MMMM yyyy', 'id_ID').format(tglAkhir);
    String strTglSekarang = DateFormat(
      'dd MMMM yyyy',
      'id_ID',
    ).format(DateTime.now());

    // --- HALAMAN 1 (Header s/d Pasal 5) ---
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat(
          21.5 * PdfPageFormat.cm,
          33.0 * PdfPageFormat.cm,
        ), // F4
        margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 30),
        build: (pw.Context context) {
          return [
            // HEADER
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (logoImage != null)
                  pw.Container(
                    width: 60,
                    height: 60,
                    margin: const pw.EdgeInsets.only(right: 15),
                    child: pw.Image(logoImage),
                  ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        "ASA Persewaan",
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blue800,
                        ),
                      ),
                      pw.Text(
                        "Solusi Kebutuhan Tanpa Riba. Sewa Saja",
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontStyle: pw.FontStyle.italic,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Phone/WA: 6281327184081",
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.Text(
                        "Email: -",
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 5),
            pw.Divider(thickness: 2),
            pw.SizedBox(height: 15),

            // JUDUL
            pw.Center(
              child: pw.Text(
                "Form Perjanjian Kerjasama Penyewaan Barang",
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  decoration: pw.TextDecoration.underline,
                ),
              ),
            ),
            pw.SizedBox(height: 15),

            pw.Text(
              "Yang bertanda tangan di bawah ini:",
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 8),

            // PIHAK 1
            pw.Text(
              "PIHAK PERTAMA (Penyedia Barang):",
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 10),
              child: pw.Column(
                children: [
                  _buildRow("Nama", ": ROHMAD ADI SETIYOKO"),
                  _buildRow("NIK", ": 3501072408940002"),
                  _buildRow(
                    "Alamat",
                    ": Perumahan Citra Harmoni 3. Blok Lily No. 6 Mertoyudan, Kab. Magelang",
                  ),
                  _buildRow("No. HP/WA", ": 6281327184081"),
                ],
              ),
            ),
            pw.SizedBox(height: 10),

            // PIHAK 2
            pw.Text(
              "PIHAK KEDUA (Penyewa):",
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 10),
              child: pw.Column(
                children: [
                  _buildRow("Nama", ": ${pelanggan['nama']}"),
                  _buildRow("NIK", ": ${pelanggan['nik'] ?? '-'}"),
                  _buildRow(
                    "Alamat",
                    ": ${pelanggan['alamat']}, ${pelanggan['kecamatan']}",
                  ),
                  _buildRow("No. HP/WA", ": ${pelanggan['no_hp']}"),
                ],
              ),
            ),
            pw.SizedBox(height: 15),

            pw.Text(
              "Dengan ini kedua belah pihak sepakat untuk mengadakan perjanjian kerjasama penyewaan barang dengan ketentuan sebagai berikut:",
              style: const pw.TextStyle(fontSize: 10),
              textAlign: pw.TextAlign.justify,
            ),
            pw.SizedBox(height: 10),

            // PASAL 1
            _buildPasal("Pasal 1 - Objek Sewa", [
              "PIHAK PERTAMA menyewakan kepada PIHAK KEDUA unit: ${produk['name']} - SN: ${produk['serial_number'] ?? '-'}",
            ], isBoldContent: true),

            // PASAL 2
            _buildPasal("Pasal 2 - Jangka Waktu Sewa", [
              "1. Masa sewa berlaku selama 1 ${transaksi['jenis_sewa'] == 'Mingguan' ? 'Minggu' : 'Bulan'}, terhitung sejak tanggal $strTglMulai sampai dengan tanggal $strTglAkhir, dan dapat diperpanjang setiap periodenya.",
              "2. Perpanjangan sewa dapat dilakukan berdasarkan kesepakatan kedua belah pihak, yaitu pembayaran perpanjangan sewa maksimal tanggal sesuai tanggal mulai sewa setiap periodenya.",
            ]),

            // PASAL 3
            _buildPasal("Pasal 3 - Pembayaran Sewa", [
              "1. PIHAK KEDUA membayar biaya sewa awal dan perpanjangan sebesar ${rupiah.format(transaksi['harga_sewa'])} setiap ${transaksi['jenis_sewa'] == 'Mingguan' ? 'Mingguan' : 'Bulanan'}.",
              "2. Jika PIHAK KEDUA memperpanjang masa sewa maka aturan pembayaran sesuai dengan Pasal 2 poin 2.",
              "3. Jika PIHAK KEDUA melakukan keterlambatan pembayaran perpanjang selama 2 hari setelah tanggal perpanjang, maka PIHAK KEDUA berkewajiban membayar denda sebesar Rp. 10.000 / hari",
              "4. Pembayaran dapat dilakukan melalui transfer bank atas nama ROHMAD ADI SETIYOKO dengan no. rekening:\n   BRI: 006701018153530\n   Mandiri: 9000018064577\n   Bank Jateng: 3005032850\n   BCA: 1222137874",
            ]),

            // PASAL 4
            _buildPasal("Pasal 4 - Tanggung Jawab", [
              "1. PIHAK KEDUA wajib menjaga Objek Sewa dalam keadaan baik selama masa sewa.",
              "2. Jika terjadi kerusakan akibat kelalaian PIHAK KEDUA, maka biaya perbaikan ditanggung oleh PIHAK KEDUA.",
              "3. Jika kerusakan disebabkan karena faktor teknis/pemakaian normal, maka perbaikan menjadi tanggung jawab PIHAK PERTAMA.",
              "4. PIHAK KEDUA dilarang meminjamkan atau menyewakan kepada orang lain unit yang disewanya.",
            ]),

            // PASAL 5
            _buildPasal("Pasal 5 - Pengembalian", [
              "1. Setelah masa sewa berakhir, PIHAK KEDUA wajib mengembalikan Objek Sewa dalam kondisi baik, dan tidak dalam keadaan rusak.",
              "2. Jika terjadi kerusakan saat pengembalian maka berlaku Pasal 4.",
              "3. Jika Objek Sewa hilang, PIHAK KEDUA wajib mengganti dengan unit baru sesuai dengan spesifikasi unit yang disewa atau setara secara spesifikasi.",
            ]),
          ];
        },
      ),
    );

    // --- HALAMAN 2 (Pasal 6 s/d Tanda Tangan) ---
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat(
          21.5 * PdfPageFormat.cm,
          33.0 * PdfPageFormat.cm,
        ), // F4
        margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 30),
        build: (pw.Context context) {
          return [
            // PASAL 6
            _buildPasal("Pasal 6 - Penyelesaian Permasalahan", [
              "1. Permasalahan akan diselesaikan dengan mengedepankan musyawarah, hingga mufakat.",
              "2. Jika musyawarah yang dilakukan tidak menemui hasil mufakat, maka akan dilajutkan pada jalur hukum.",
            ]),

            // PASAL 7
            _buildPasal("Pasal 7 - Lain-lain", [
              "Hal-hal lain yang belum diatur dalam perjanjian ini akan diselesaikan secara musyawarah mufakat.",
            ]),

            pw.SizedBox(height: 15),
            pw.Text(
              "Demikian perjanjian ini dibuat dengan sebenar-benarnya, ditandatangani di atas materai, dalam keadaan sadar tanpa ada paksaan dari pihak manapun.",
              style: const pw.TextStyle(fontSize: 10),
              textAlign: pw.TextAlign.justify,
            ),
            pw.SizedBox(height: 20),

            // --- TANDA TANGAN SEJAJAR ---
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // KIRI (PIHAK PERTAMA)
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // Label Pihak
                    pw.Text(
                      "PIHAK PERTAMA",
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),

                    // Area TTD
                    pw.Container(
                      height: 80,
                      width: 100,
                      alignment: pw.Alignment.center,
                      child: ttdImage != null
                          ? pw.Image(ttdImage, width: 150, height: 120)
                          : pw.SizedBox(height: 60),
                    ),

                    // Nama Terang
                    pw.Text(
                      "ROHMAD ADI SETIYOKO",
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        decoration: pw.TextDecoration.underline,
                      ),
                    ),
                  ],
                ),

                // KANAN (PIHAK KEDUA)
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // Tanggal & Label Pihak
                    pw.Text(
                      "Magelang, $strTglSekarang",
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      "PIHAK KEDUA",
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),

                    // Area TTD
                    pw.Container(
                      height: 80,
                      width: 200,
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          // Kotak Materai
                          pw.Container(
                            width: 40,
                            height: 40,
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(
                                color: PdfColors.black,
                                width: 1,
                              ),
                            ),
                            child: pw.Center(
                              child: pw.Text(
                                "Materai\nTempel\nDi Sini",
                                textAlign: pw.TextAlign.center,
                                style: const pw.TextStyle(
                                  fontSize: 6,
                                  color: PdfColors.grey700,
                                ),
                              ),
                            ),
                          ),
                          // Spacer untuk geser nama
                          pw.SizedBox(width: 170),
                        ],
                      ),
                    ),

                    // Nama Terang
                    pw.Text(
                      pelanggan['nama'],
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        decoration: pw.TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    try {
      final Uint8List bytes = await pdf.save();
      final dir = await getTemporaryDirectory();
      final fileName =
          "Surat_Jalan_${DateTime.now().millisecondsSinceEpoch}.pdf";
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      return file;
    } catch (e) {
      throw Exception("Gagal menyimpan PDF: $e");
    }
  }

  // --- HELPER WIDGETS ---

  static pw.Widget _buildRow(String label, String value) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 70,
          child: pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
        ),
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
        ),
      ],
    );
  }

  static pw.Widget _buildPasal(
    String title,
    List<String> contents, {
    bool isBoldContent = false,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
        ...contents
            .map(
              (content) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 2),
                child: pw.Text(
                  content,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: isBoldContent
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                  ),
                  textAlign: pw.TextAlign.justify,
                ),
              ),
            )
            .toList(),
        pw.SizedBox(height: 8),
      ],
    );
  }
}
