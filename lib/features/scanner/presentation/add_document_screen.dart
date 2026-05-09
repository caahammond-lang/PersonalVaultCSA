import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart' hide PdfDocument;
import 'package:pdfx/pdfx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../documents/data/document_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/presentation/document_provider.dart';
import '../../profile/presentation/profile_provider.dart';
import '../data/ai_scanner_service.dart';

class AddDocumentScreen extends ConsumerStatefulWidget {
  const AddDocumentScreen({super.key});

  @override
  ConsumerState<AddDocumentScreen> createState() => _AddDocumentScreenState();
}

class _AddDocumentScreenState extends ConsumerState<AddDocumentScreen>
    with SingleTickerProviderStateMixin {
  // ── Phase control ──────────────────────────────────────────────────────────
  // Phase 0 = capture, Phase 1 = review
  int _phase = 0;

  // ── Scan state ─────────────────────────────────────────────────────────────
  File? _selectedImage;
  bool _isScanning = false;
  bool _isSaving = false;
  String? _scanError;

  // ── Extracted data (editable) ──────────────────────────────────────────────
  DocumentType _docType = DocumentType.driversLicense;
  Map<String, dynamic> _metadata = {};

  final Map<String, TextEditingController> _ctrl = {
    // Personal
    'name': TextEditingController(),
    'trn': TextEditingController(),
    'sex': TextEditingController(),
    'address': TextEditingController(),
    // Vehicle
    'plate': TextEditingController(),
    'make': TextEditingController(),
    'model': TextEditingController(),
    'year': TextEditingController(),
    'color': TextEditingController(),
    'bodyType': TextEditingController(),
    'chassis': TextEditingController(),
    'engine': TextEditingController(),
    'fuel': TextEditingController(),
    'cc': TextEditingController(),
    // Authority
    'docNumber': TextEditingController(),
    'issuer': TextEditingController(),
  };

  DateTime? _issueDate;
  DateTime? _expiryDate;
  DateTime? _dobDate;

  late AnimationController _shimmerCtrl;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Image pick ─────────────────────────────────────────────────────────────
  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
    if (result == null || result.files.single.path == null) return;
    setState(() {
      _selectedImage = File(result.files.single.path!);
      _phase = 1;
      _isScanning = true;
      _scanError = null;
    });
    await _runScan();
  }

  Future<void> _pick(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 90);
    if (picked == null) return;
    setState(() {
      _selectedImage = File(picked.path);
      _phase = 1;
      _isScanning = true;
      _scanError = null;
    });
    await _runScan();
  }

  // ── AI Scan ────────────────────────────────────────────────────────────────
  Future<void> _runScan() async {
    try {
      final result =
          await AIScannerService.extractDocumentData(_selectedImage!);
      if (result == null) {
        setState(() {
          _scanError = 'Could not read the document. Please fill in manually.';
          _isScanning = false;
        });
        return;
      }
      _populateFrom(result);
    } catch (e) {
      setState(() {
        _scanError = 'Scan failed: $e';
        _isScanning = false;
      });
    }
  }

  void _populateFrom(VehicleDocument d) {
    setState(() {
      _docType = d.type;
      _metadata = Map<String, dynamic>.from(d.metadata);
      _ctrl['name']?.text = d.personalInfo?.name ?? '';
      _ctrl['trn']?.text = d.personalInfo?.trn ?? '';
      _ctrl['sex']?.text = d.personalInfo?.sex ?? '';
      _ctrl['address']?.text = d.personalInfo?.address ?? '';
      _ctrl['plate']?.text = d.vehicleInfo?.plateNumber ?? '';
      _ctrl['make']?.text = d.vehicleInfo?.make ?? '';
      _ctrl['model']?.text = d.vehicleInfo?.model ?? '';
      _ctrl['year']?.text = d.vehicleInfo?.year ?? '';
      _ctrl['color']?.text = d.vehicleInfo?.color ?? '';
      _ctrl['bodyType']?.text = d.vehicleInfo?.bodyType ?? '';
      _ctrl['chassis']?.text = d.vehicleInfo?.chassisNumber ?? '';
      _ctrl['engine']?.text = d.vehicleInfo?.engineNumber ?? '';
      _ctrl['fuel']?.text = d.vehicleInfo?.fuelType ?? '';
      _ctrl['cc']?.text = d.vehicleInfo?.ccRating ?? '';
      _ctrl['docNumber']?.text = d.authorityInfo.documentNumber ?? '';
      _ctrl['issuer']?.text = d.authorityInfo.issuerLocation ?? '';
      _issueDate = d.authorityInfo.issueDate;
      _expiryDate = d.authorityInfo.expiryDate;
      _dobDate = d.personalInfo?.dateOfBirth;
      _isScanning = false;
    });
  }

  // ── Save ───────────────────────────────────────────────────────────────────
  Future<void> _save() async {
    final existingDocs = ref.read(documentListProvider);
    VehicleDocument? matchedDoc;

    for (final doc in existingDocs) {
      if (doc.type == _docType) {
        if (_docType == DocumentType.driversLicense ||
            _docType == DocumentType.passport ||
            _docType == DocumentType.trn) {
          matchedDoc = doc;
          break;
        } else {
          final newPlate = _ctrl['plate']?.text.trim();
          if (newPlate != null && newPlate.isNotEmpty && doc.vehicleInfo?.plateNumber == newPlate) {
            matchedDoc = doc;
            break;
          }
        }
      }
    }

    bool replaceExisting = false;
    if (matchedDoc != null) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppTheme.cardDarkGrey,
          title: const Text('Existing Document Found', style: TextStyle(color: Colors.white)),
          content: Text(
            'An existing ${_docType.displayName} was found. Would you like to replace and archive the old document, or save this as a separate entry?',
            style: const TextStyle(color: AppTheme.textGrey),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'separate'),
              child: const Text('Save as Separate', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.jamaicanGreen),
              onPressed: () => Navigator.pop(context, 'replace'),
              child: const Text('Replace', style: TextStyle(color: Colors.black)),
            ),
          ],
        ),
      );

      if (choice == null) return; // User cancelled
      if (choice == 'replace') replaceExisting = true;
    }

    setState(() => _isSaving = true);
    String? imagePath;
    String? localFilePath;

    if (_selectedImage != null) {
      if (_selectedImage!.path.toLowerCase().endsWith('.pdf')) {
        localFilePath = await ref.read(documentRepositoryProvider).saveSecureImage(_selectedImage!);
        try {
          final document = await PdfDocument.openFile(_selectedImage!.path);
          final page = await document.getPage(1);
          final pageImage = await page.render(
            width: page.width,
            height: page.height,
            format: PdfPageImageFormat.jpeg,
          );
          if (pageImage != null) {
            final tempDir = await getTemporaryDirectory();
            final tempJpeg = File(path.join(
              tempDir.path, 
              'thumb_${DateTime.now().millisecondsSinceEpoch}.jpg'
            ));
            await tempJpeg.writeAsBytes(pageImage.bytes);
            imagePath = await ref.read(documentRepositoryProvider).saveSecureImage(tempJpeg);
            await tempJpeg.delete();
          }
          await page.close();
          await document.close();
        } catch (e) {
          debugPrint('Error generating PDF thumbnail: $e');
        }
      } else {
        imagePath = await ref.read(documentRepositoryProvider).saveSecureImage(_selectedImage!);
      }
    }

    final hasPersonal = _needsPersonal(_docType);
    final hasVehicle = _needsVehicle(_docType);

    final doc = VehicleDocument(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: _docType,
      title: _docType.displayName,
      subtitle: _ctrl['name']?.text ?? '',
      metadata: _metadata,
      personalInfo: hasPersonal
          ? PersonalInfo(
              name: _v('name'),
              trn: _v('trn'),
              sex: _v('sex'),
              address: _v('address'),
              dateOfBirth: _dobDate,
            )
          : null,
      vehicleInfo: hasVehicle
          ? VehicleInfo(
              plateNumber: _v('plate'),
              make: _v('make'),
              model: _v('model'),
              year: _v('year'),
              color: _v('color'),
              bodyType: _v('bodyType'),
              chassisNumber: _v('chassis'),
              engineNumber: _v('engine'),
              fuelType: _v('fuel'),
              ccRating: _v('cc'),
            )
          : null,
      authorityInfo: DocumentAuthorityInfo(
        documentNumber: _v('docNumber'),
        issueDate: _issueDate,
        expiryDate: _expiryDate,
        issuerLocation: _v('issuer'),
      ),
      imagePath: imagePath,
      localFilePath: localFilePath,
      isEncrypted: imagePath != null || localFilePath != null,
    ).addAuditLog(action: 'Document Captured & Secured');

    if (replaceExisting && matchedDoc != null) {
      await ref.read(documentListProvider.notifier).archiveDocument(matchedDoc.id);
    }
    await ref.read(documentListProvider.notifier).addDocument(doc);

    // Profile Generation Logic
    final existingName = ref.read(profileProvider);
    if (existingName.isEmpty &&
        hasPersonal &&
        _v('name') != null &&
        _v('name')!.isNotEmpty) {
      await ref.read(profileProvider.notifier).saveProfile(_v('name')!);
    }

    if (mounted) Navigator.pop(context);
  }

  String? _v(String key) {
    final t = _ctrl[key]?.text.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  bool _needsPersonal(DocumentType t) => [
        DocumentType.driversLicense,
        DocumentType.registration,
        DocumentType.trn,
        DocumentType.passport
      ].contains(t);

  bool _needsVehicle(DocumentType t) => [
        DocumentType.registration,
        DocumentType.fitness,
        DocumentType.insurance
      ].contains(t);

  // ── Date picker ────────────────────────────────────────────────────────────
  Future<void> _pickDate(String which) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          which == 'dob' ? now.subtract(const Duration(days: 365 * 20)) : now,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      builder: (ctx, child) => Theme(
        data: AppTheme.darkTheme.copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppTheme.jamaicanGreen,
            onPrimary: Colors.white,
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (which == 'expiry') _expiryDate = picked;
      if (which == 'issue') _issueDate = picked;
      if (which == 'dob') _dobDate = picked;
    });
  }

  // ══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _phase == 0 ? 'SCAN DOCUMENT' : 'REVIEW & SAVE',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
        actions: [
          if (_phase == 1 && !_isScanning)
            TextButton(
              onPressed: _isSaving ? null : _save,
              child: Text(
                'SAVE',
                style: GoogleFonts.inter(
                  color: AppTheme.jamaicanGreen,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
            ),
        ],
      ),
      body: _phase == 0 ? _buildCapturePage() : _buildReviewPage(),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // PHASE 0 — CAPTURE
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildCapturePage() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          const Spacer(flex: 2),

          // Icon
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.jamaicanGreen.withOpacity(0.1),
              border: Border.all(
                  color: AppTheme.jamaicanGreen.withOpacity(0.3), width: 1.5),
            ),
            child: const Icon(Icons.document_scanner_outlined,
                color: AppTheme.jamaicanGreen, size: 44),
          ).animate().fadeIn(duration: 400.ms).scaleXY(begin: 0.85),

          const SizedBox(height: 28),

          Text(
            'Add a Document',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ).animate().fadeIn(delay: 100.ms),

          const SizedBox(height: 10),

          Text(
            'Take a photo or choose an existing image.\nThe AI will extract all the details automatically.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: AppTheme.textGrey,
              fontSize: 14,
              height: 1.6,
            ),
          ).animate().fadeIn(delay: 150.ms),

          const Spacer(flex: 2),

          // Camera button
          _BigActionButton(
            icon: Icons.camera_alt_outlined,
            label: 'Take Photo',
            color: AppTheme.jamaicanGreen,
            onTap: () => _pick(ImageSource.camera),
          ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2),

          const SizedBox(height: 14),

          // Gallery button
          _BigActionButton(
            icon: Icons.folder_open_outlined,
            label: 'Choose File',
            color: Colors.white,
            outlined: true,
            onTap: _pickFile,
          ).animate().fadeIn(delay: 260.ms).slideY(begin: 0.2),

          const Spacer(flex: 1),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // PHASE 1 — REVIEW
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildReviewPage() {
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
          children: [
            // ── Document image ───────────────────────────────────────────
            _buildImagePreview(),
            const SizedBox(height: 24),

            // ── Scanning overlay or fields ───────────────────────────────
            if (_isScanning)
              _buildScanningState()
            else if (_scanError != null)
              _buildErrorState()
            else ...[
              // Doc type selector
              _buildDocTypeSelector(),
              const SizedBox(height: 24),

              // Dynamic field groups
              if (_needsPersonal(_docType)) ...[
                _sectionHeader('PERSONAL INFORMATION', Icons.person_outline),
                const SizedBox(height: 12),
                _field(_ctrl['name']!, 'Full Name'),
                _row(_field(_ctrl['trn']!, 'TRN'),
                    _field(_ctrl['sex']!, 'Sex (M/F)')),
                if (_docType == DocumentType.driversLicense ||
                    _docType == DocumentType.passport)
                  _dateTile('Date of Birth', _dobDate, 'dob'),
                const SizedBox(height: 20),
              ],

              if (_needsVehicle(_docType)) ...[
                _sectionHeader('VEHICLE', Icons.directions_car_outlined),
                const SizedBox(height: 12),
                _row(_field(_ctrl['plate']!, 'Plate No.'),
                    _field(_ctrl['make']!, 'Make')),
                _row(_field(_ctrl['model']!, 'Model'),
                    _field(_ctrl['year']!, 'Year')),
                if (_docType == DocumentType.registration)
                  _row(_field(_ctrl['color']!, 'Color'),
                      _field(_ctrl['bodyType']!, 'Body Type')),
                if (_docType == DocumentType.registration ||
                    _docType == DocumentType.fitness) ...[
                  _row(_field(_ctrl['chassis']!, 'Chassis No.'),
                      _field(_ctrl['engine']!, 'Engine No.')),
                  _row(_field(_ctrl['fuel']!, 'Fuel'),
                      _field(_ctrl['cc']!, 'C.C. Rating')),
                ],
                const SizedBox(height: 20),
              ],

              _sectionHeader('DOCUMENT DETAILS', Icons.verified_outlined),
              const SizedBox(height: 12),
              _field(
                  _ctrl['docNumber']!,
                  _docType == DocumentType.insurance
                      ? 'Policy No.'
                      : 'Document No.'),
              _field(
                  _ctrl['issuer']!,
                  _docType == DocumentType.insurance
                      ? 'Insurer'
                      : 'Issuer / Location'),
              _row(
                _dateTile('Issue Date', _issueDate, 'issue'),
                _dateTile('Expiry Date', _expiryDate, 'expiry'),
              ),
            ],
          ],
        ),

        // ── Floating Save Button ─────────────────────────────────────────
        if (!_isScanning && _scanError == null)
          Positioned(
            bottom: 24,
            left: 20,
            right: 20,
            child: _SaveButton(
              isSaving: _isSaving,
              onTap: _save,
            ),
          ),
      ],
    );
  }

  // ── Image preview with scan overlay ───────────────────────────────────────
  Widget _buildImagePreview() {
    final isPdf = _selectedImage!.path.toLowerCase().endsWith('.pdf');
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 1.58,
        child: Stack(
          fit: StackFit.expand,
          children: [
            isPdf
                ? SfPdfViewer.file(_selectedImage!,
                    canShowScrollHead: false, canShowScrollStatus: false)
                : Image.file(_selectedImage!, fit: BoxFit.cover),
            // Green tint + scan line while scanning
            if (_isScanning) ...[
              Container(color: AppTheme.jamaicanGreen.withOpacity(0.15)),
              AnimatedBuilder(
                animation: _shimmerCtrl,
                builder: (_, __) {
                  return Positioned(
                    top: _shimmerCtrl.value *
                        MediaQuery.of(context).size.width /
                        1.58,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 2,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            AppTheme.jamaicanGreen,
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Scanning state ─────────────────────────────────────────────────────────
  Widget _buildScanningState() {
    return const Padding(
      padding: EdgeInsets.only(top: 40),
      child: Center(
        child: CircularProgressIndicator(color: AppTheme.jamaicanGreen),
      ),
    );
  }

  // ── Error state ────────────────────────────────────────────────────────────
  Widget _buildErrorState() {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.errorRed.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.errorRed.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_outlined,
                  color: AppTheme.errorRed, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _scanError!,
                  style:
                      GoogleFonts.inter(color: AppTheme.errorRed, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(() => _scanError = null),
            child: Text('Fill in manually',
                style: GoogleFonts.inter(color: Colors.white)),
          ),
        ],
      ),
    ).animate().fadeIn();
  }

  // ── Doc type selector ──────────────────────────────────────────────────────
  Widget _buildDocTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelText('DOCUMENT TYPE'),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: DocumentType.values.map((t) {
              final selected = t == _docType;
              return GestureDetector(
                onTap: () => setState(() => _docType = t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.jamaicanGreen.withOpacity(0.15)
                        : AppTheme.cardDarkGrey,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? AppTheme.jamaicanGreen
                          : Colors.white.withOpacity(0.08),
                    ),
                  ),
                  child: Text(
                    t.displayName,
                    style: GoogleFonts.inter(
                      color:
                          selected ? AppTheme.jamaicanGreen : AppTheme.textGrey,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ── Section header ─────────────────────────────────────────────────────────
  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.jamaicanGreen, size: 16),
        const SizedBox(width: 8),
        Text(title, style: _labelStyle()),
      ],
    );
  }

  // ── Text field ─────────────────────────────────────────────────────────────
  Widget _field(TextEditingController c, String label,
      {TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.inter(color: AppTheme.textGrey, fontSize: 12),
          filled: true,
          fillColor: AppTheme.cardDarkGrey,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.06)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                const BorderSide(color: AppTheme.jamaicanGreen, width: 1.5),
          ),
        ),
      ),
    );
  }

  // ── Row wrapper ────────────────────────────────────────────────────────────
  Widget _row(Widget a, Widget b) {
    return Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
  }

  // ── Date tile ──────────────────────────────────────────────────────────────
  Widget _dateTile(String label, DateTime? date, String which) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _pickDate(which),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppTheme.cardDarkGrey,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.06)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: GoogleFonts.inter(
                          color: AppTheme.textGrey, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    date == null
                        ? 'Tap to set'
                        : DateFormat('MMM d, yyyy').format(date),
                    style: GoogleFonts.inter(
                      color: date == null
                          ? AppTheme.textGrey.withOpacity(0.5)
                          : Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              Icon(Icons.calendar_today_outlined,
                  color: AppTheme.textGrey, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _labelText(String t) => Text(t, style: _labelStyle());

  TextStyle _labelStyle() => GoogleFonts.inter(
        color: AppTheme.textGrey,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
      );
}

// ══════════════════════════════════════════════════════════════════════════════
// Reusable sub-widgets
// ══════════════════════════════════════════════════════════════════════════════

class _BigActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool outlined;
  final VoidCallback onTap;

  const _BigActionButton({
    required this.icon,
    required this.label,
    required this.color,
    this.outlined = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: outlined
          ? OutlinedButton.icon(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Colors.white.withOpacity(0.2)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              icon: Icon(icon, color: color, size: 20),
              label: Text(label,
                  style: GoogleFonts.inter(
                      color: color, fontWeight: FontWeight.w600, fontSize: 15)),
            )
          : ElevatedButton.icon(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              icon: Icon(icon, size: 20),
              label: Text(label,
                  style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700, fontSize: 15)),
            ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  final bool isSaving;
  final VoidCallback onTap;

  const _SaveButton({required this.isSaving, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: isSaving ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.jamaicanGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : Text('SAVE TO VAULT',
                style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700, letterSpacing: 1.2)),
      ),
    );
  }
}
