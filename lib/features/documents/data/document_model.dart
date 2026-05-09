import 'dart:convert';
import 'package:flutter/material.dart';

enum DocumentType {
  driversLicense,
  registration,
  fitness,
  insurance,
  trn,
  passport,
}

extension DocumentTypeLabel on DocumentType {
  String get displayName {
    switch (this) {
      case DocumentType.driversLicense:
        return "Driver's License";
      case DocumentType.registration:
        return 'Registration';
      case DocumentType.fitness:
        return 'Fitness Certificate';
      case DocumentType.insurance:
        return 'Insurance';
      case DocumentType.trn:
        return 'TRN';
      case DocumentType.passport:
        return 'Passport';
    }
  }
}

class PersonalInfo {
  final String? name; // Can be optional if not explicitly provided
  final String? address;
  final String? trn;
  final DateTime? dateOfBirth;
  final String? sex;

  const PersonalInfo({
    this.name,
    this.address,
    this.trn,
    this.dateOfBirth,
    this.sex,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'address': address,
        'trn': trn,
        'dateOfBirth': dateOfBirth?.toIso8601String(),
        'sex': sex,
      };

  factory PersonalInfo.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const PersonalInfo();
    return PersonalInfo(
      name: map['name'],
      address: map['address'],
      trn: map['trn'],
      dateOfBirth: map['dateOfBirth'] != null
          ? DateTime.tryParse(map['dateOfBirth'])
          : null,
      sex: map['sex'],
    );
  }
}

class VehicleInfo {
  final String? plateNumber;
  final String? make;
  final String? model; // or modelMfgType
  final String? year;
  final String? color;
  final String? bodyType;
  final int? seating;
  final String? chassisNumber;
  final String? engineNumber;
  final String? ccRating; // or power
  final String? fuelType;
  final String? unladenWeight;
  final String? ladenWeight;

  const VehicleInfo({
    this.plateNumber,
    this.make,
    this.model,
    this.year,
    this.color,
    this.bodyType,
    this.seating,
    this.chassisNumber,
    this.engineNumber,
    this.ccRating,
    this.fuelType,
    this.unladenWeight,
    this.ladenWeight,
  });

  Map<String, dynamic> toMap() => {
        'plateNumber': plateNumber,
        'make': make,
        'model': model,
        'year': year,
        'color': color,
        'bodyType': bodyType,
        'seating': seating,
        'chassisNumber': chassisNumber,
        'engineNumber': engineNumber,
        'ccRating': ccRating,
        'fuelType': fuelType,
        'unladenWeight': unladenWeight,
        'ladenWeight': ladenWeight,
      };

  factory VehicleInfo.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const VehicleInfo();
    return VehicleInfo(
      plateNumber: map['plateNumber'],
      make: map['make'],
      model: map['model'],
      year: map['year']?.toString(), // Handle if stored as int originally
      color: map['color'],
      bodyType: map['bodyType'],
      seating: map['seating'] is int
          ? map['seating']
          : int.tryParse(map['seating']?.toString() ?? ''),
      chassisNumber: map['chassisNumber'],
      engineNumber: map['engineNumber'],
      ccRating: map['ccRating']?.toString(),
      fuelType: map['fuelType'],
      unladenWeight: map['unladenWeight']?.toString(),
      ladenWeight: map['ladenWeight']?.toString(),
    );
  }
}

class DocumentAuthorityInfo {
  final String?
      documentNumber; // Control number, Certificate no, Licence number, etc
  final DateTime? issueDate;
  final DateTime? expiryDate;
  final String? issuerLocation; // Collectorate, Island Traffic Authority Branch
  final String? feePaid; // e.g. $25 or $5000

  const DocumentAuthorityInfo({
    this.documentNumber,
    this.issueDate,
    this.expiryDate,
    this.issuerLocation,
    this.feePaid,
  });

  Map<String, dynamic> toMap() => {
        'documentNumber': documentNumber,
        'issueDate': issueDate?.toIso8601String(),
        'expiryDate': expiryDate?.toIso8601String(),
        'issuerLocation': issuerLocation,
        'feePaid': feePaid,
      };

  factory DocumentAuthorityInfo.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const DocumentAuthorityInfo();
    return DocumentAuthorityInfo(
      documentNumber: map['documentNumber'],
      issueDate:
          map['issueDate'] != null ? DateTime.tryParse(map['issueDate']) : null,
      expiryDate: map['expiryDate'] != null
          ? DateTime.tryParse(map['expiryDate'])
          : null,
      issuerLocation: map['issuerLocation'],
      feePaid: map['feePaid'],
    );
  }
}

class DocumentAuditLog {
  final String id;
  final DateTime timestamp;
  final String action;
  final String? details;

  const DocumentAuditLog({
    required this.id,
    required this.timestamp,
    required this.action,
    this.details,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'action': action,
        'details': details,
      };

  factory DocumentAuditLog.fromMap(Map<String, dynamic> map) {
    return DocumentAuditLog(
      id: map['id'],
      timestamp: DateTime.parse(map['timestamp']),
      action: map['action'],
      details: map['details'],
    );
  }
}

class VehicleDocument {
  final String id;
  final DocumentType type;

  // High-level quick access for generic lists (like the vault UI list)
  final String title;
  final String subtitle;

  // Grouped Shared Entities
  final PersonalInfo? personalInfo;
  final VehicleInfo? vehicleInfo;
  final DocumentAuthorityInfo authorityInfo;

  // For highly specific fields
  final Map<String, dynamic> metadata;

  final String? localFilePath;
  final String? imagePath;
  final bool isEncrypted;
  final bool isArchived;
  final Color primaryColor;
  final int imageRotation;

