import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:encrypt/encrypt.dart' as encrypt;

import 'document_model.dart';

final documentRepositoryProvider = Provider<DocumentRepository>((ref) {
  return DocumentRepository();
});

class DocumentRepository {
  Database? _database;
  final _secureStorage = const FlutterSecureStorage();
  final String _keyStorageKey = 'image_encryption_key';
  encrypt.Key? _encryptionKey;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'vehicle_docs.db');

    return await openDatabase(
      path,
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE documents(
            id TEXT PRIMARY KEY,
            type TEXT,
            title TEXT,
            subtitle TEXT,
            
            personalInfo TEXT,
            vehicleInfo TEXT,
            authorityInfo TEXT,
            metadata TEXT,
            
            documentNumber TEXT,
            expiryDate TEXT,
            issueDate TEXT,
            dateOfBirth TEXT,
            
            localFilePath TEXT,
            imagePath TEXT,
            isEncrypted INTEGER,
            isArchived INTEGER DEFAULT 0,
            primaryColor INTEGER,
            imageRotation INTEGER
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE documents ADD COLUMN dateOfBirth TEXT;');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE documents ADD COLUMN personalInfo TEXT;');
          await db.execute('ALTER TABLE documents ADD COLUMN vehicleInfo TEXT;');
          await db.execute('ALTER TABLE documents ADD COLUMN authorityInfo TEXT;');
          await db.execute('ALTER TABLE documents ADD COLUMN metadata TEXT;');
        }
        // skipping 4 which was user_profiles
        if (oldVersion < 5) {
          await db.execute('ALTER TABLE documents ADD COLUMN imageRotation INTEGER DEFAULT 0;');
        }
        if (oldVersion < 6) {
          await db.execute('ALTER TABLE documents ADD COLUMN isArchived INTEGER DEFAULT 0;');
        }
      },
    );
  }

  Future<encrypt.Key> _getEncryptionKey() async {
    if (_encryptionKey != null) return _encryptionKey!;

    String? keyString = await _secureStorage.read(key: _keyStorageKey);
    if (keyString == null) {
      final key = encrypt.Key.fromSecureRandom(32);
      await _secureStorage.write(key: _keyStorageKey, value: key.base64);
      _encryptionKey = key;
    } else {
      _encryptionKey = encrypt.Key.fromBase64(keyString);
    }
    return _encryptionKey!;
  }

  Future<String> saveSecureImage(File originalImage) async {
    final key = await _getEncryptionKey();
    final iv = encrypt.IV.fromSecureRandom(16);
    final encrypter = encrypt.Encrypter(encrypt.AES(key));

    final bytes = await originalImage.readAsBytes();
    final encrypted = encrypter.encryptBytes(bytes, iv: iv);

    final appDir = await getApplicationDocumentsDirectory();
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.aes';
    final savedImage = File(join(appDir.path, fileName));

    // Store IV bytes + Encrypted bytes
    final combined = Uint8List(iv.bytes.length + encrypted.bytes.length);
    combined.setAll(0, iv.bytes);
    combined.setAll(iv.bytes.length, encrypted.bytes);

    await savedImage.writeAsBytes(combined);
    return savedImage.path;
  }

  Future<Uint8List> getSecureImage(String encryptedFilePath) async {
    final file = File(encryptedFilePath);
    if (!await file.exists()) {
      throw Exception("Encrypted file not found");
    }

    final combined = await file.readAsBytes();
    final ivBytes = combined.sublist(0, 16);
    final encryptedBytes = combined.sublist(16);

    final key = await _getEncryptionKey();
    final iv = encrypt.IV(ivBytes);
    final encrypter = encrypt.Encrypter(encrypt.AES(key));

    final decrypted = encrypter.decryptBytes(
      encrypt.Encrypted(encryptedBytes),
      iv: iv,
    );

    return Uint8List.fromList(decrypted);
  }

  Future<void> saveDocumentMetadata(VehicleDocument document) async {
    final db = await database;
    await db.insert(
      'documents',
      document.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<VehicleDocument>> getAllDocuments() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('documents');
    return List.generate(maps.length, (i) {
      return VehicleDocument.fromMap(maps[i]);
    });
  }

  Future<void> deleteDocument(String id) async {
    final db = await database;

    final List<Map<String, dynamic>> maps = await db.query(
      'documents',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      final doc = VehicleDocument.fromMap(maps.first);
      if (doc.imagePath != null) {
        final file = File(doc.imagePath!);
        if (await file.exists()) {
          await file.delete();
        }
      }
    }

    await db.delete(
      'documents',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> wipeAllData() async {
    final db = await database;
    
    // 1. Delete all encrypted image files
    final List<Map<String, dynamic>> maps = await db.query('documents');
    for (final map in maps) {
      if (map['imagePath'] != null) {
        final file = File(map['imagePath'] as String);
        if (await file.exists()) {
          await file.delete();
        }
      }
      if (map['localFilePath'] != null) {
        final file = File(map['localFilePath'] as String);
        if (await file.exists()) {
          await file.delete();
        }
      }
    }

    // 2. Drop all records
    await db.delete('documents');

    // 3. Clear the secure storage (encryption keys)
    await _secureStorage.deleteAll();
    _encryptionKey = null;
  }
}
