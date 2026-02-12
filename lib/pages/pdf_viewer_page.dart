import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';

class PdfViewerPage extends StatefulWidget {
  final String path;
  final String judul;

  const PdfViewerPage({super.key, required this.path, required this.judul});

  @override
  State<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends State<PdfViewerPage> {
  int _totalPages = 0;
  int _currentPage = 0;
  bool _isReady = false;

  // --- FUNGSI SHARE ---
  void _sharePdf() async {
    try {
      // Menggunakan XFile untuk Share Plus terbaru
      await Share.shareXFiles([
        XFile(widget.path),
      ], text: 'Dokumen: ${widget.judul}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal membagikan: $e')));
      }
    }
  }

  // --- FUNGSI PRINT ---
  void _printPdf() async {
    try {
      final file = File(widget.path);
      final bytes = await file.readAsBytes();

      await Printing.layoutPdf(
        onLayout: (format) async => bytes,
        name: widget.judul,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal mencetak: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.judul, style: const TextStyle(fontSize: 16)),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        actions: [
          // Tombol Print
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Cetak',
            onPressed: _printPdf,
          ),
          // Tombol Share
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Bagikan',
            onPressed: _sharePdf,
          ),
        ],
      ),
      body: Stack(
        children: [
          PDFView(
            filePath: widget.path,
            enableSwipe: true,
            swipeHorizontal: true, // Geser kanan-kiri
            autoSpacing: true,
            pageFling: true,
            pageSnap: true,
            onRender: (pages) {
              setState(() {
                _totalPages = pages!;
                _isReady = true;
              });
            },
            onPageChanged: (int? page, int? total) {
              setState(() {
                _currentPage = page!;
              });
            },
            onError: (error) {
              print(error.toString());
            },
            onPageError: (page, error) {
              print('$page: ${error.toString()}');
            },
          ),

          if (!_isReady) const Center(child: CircularProgressIndicator()),

          // Indikator Halaman
          if (_isReady)
            Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "Halaman ${_currentPage + 1} dari $_totalPages",
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
