import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../../../core/theme/app_theme.dart';
import '../data/document_model.dart';
import '../data/document_repository.dart';

class DocumentViewerScreen extends ConsumerStatefulWidget {
  final VehicleDocument document;

  const DocumentViewerScreen({super.key, required this.document});

  @override
  ConsumerState<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen> {
  Uint8List? _documentBytes;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDocument();
  }

  Future<void> _loadDocument() async {
    try {
      final targetPath = widget.document.localFilePath ?? widget.document.imagePath;
      if (targetPath != null) {
        final bytes = await ref.read(documentRepositoryProvider).getSecureImage(targetPath);
        if (mounted) {
          setState(() {
            _documentBytes = bytes;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _error = "No scan attached to this document.";
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = "Failed to load document: $e";
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // Pure black for viewing
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.close),
          color: Colors.white,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.document.title.toUpperCase(),
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.0,
          ),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator(color: AppTheme.jamaicanGreen)
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      _error!,
                      style: GoogleFonts.inter(color: AppTheme.errorRed),
                      textAlign: TextAlign.center,
                    ),
                  )
                : widget.document.localFilePath != null && widget.document.localFilePath!.endsWith('.pdf')
                    ? SfPdfViewer.memory(_documentBytes!)
                    : InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Image.memory(
                          _documentBytes!,
                          fit: BoxFit.contain,
                        ),
                      ),
      ),
    );
  }
}
