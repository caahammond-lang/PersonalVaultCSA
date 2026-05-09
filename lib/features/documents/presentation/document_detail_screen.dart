import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/document_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/document_card.dart';
import '../data/document_repository.dart';
import 'document_provider.dart';
import '../../../core/services/local_auth_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'document_viewer_screen.dart';

class DocumentDetailScreen extends ConsumerStatefulWidget {
  final VehicleDocument document;

  const DocumentDetailScreen({
    super.key,
    required this.document,
  });

  @override
  ConsumerState<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends ConsumerState<DocumentDetailScreen> {
  late VehicleDocument document;

  @override
  void initState() {
    super.initState();
    document = widget.document;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          color: Colors.white,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'DOCUMENT DETAILS',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.0,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Hero Card
            Hero(
              tag: 'doc_${document.id}',
              child: DocumentCard(
                document: document,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DocumentViewerScreen(document: document),
                    ),
                  );
                },
                onRotate: () async {
                  int newRotation = (document.imageRotation + 1) % 4;
                  VehicleDocument updatedDoc = VehicleDocument(
                    id: document.id,
                    type: document.type,
                    title: document.title,
                    subtitle: document.subtitle,
                    personalInfo: document.personalInfo,
                    vehicleInfo: document.vehicleInfo,
                    authorityInfo: document.authorityInfo,
                    metadata: document.metadata,
                    localFilePath: document.localFilePath,
                    imagePath: document.imagePath,
                    isEncrypted: document.isEncrypted,
                    primaryColor: document.primaryColor,
                    imageRotation: newRotation,
                  );

                  await ref.read(documentListProvider.notifier).addDocument(updatedDoc);
                  if (mounted) {
                    setState(() {
                      document = updatedDoc;
                    });
                  }
                },
              ),
            ),
            const SizedBox(height: 32),

            // Render specific sections based on available data
            ..._buildDataSections(),

            const SizedBox(height: 16),

            // Actions Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 1.5,
              children: [
                _ActionCard(
                  icon: Icons.share_outlined,
                  label: 'Share',
                  onTap: () async {
                    final targetPath =
                        document.localFilePath ?? document.imagePath;
                    if (targetPath != null) {
                      try {
                        final decryptedBytes =
                            await ref.read(documentRepositoryProvider).getSecureImage(targetPath);
                        final tempDir = await getTemporaryDirectory();
                        final isPdf = document.localFilePath != null;
                        final extension = isPdf ? '.pdf' : '.jpg';
                        final tempFile = File(path.join(tempDir.path,
                            'shared_doc_${DateTime.now().millisecondsSinceEpoch}$extension'));
                        await tempFile.writeAsBytes(decryptedBytes);

                        await Share.shareXFiles(
                          [XFile(tempFile.path)],
                          text:
                              'Sharing ${document.type.displayName} - ${document.title}',
                        );
                      } catch (e) {
                        debugPrint('Share Error: $e');
                        await Share.share(
                          'Sharing ${document.type.displayName} - ${document.title}',
                        );
                      }
                    } else {
                      // Fallback if no image path is available
                      await Share.share(
                        'Sharing ${document.type.displayName} - ${document.title}',
                      );
                    }
                  },
                ),
                _ActionCard(
                  icon: Icons.autorenew_outlined,
                  label: 'Renew',
                  onTap: () async {
                    if (document.type == DocumentType.registration ||
                        document.type == DocumentType.fitness ||
                        document.type == DocumentType.driversLicense) {
                      final url = Uri.parse('https://www.jamaicatax.gov.jm/');
                      if (await launchUrl(url,
                          mode: LaunchMode.externalApplication)) {
                        _recordAuditLog('Renewal Portal Opened');
                      } else {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Could not open the renewal portal')),
                          );
                        }
                      }
                    } else if (document.type == DocumentType.passport) {
                      final url = Uri.parse(
                          'https://www.pica.gov.jm/passport/adult-passport-renewal');
                      if (await launchUrl(url,
                          mode: LaunchMode.externalApplication)) {
                        _recordAuditLog('PICA Passport Renewal Opened');
                      } else {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Could not open the PICA portal')),
                          );
                        }
                      }
                    } else {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Please contact your provider to renew your ${document.type.displayName}'),
                            backgroundColor: AppTheme.cardDarkGrey,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                ),
                _ActionCard(
                  icon: Icons.history_outlined,
                  label: 'History',
                  onTap: () {
                    _showAuditHistory(context);
                  },
                ),
                _ActionCard(
                  icon: Icons.delete_outline,
                  label: 'Delete',
                  color: AppTheme.errorRed,
                  onTap: () async {
                    final authService = ref.read(localAuthServiceProvider);
                    final authenticated = await authService.authenticate();
                    if (!authenticated) return;

                    if (!context.mounted) return;
                    final confirm = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            backgroundColor: AppTheme.cardDarkGrey,
                            title: Text('Delete Document',
                                style: GoogleFonts.inter(color: Colors.white)),
                            content: Text(
                                'Are you sure you want to delete this document?',
                                style:
                                    GoogleFonts.inter(color: Colors.white70)),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(false),
                                child: Text('Cancel',
                                    style: GoogleFonts.inter(
                                        color: AppTheme.textGrey)),
                              ),
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(true),
                                child: Text('Delete',
                                    style: GoogleFonts.inter(
                                        color: AppTheme.errorRed,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ) ??
                        false;

                    if (confirm) {
                      await ref.read(documentListProvider.notifier).deleteDocument(document.id);
                      if (context.mounted) {
                        Navigator.of(context).pop(); // Go back to vault
                      }
                    }
                  },
                ),
              ],
            ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1, end: 0),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDataSections() {
    List<Widget> sections = [];
    final dateFormatter = DateFormat('MMM dd, yyyy');

    // Personal Info Section
    if (document.personalInfo != null) {
      final p = document.personalInfo!;
      sections.add(_buildSectionCard('PERSONAL INFORMATION', [
        if (p.name != null) _buildDetailRow('Name', p.name!),
        if (p.trn != null) _buildDetailRow('TRN', p.trn!),
        if (p.address != null) _buildDetailRow('Address', p.address!),
        if (p.dateOfBirth != null)
          _buildDetailRow(
              'Date of Birth', dateFormatter.format(p.dateOfBirth!)),
        if (p.sex != null) _buildDetailRow('Sex', p.sex!),
      ]));
    }

    // Vehicle Info Section
    if (document.vehicleInfo != null) {
      final v = document.vehicleInfo!;
      sections.add(_buildSectionCard('VEHICLE INFORMATION', [
        if (v.plateNumber != null) _buildDetailRow('Plate No.', v.plateNumber!),
        if (v.make != null) _buildDetailRow('Make', v.make!),
        if (v.model != null) _buildDetailRow('Model', v.model!),
        if (v.year != null) _buildDetailRow('Year', v.year!),
        if (v.color != null) _buildDetailRow('Color', v.color!),
        if (v.bodyType != null) _buildDetailRow('Body Type', v.bodyType!),
        if (v.chassisNumber != null)
          _buildDetailRow('Chassis No.', v.chassisNumber!),
        if (v.engineNumber != null)
          _buildDetailRow('Engine No.', v.engineNumber!),
        if (v.ccRating != null) _buildDetailRow('CC Rating', v.ccRating!),
        if (v.fuelType != null) _buildDetailRow('Fuel', v.fuelType!),
      ]));
    }

    // Authority Info Section
    final a = document.authorityInfo;
    sections.add(_buildSectionCard('AUTHORITY CONFIRMATION', [
      if (a.documentNumber != null)
        _buildDetailRow('Document No.', a.documentNumber!),
      if (a.issueDate != null)
        _buildDetailRow('Issue Date', dateFormatter.format(a.issueDate!)),
      if (a.expiryDate != null)
        _buildDetailRow('Expiry Date', dateFormatter.format(a.expiryDate!)),
      if (a.issuerLocation != null)
        _buildDetailRow('Issuer Location', a.issuerLocation!),
      if (a.feePaid != null) _buildDetailRow('Fee Paid', a.feePaid!),
    ]));

    return sections;
  }

  void _recordAuditLog(String action) async {
    final updatedDoc = document.addAuditLog(action: action);
    await ref.read(documentListProvider.notifier).addDocument(updatedDoc);
    if (mounted) {
      setState(() {
        document = updatedDoc;
      });
    }
  }

  void _showAuditHistory(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.backgroundBlack,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final logs = document.auditLogs;
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          minChildSize: 0.3,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Document History',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      )
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Timeline of events and renewals',
                    style: GoogleFonts.inter(
                      color: AppTheme.textGrey,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (logs.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Text(
                          'No history recorded yet.',
                          style: GoogleFonts.inter(color: AppTheme.textGrey),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: logs.length,
                        itemBuilder: (context, index) {
                          final log = logs[index];
                          final formattedTime =
                              DateFormat('MMM dd, yyyy • h:mm a')
                                  .format(log.timestamp);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.cardDarkGrey,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.jamaicanGreen.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.timeline,
                                    color: AppTheme.jamaicanGreen,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        log.action,
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        formattedTime,
                                        style: GoogleFonts.inter(
                                          color: AppTheme.textGrey,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                              .animate()
                              .fadeIn(delay: (50 * index).ms)
                              .slideX(begin: 0.1, end: 0);
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSectionCard(String title, List<Widget> items) {
    if (items.isEmpty) return const SizedBox.shrink();

    // Add dividers between items
    List<Widget> separatedItems = [];
    for (int i = 0; i < items.length; i++) {
      separatedItems.add(items[i]);
      if (i != items.length - 1) {
        separatedItems.add(const Divider(color: Colors.white10, height: 16));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            title,
            style: GoogleFonts.inter(
              color: AppTheme.jamaicanGreen,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 24),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.cardDarkGrey,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: separatedItems,
          ),
        ),
      ],
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: GoogleFonts.inter(
                color: AppTheme.textGrey,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _ActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardDarkGrey,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withOpacity(0.05)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color ?? AppTheme.textWhite, size: 32),
            const SizedBox(height: 12),
            Text(
              label,
              style: GoogleFonts.inter(
                color: color ?? AppTheme.textGrey,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
