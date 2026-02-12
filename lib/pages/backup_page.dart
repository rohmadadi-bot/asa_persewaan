import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:sqflite/sqflite.dart';
import '../data/db_helper.dart'; // Pastikan import ini benar

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _isLoading = false;

  // GANTI INI SESUAI NAMA DB DI DatabaseHelper ANDA
  final String dbName = 'asa_persewaan.db';

  // --- LOGIC BACKUP ---
  Future<void> _backupDatabase() async {
    setState(() => _isLoading = true);
    try {
      // 1. Dapatkan path database asli
      var databasesPath = await getDatabasesPath();
      String dbPath = p.join(databasesPath, dbName);

      // Cek apakah file database ada
      File dbFile = File(dbPath);
      if (!await dbFile.exists()) {
        throw "File database belum dibuat (Lakukan transaksi minimal sekali).";
      }

      // 2. Buat nama file backup dengan Tanggal & Jam
      // Format: backup_asa_2026-02-12_14-30-00.db
      String timestamp = DateFormat(
        'yyyy-MM-dd_HH-mm-ss',
      ).format(DateTime.now());
      String backupFileName = "backup_asa_$timestamp.db";

      // 3. Salin ke folder sementara (Cache/Documents) agar bisa di-share
      final directory = await getApplicationDocumentsDirectory();
      final String backupPath = p.join(directory.path, backupFileName);

      await dbFile.copy(backupPath);

      // 4. Buka Dialog Share
      // User bisa pilih "Save to Drive", "WhatsApp", atau "Copy to..."
      if (mounted) {
        setState(() => _isLoading = false);
        await Share.shareXFiles(
          [XFile(backupPath)],
          text: 'Backup Database ASA Persewaan ($timestamp)',
          subject: 'Backup Database',
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Gagal Backup: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // --- LOGIC RESTORE ---
  Future<void> _restoreDatabase() async {
    try {
      // 1. Pilih File Backup
      FilePickerResult? result = await FilePicker.platform.pickFiles();

      if (result != null) {
        setState(() => _isLoading = true);

        File sourceFile = File(result.files.single.path!);

        // Validasi sederhana (Cek ekstensi file)
        if (!sourceFile.path.endsWith('.db')) {
          throw "File yang dipilih bukan format database (.db)";
        }

        // 2. Dapatkan path database asli
        var databasesPath = await getDatabasesPath();
        String targetPath = p.join(databasesPath, dbName);

        // 3. TUTUP KONEKSI DB DULU (PENTING!)
        // Jika Anda sudah menambahkan closeDB di DatabaseHelper, panggil disini.
        // Jika belum, kita coba akses instance dan close manual jika memungkinkan,
        // atau kita timpa paksa (resiko error jika sedang open).
        try {
          await DatabaseHelper.instance.closeDB();
        } catch (e) {
          print("Warning close DB: $e");
        }

        // 4. Timpa file lama dengan file backup
        await sourceFile.copy(targetPath);

        setState(() => _isLoading = false);

        // 5. Sukses & Minta Restart
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Text("Restore Berhasil"),
              content: const Text(
                "Data berhasil dikembalikan.\n\n"
                "Silakan RESTART aplikasi (tutup penuh dan buka lagi) agar data terbaru dimuat dengan benar.",
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    // Keluar paksa (opsional, atau biarkan user keluar sendiri)
                    // exit(0);
                    Navigator.pop(ctx);
                  },
                  child: const Text("OK, Saya Mengerti"),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Gagal Restore: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Backup & Restore"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.cloud_sync_outlined,
                    size: 100,
                    color: Colors.teal,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    "Amankan Data Anda",
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "Lakukan backup secara berkala untuk menghindari kehilangan data transaksi.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 40),

                  // TOMBOL BACKUP
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _backupDatabase,
                      icon: const Icon(Icons.upload_file),
                      label: const Text("BACKUP DATA SEKARANG"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        elevation: 3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // TOMBOL RESTORE
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _isLoading ? null : _restoreDatabase,
                      icon: const Icon(Icons.download_for_offline),
                      label: const Text("RESTORE DARI FILE"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.teal,
                        side: const BorderSide(color: Colors.teal),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Colors.orange),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            "Perhatian: Melakukan Restore akan menimpa/menghapus semua data yang ada saat ini dengan data dari file backup.",
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_isLoading)
            Container(
              color: Colors.black45,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}
