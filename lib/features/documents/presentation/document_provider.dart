import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/document_model.dart';
import '../data/document_repository.dart';

final documentListProvider = StateNotifierProvider<DocumentListNotifier, List<VehicleDocument>>((ref) {
  final repository = ref.watch(documentRepositoryProvider);
  return DocumentListNotifier(repository);
});

class DocumentListNotifier extends StateNotifier<List<VehicleDocument>> {
  final DocumentRepository _repository;

  DocumentListNotifier(this._repository) : super([]) {
    loadDocuments();
  }

  Future<void> loadDocuments() async {
    final docs = await _repository.getAllDocuments();
    state = docs;
  }

  Future<void> addDocument(VehicleDocument doc) async {
    await _repository.saveDocumentMetadata(doc);
    await loadDocuments();
  }

  Future<void> deleteDocument(String id) async {
    await _repository.deleteDocument(id);
    await loadDocuments();
  }

  Future<void> archiveDocument(String id) async {
    final docs = await _repository.getAllDocuments();
    final index = docs.indexWhere((d) => d.id == id);
    if (index != -1) {
      final docToArchive = docs[index];
      final archivedDoc = VehicleDocument(
        id: docToArchive.id,
        type: docToArchive.type,
        title: docToArchive.title,
        subtitle: docToArchive.subtitle,
        personalInfo: docToArchive.personalInfo,
        vehicleInfo: docToArchive.vehicleInfo,
        authorityInfo: docToArchive.authorityInfo,
        metadata: docToArchive.metadata,
        localFilePath: docToArchive.localFilePath,
        imagePath: docToArchive.imagePath,
        isEncrypted: docToArchive.isEncrypted,
        isArchived: true, // Set to true
        primaryColor: docToArchive.primaryColor,
        imageRotation: docToArchive.imageRotation,
      ).addAuditLog(action: 'Document Archived');
      
      await _repository.saveDocumentMetadata(archivedDoc);
      await loadDocuments();
    }
  }
}
