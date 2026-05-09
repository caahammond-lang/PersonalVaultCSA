import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/document_model.dart';
import '../../../core/theme/app_theme.dart';
import '../data/document_repository.dart';
import 'document_provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class PresentationScreen extends ConsumerStatefulWidget {
  const PresentationScreen({super.key});

  @override
  ConsumerState<PresentationScreen> createState() => _PresentationScreenState();
}

class _PresentationScreenState extends ConsumerState<PresentationScreen> {
  List<VehicleDocument> vehicleDocuments = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    // Force Landscape Mode for Presentation
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeRight,
      DeviceOrientation.landscapeLeft,
    ]);
    // Hide Status Bar and Navigation Bar for a cleaner view
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _loadVehicleDocuments();
  }

  @override
  void dispose() {
    // Revert Orientation on Exit
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    // Restore UI Overlays
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _loadVehicleDocuments() {
    final docs = ref.read(documentListProvider);
    if (mounted) {
      setState(() {
        // Filter exactly like DigitalVaultScreen 'vehicle' filter
        vehicleDocuments = docs
            .where((d) =>
                !d.isArchived &&
                (d.type == DocumentType.registration ||
                d.type == DocumentType.fitness ||
                d.type == DocumentType.insurance ||
                d.type == DocumentType.driversLicense))
            .toList();
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // Pure black for immersive viewing
      body: SafeArea(
        child: Stack(
          // Using Stack instead of Column so the image takes full screen
          children: [
            // Document Image Carousel
            if (isLoading)
              const Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.jamaicanGreen))
            else if (vehicleDocuments.isEmpty)
              Center(
                child: Text(
                  'No Vehicle Documents Found.',
                  style: GoogleFonts.inter(color: AppTheme.textGrey),
                ),
              )
            else
              PageView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: vehicleDocuments.length,
                itemBuilder: (context, index) {
                  final doc = vehicleDocuments[index];

                  // Handle missing image gracefully
                  if (doc.imagePath == null || doc.imagePath!.isEmpty) {
                    return Center(
                      child: Text(
                        'Image unavailable for ${doc.type.displayName}',
                        style: GoogleFonts.inter(color: AppTheme.textGrey),
                      ),
                    );
                  }

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Full-screen Image FutureBuilder
                      // Full-screen Image FutureBuilder
                      FutureBuilder<Uint8List>(
                        future: ref.read(documentRepositoryProvider).getSecureImage(doc.imagePath!),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                                child: CircularProgressIndicator(
                                    color: AppTheme.jamaicanGreen));
                          } else if (snapshot.hasError) {
                            print(
                                'PresentationScreen: getSecureImage failed: ${snapshot.error}');
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.broken_image,
                                      color: Colors.red, size: 64),
                                  const SizedBox(height: 16),
                                  Text('Failed to decrypt image.',
                                      style:
                                          GoogleFonts.inter(color: Colors.red)),
                                ],
                              ),
                            );
                          } else if (snapshot.hasData) {
                            final bytes = snapshot.data!;
                            bool isPdf = false;
                            if (bytes.length > 4 &&
                                bytes[0] == 37 &&
                                bytes[1] == 80 &&
                                bytes[2] == 68 &&
                                bytes[3] == 70) {
                              isPdf = true;
                            }
                            if (isPdf) {
                              return SfPdfViewer.memory(
                                bytes,
                                canShowScrollHead: false,
                                canShowScrollStatus: false,
                              ).animate().fadeIn(duration: 400.ms);
                            }
                            return InteractiveViewer(
                              minScale: 1.0,
                              maxScale: 4.0,
                              child: Image.memory(
                                bytes,
                                fit: BoxFit.contain,
                              ).animate().fadeIn(duration: 400.ms),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                      // Bottom Label Overlay
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 12.0, horizontal: 24.0),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withOpacity(0.9),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Text(
                            doc.type.displayName,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),

            // Overlaid Navigation Header
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 24.0, vertical: 16.0),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 8.0),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(20),
                          border:
                              Border.all(color: Colors.white.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.close,
                                color: Colors.white, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'Close',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.shield,
                            color: AppTheme.jamaicanGreen, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'VERIFIED VAULT',
                          style: GoogleFonts.inter(
                            color: AppTheme.jamaicanGreen,
                            fontSize: 14,
                            letterSpacing: 2.0,
                            fontWeight: FontWeight.w800,
                          ),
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
    );
  }
}
