import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/documents/data/document_model.dart';
import '../../features/documents/data/document_repository.dart';
import '../theme/app_theme.dart';

class DocumentCard extends ConsumerStatefulWidget {
  final VehicleDocument document;
  final VoidCallback? onTap;
  final VoidCallback? onRotate;

  const DocumentCard({
    super.key,
    required this.document,
    this.onTap,
    this.onRotate,
  });

  @override
  ConsumerState<DocumentCard> createState() => _DocumentCardState();
}

class _DocumentCardState extends ConsumerState<DocumentCard> {
  Uint8List? _decryptedImage;
  bool _isLoadingImage = false;

  @override
  void initState() {
    super.initState();
    _loadSecureImage();
  }

  Future<void> _loadSecureImage() async {
    if (widget.document.isEncrypted && widget.document.imagePath != null) {
      if (mounted) setState(() => _isLoadingImage = true);
      try {
        final bytes = await ref.read(documentRepositoryProvider).getSecureImage(widget.document.imagePath!);
        if (mounted) {
          setState(() {
            _decryptedImage = bytes;
            _isLoadingImage = false;
          });
        }
      } catch (e) {
        debugPrint('Error loading secure image: $e');
        if (mounted) setState(() => _isLoadingImage = false);
      }
    }
  }

  /// Returns a human-readable expiry string:
  /// "Expires in 47 days", "Expired 12 days ago", "Expires today"
  String _expiryCountdown() {
    final expiry = widget.document.authorityInfo.expiryDate;
    if (expiry == null) return 'N/A';
    final now = DateTime.now();
    final diff =
        expiry.difference(DateTime(now.year, now.month, now.day)).inDays;
    if (diff == 0) return 'Expires today';
    if (diff < 0) {
      return 'Expired ${diff.abs()} day${diff.abs() == 1 ? '' : 's'} ago';
    }
    if (diff <= 30) return 'Expires in $diff day${diff == 1 ? '' : 's'}';
    return DateFormat('MMM dd, yyyy').format(expiry);
  }