  bool get isExpired =>
      authorityInfo.expiryDate != null &&
      DateTime.now().isAfter(authorityInfo.expiryDate!);
  bool get isExpiringSoon =>
      !isExpired &&
      authorityInfo.expiryDate != null &&
      authorityInfo.expiryDate!.difference(DateTime.now()).inDays <= 30;

  List<DocumentAuditLog> get auditLogs {
    if (metadata.containsKey('auditLogs')) {
      final logsList = metadata['auditLogs'] as List<dynamic>;
      return logsList
          .map((item) => DocumentAuditLog.fromMap(item as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp)); // Newest first
    }
    return [];
  }

  VehicleDocument addAuditLog({
    required String action,
    String? details,
  }) {
    final newLog = DocumentAuditLog(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      timestamp: DateTime.now(),
      action: action,
      details: details,
    );

    final updatedMetadata = Map<String, dynamic>.from(metadata);
    final currentLogs = auditLogs.map((log) => log.toMap()).toList();
    currentLogs.add(newLog.toMap());
    updatedMetadata['auditLogs'] = currentLogs;

    return VehicleDocument(
      id: id,
      type: type,
      title: title,
      subtitle: subtitle,
      personalInfo: personalInfo,
      vehicleInfo: vehicleInfo,
      authorityInfo: authorityInfo,
      metadata: updatedMetadata,
      localFilePath: localFilePath,
      imagePath: imagePath,
      isEncrypted: isEncrypted,
      isArchived: isArchived,
      primaryColor: primaryColor,
      imageRotation: imageRotation,
    );
  }

  const VehicleDocument({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    this.personalInfo,
    this.vehicleInfo,
    this.authorityInfo = const DocumentAuthorityInfo(),
    this.metadata = const {},
    this.localFilePath,
    this.imagePath,
    this.isEncrypted = false,
    this.isArchived = false,
    this.primaryColor = Colors.grey,
    this.imageRotation = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.toString().split('.').last, // Store as string
      'title': title,
      'subtitle': subtitle,
      'personalInfo':
          personalInfo != null ? jsonEncode(personalInfo!.toMap()) : null,
      'vehicleInfo':
          vehicleInfo != null ? jsonEncode(vehicleInfo!.toMap()) : null,
      'authorityInfo': jsonEncode(authorityInfo.toMap()),
      'metadata': jsonEncode(metadata),

      // Legacy fields preserved in DB map to avoid strict backwards-compatibility crashes.
      'documentNumber': authorityInfo.documentNumber,
      'expiryDate': authorityInfo.expiryDate?.toIso8601String(),
      'issueDate': authorityInfo.issueDate?.toIso8601String(),
      'dateOfBirth': personalInfo?.dateOfBirth?.toIso8601String(),

      'localFilePath': localFilePath,
      'imagePath': imagePath,
      'isEncrypted': isEncrypted ? 1 : 0, // SQLite doesn't have boolean
      'isArchived': isArchived ? 1 : 0,
      'primaryColor': primaryColor.value,
      'imageRotation': imageRotation,
    };
  }

  factory VehicleDocument.fromMap(Map<String, dynamic> map) {
    // Helper function to decode JSON string to Map safely
    Map<String, dynamic>? decodeJson(String? source) {
      if (source == null || source.isEmpty) return null;
      try {
        return jsonDecode(source) as Map<String, dynamic>;
      } catch (e) {
        return null;
      }
    }

    // Backwards compatibility handling for old schema
    DocumentAuthorityInfo parsedAuthorityInfo = const DocumentAuthorityInfo();
    if (map['authorityInfo'] != null) {
      parsedAuthorityInfo =
          DocumentAuthorityInfo.fromMap(decodeJson(map['authorityInfo']));
    } else if (map['documentNumber'] != null ||
        map['expiryDate'] != null ||
        map['issueDate'] != null) {
      parsedAuthorityInfo = DocumentAuthorityInfo(
        documentNumber: map['documentNumber'],
        expiryDate: map['expiryDate'] != null
            ? DateTime.tryParse(map['expiryDate'])
            : null,
        issueDate: map['issueDate'] != null
            ? DateTime.tryParse(map['issueDate'])
            : null,
      );
    }

    PersonalInfo? parsedPersonalInfo;
    if (map['personalInfo'] != null) {
      parsedPersonalInfo =
          PersonalInfo.fromMap(decodeJson(map['personalInfo']));
    } else if (map['dateOfBirth'] != null) {
      parsedPersonalInfo = PersonalInfo(
          dateOfBirth: map['dateOfBirth'] != null
              ? DateTime.tryParse(map['dateOfBirth'])
              : null);
    }

    return VehicleDocument(
      id: map['id'],
      type: DocumentType.values.firstWhere(
          (e) => e.toString().split('.').last == map['type'],
          orElse: () => DocumentType.driversLicense),
      title: map['title'] ?? '',
      subtitle: map['subtitle'] ?? '',
      personalInfo: parsedPersonalInfo,
      vehicleInfo: map['vehicleInfo'] != null
          ? VehicleInfo.fromMap(decodeJson(map['vehicleInfo']))
          : null,
      authorityInfo: parsedAuthorityInfo,
      metadata:
          map['metadata'] != null ? decodeJson(map['metadata']) ?? {} : {},
      localFilePath: map['localFilePath'],
      imagePath: map['imagePath'],
      isEncrypted: map['isEncrypted'] == 1,
      isArchived: map['isArchived'] == 1,
      primaryColor: map['primaryColor'] != null
          ? Color(map['primaryColor'])
          : Colors.grey,
      imageRotation: map['imageRotation'] ?? 0,
    );
  }
}
