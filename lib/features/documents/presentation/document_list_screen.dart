import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/document_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/document_card.dart';
import 'document_detail_screen.dart';
import 'document_provider.dart';
import '../../../core/services/local_auth_service.dart';
import '../../settings/presentation/settings_provider.dart';
import '../../scanner/presentation/add_document_screen.dart';

class DigitalVaultScreen extends ConsumerWidget {
  final String? filter; // 'vehicle', 'identity', 'insurance'
  final bool isArchiveView;
  const DigitalVaultScreen({super.key, this.filter, this.isArchiveView = false});

  bool _isVehicleDoc(DocumentType type) =>
      type == DocumentType.registration ||
      type == DocumentType.fitness ||
      type == DocumentType.insurance ||
      type == DocumentType.driversLicense;

  bool _isIdentityDoc(DocumentType type) =>
      type == DocumentType.passport ||
      type == DocumentType.trn ||
      type == DocumentType.driversLicense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allDocuments = ref.watch(documentListProvider);

    List<VehicleDocument> getDisplayedDocuments() {
      // Filter out archived or active docs based on view
      final baseDocs =
          allDocuments.where((d) => d.isArchived == isArchiveView).toList();

      if (filter == null) return baseDocs;

      switch (filter) {
        case 'vehicle':
          return baseDocs.where((d) => _isVehicleDoc(d.type)).toList();
        case 'identity':
          return baseDocs.where((d) => _isIdentityDoc(d.type)).toList();
        case 'insurance':
          return baseDocs.where((d) => d.type == DocumentType.insurance).toList();
        default:
          return baseDocs;
      }
    }

    final displayedDocuments = getDisplayedDocuments();
    return Scaffold(
      backgroundColor: AppTheme.backgroundBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              // App Bar Area
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                        },
                        child: Row(
                          children: [
                            if (Navigator.canPop(context))
                              const Icon(Icons.arrow_back_ios,
                                  color: AppTheme.textGrey, size: 12),
                            Text(
                              isArchiveView ? 'ARCHIVE' : 'DIGITAL VAULT',
                              style: GoogleFonts.inter(
                                color: AppTheme.textGrey,
                                fontSize: 12,
                                letterSpacing: 2.0,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getTitle(filter),
                        style: GoogleFonts.inter(
                          color: AppTheme.textWhite,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.cardDarkGrey,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.1),
                      ),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.settings_outlined),
                      color: Colors.white,
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),

              // Document List
              Expanded(
                child: ListView.builder(
                        itemCount: displayedDocuments.length,
                        itemBuilder: (context, index) {
                          final doc = displayedDocuments[index];
                          return Dismissible(
                            key: Key(doc.id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (direction) async {
                              final authService = ref.read(localAuthServiceProvider);
                              final authenticated = await authService.authenticate(isBiometricEnabled: ref.read(settingsProvider).isBiometricEnabled);
                              if (!authenticated) {
                                return false;
                              }
                              if (!context.mounted) return false;
                              return await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      backgroundColor: AppTheme.cardDarkGrey,
                                      title: Text('Delete Document',
                                          style: GoogleFonts.inter(
                                              color: Colors.white)),
                                      content: Text(
                                          'Are you sure you want to delete this document?',
                                          style: GoogleFonts.inter(
                                              color: Colors.white70)),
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
                            },
                            onDismissed: (direction) async {
                              await ref.read(documentListProvider.notifier).deleteDocument(doc.id);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Document deleted'),
                                    backgroundColor: AppTheme.jamaicanGreen,
                                  ),
                                );
                              }
                            },
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20.0),
                              color: AppTheme.errorRed,
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              child:
                                  const Icon(Icons.delete, color: Colors.white),
                            ),
                            child: Hero(
                              tag: 'doc_${doc.id}',
                              child: DocumentCard(
                                document: doc,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          DocumentDetailScreen(document: doc),
                                    ),
                                  );
                                },
                              ),
                            ),
                          )
                              .animate()
                              .fadeIn(duration: 400.ms, delay: (100 * index).ms)
                              .slideY(begin: 0.1, end: 0);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddDocumentScreen()),
          );
        },
        backgroundColor: AppTheme.textWhite,
        foregroundColor: Colors.black,
        child: const Icon(Icons.add),
      ),
    );
  }

  String _getTitle(String? currentFilter) {
    if (currentFilter == null) return 'My Documents';
    switch (currentFilter) {
      case 'vehicle':
        return 'My Vehicle';
      case 'identity':
        return 'My Identity';
      default:
        return 'My Documents';
    }
  }
}