  @override
  Widget build(BuildContext context) {
    final isExpired = widget.document.isExpired;
    final isExpiringSoon = widget.document.isExpiringSoon;
    final statusColor = isExpired
        ? AppTheme.errorRed
        : (isExpiringSoon ? AppTheme.jamaicanGold : AppTheme.jamaicanGreen);
    final statusText =
        isExpired ? 'EXPIRED' : (isExpiringSoon ? 'EXPIRING SOON' : 'ACTIVE');

    final accentColor = widget.document.primaryColor;
    final docIcon = _getIconForType(widget.document.type);

    bool isPdf = false;
    if (_decryptedImage != null && _decryptedImage!.length > 4) {
      if (_decryptedImage![0] == 37 &&
          _decryptedImage![1] == 80 &&
          _decryptedImage![2] == 68 &&
          _decryptedImage![3] == 70) {
        isPdf = true;
      }
    }

    ImageProvider? bgImage;
    if (!isPdf && _decryptedImage != null) {
      bgImage = MemoryImage(_decryptedImage!);
    } else if (widget.document.imagePath != null &&
        !widget.document.isEncrypted) {
      if (widget.document.imagePath!.startsWith('assets/')) {
        bgImage = AssetImage(widget.document.imagePath!);
      }
    }

    Widget? bgContent;
    if (isPdf) {
      bgContent = Container(
        color: AppTheme.cardDarkGrey,
        child: Center(
          child: Icon(
            Icons.picture_as_pdf,
            size: 80,
            color: Colors.white.withOpacity(0.1),
          ),
        ),
      );
    } else if (bgImage != null) {
      bgContent = RotatedBox(
        quarterTurns: widget.document.imageRotation,
        child: Image(
          image: bgImage,
          fit: BoxFit.cover,
          color: Colors.black.withOpacity(0.75),
          colorBlendMode: BlendMode.darken,
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppTheme.cardDarkGrey,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withOpacity(0.05),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.15),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            if (bgContent != null) Positioned.fill(child: bgContent),
            if (widget.onRotate != null)
              Positioned(
                bottom: 16,
                right: 16,
                child: Material(
                  color: Colors.black.withOpacity(0.5),
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.onRotate,
                    child: const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Icon(
                        Icons.rotate_right_outlined,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(20),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Left Accent Stripe ──────────────────────────────────
                      Container(
                        width: 5,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              accentColor,
                              accentColor.withOpacity(0.4),
                            ],
                          ),
                        ),
                      ),

                      // ── Card Content ────────────────────────────────────────
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header row: status badge + icon
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Status pill
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: statusColor.withOpacity(0.35)),
                                    ),
                                    child: Text(
                                      statusText,
                                      style: GoogleFonts.inter(
                                        color: statusColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ),

                                  // ── Enlarged Icon with circular backdrop ────
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: accentColor.withOpacity(0.12),
                                      border: Border.all(
                                        color: accentColor.withOpacity(0.3),
                                        width: 1,
                                      ),
                                    ),
                                    child: Icon(
                                      docIcon,
                                      color: accentColor,
                                      size: 22,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 14),

                              // Document type label
                              Text(
                                widget.document.type.displayName.toUpperCase(),
                                style: GoogleFonts.inter(
                                  color: AppTheme.textGrey,
                                  fontSize: 10,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              // Main title line: insurer for insurance, owner name otherwise
                              Text(
                                widget.document.type == DocumentType.insurance
                                    ? (widget.document.authorityInfo
                                            .issuerLocation ??
                                        widget.document.subtitle)
                                    : widget.document.subtitle,
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              // Cover type badge — insurance only
                              if (widget.document.type ==
                                      DocumentType.insurance &&
                                  widget.document.metadata['coverType'] !=
                                      null) ...[
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: accentColor.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                        color: accentColor.withOpacity(0.3)),
                                  ),
                                  child: Text(
                                    widget.document.metadata['coverType']
                                        .toString()
                                        .toUpperCase(),
                                    style: GoogleFonts.inter(
                                      color: accentColor,
                                      fontSize: 9,
                                      letterSpacing: 1.0,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 14),

                              // Thin divider
                              Container(
                                height: 1,
                                color: Colors.white.withOpacity(0.06),
                              ),

                              const SizedBox(height: 14),

                              // Document number + smart expiry
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Document/Policy number
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.document.type ==
                                                DocumentType.insurance
                                            ? 'POLICY NO.'
                                            : 'DOCUMENT NO.',
                                        style: GoogleFonts.inter(
                                          color: AppTheme.textGrey,
                                          fontSize: 9,
                                          letterSpacing: 1.0,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        widget.document.authorityInfo
                                                .documentNumber ??
                                            'N/A',
                                        style: GoogleFonts.sourceCodePro(
                                          color: Colors.white.withOpacity(0.9),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  // Smart expiry countdown
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'EXPIRY',
                                        style: GoogleFonts.inter(
                                          color: AppTheme.textGrey,
                                          fontSize: 9,
                                          letterSpacing: 1.0,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        _expiryCountdown(),
                                        style: GoogleFonts.inter(
                                          color: isExpired
                                              ? AppTheme.errorRed
                                              : (isExpiringSoon
                                                  ? AppTheme.jamaicanGold
                                                  : Colors.white
                                                      .withOpacity(0.85)),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForType(DocumentType type) {
    switch (type) {
      case DocumentType.driversLicense:
        return Icons.badge_outlined;
      case DocumentType.registration:
        return Icons.directions_car_outlined;
      case DocumentType.fitness:
        return Icons.car_repair_outlined;
      case DocumentType.insurance:
        return Icons.health_and_safety_outlined;
      case DocumentType.trn:
        return Icons.numbers_outlined;
      case DocumentType.passport:
        return Icons.public_outlined;
    }
  }
}
