import 'dart:convert';
import 'dart:io';
import 'package:mime/mime.dart';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../documents/data/document_model.dart';

class AIScannerService {
  static Future<VehicleDocument?> extractDocumentData(File imageFile) async {
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    if (apiKey == null) {
      throw Exception('GEMINI_API_KEY not found in environment');
    }

    final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
        ));

    final prompt = TextPart('''
You are an expert data entry clerk parsing Jamaican driver and vehicle documents.
Analyze the provided image (which could be a Driver's Licence, Motor Vehicle Registration, Certificate of Fitness, TRN card, or Motor Insurance Cover Note).

Extract all visible fields and output them EXACTLY in the following JSON structure. 
Return ONLY valid JSON. If a specific field is not present on the document, omit that key or return null.
Never guess or fabricate numbers.

## CRITICAL JAMAICAN DOCUMENT MAPPING RULES:
- **Vehicle Registration Certificate**:
    - The `authorityInfo.documentNumber` is the large printed number at the top right (e.g., "LA 926241").
    - The `authorityInfo.feePaid` is located under the "FEE PAID" box (e.g., "\$25").
    - The `TRN` is often located above or beside the Owner's Name (e.g. "109136594/0000" where TRN is 109-136-594).

- **Certificate of Fitness**:
    - The `authorityInfo.documentNumber` is the large red red number printed at the top right (e.g. "No. 328693"). 
    - OR use the `Ctrl:` number if present (e.g. "SW00133195").
    - The `authorityInfo.issuerLocation` is under "ISLAND TRAFFIC AUTHORITY" (e.g., "SWALLOWFIELD").
    - Fuel "DSL" = DIESEL. "PETROL" = PETROL.

- **Motor Insurance Certificate**:
    - The `authorityInfo.documentNumber` is the **Policy No** (e.g., "MPC-4894").
    - The `authorityInfo.issuerLocation` is the **Insurance Company name** (e.g., "IronRock Insurance Company Limited").
    - The `authorityInfo.issueDate` is the "Effective date of commencement".
    - The `authorityInfo.expiryDate` is the "Date of Expiry of Insurance".
    - Put the **type of cover** (e.g., "Third Party", "Comprehensive") in `metadata.coverType`.
    - Put the **Certificate No** in `metadata.certificateNo`.

- **Driver's Licence**:
    - The `authorityInfo.documentNumber` is the Licence Number, which is exactly the same as the TRN.
    - Dates are usually YYYY-MM-DD.
    - The "COLLECTORATE" is the `authorityInfo.issuerLocation`.

Dates MUST be formatted as YYYY-MM-DD.

{
  "documentType": "driversLicense | registration | fitness | insurance | trn | passport",
  "documentTitle": "The exact title of the document on the card/paper",
  "personalInfo": {
    "name": "First Middle Last",
    "address": "Full street/parish",
    "trn": "123-456-789",
    "dateOfBirth": "YYYY-MM-DD",
    "sex": "M | F"
  },
  "vehicleInfo": {
    "plateNumber": "e.g. 1234AA or 7621KF",
    "make": "e.g. TOYOTA or ISUZU",
    "model": "e.g. COROLLA or D-MAX",
    "year": "e.g. 2018",
    "color": "e.g. WHITE or GREY",
    "bodyType": "e.g. SEDAN or Pick-Up",
    "chassisNumber": "VIN / CHASSSIS NO.",
    "engineNumber": "ENGINE NO / MOTOR NO.",
    "fuelType": "PETROL | DIESEL",
    "ccRating": "e.g. 1496 or 0"
  },
  "authorityInfo": {
    "documentNumber": "The main control number / ID of the document (LAxxxx, SWxxxx, TRN, or Policy No)",
    "issueDate": "YYYY-MM-DD",
    "expiryDate": "YYYY-MM-DD",
    "issuerLocation": "e.g. SWALLOWFIELD or IronRock Insurance Company Limited",
    "feePaid": "e.g. \$4000"
  },
  "metadata": {
    "coverType": "e.g. Third Party or Comprehensive (insurance only)",
    "certificateNo": "Certificate number (insurance only)"
  }
}
''');

    final mimeType = lookupMimeType(imageFile.path) ?? 'image/jpeg';
    final imagePart = DataPart(mimeType, await imageFile.readAsBytes());

    try {
      final response = await model.generateContent([
        Content.multi([prompt, imagePart])
      ]);

      if (response.text != null) {
        // Strip markdown backticks if Gemini includes them
        String rawJson = response.text!;
        if (rawJson.startsWith('```json')) {
          rawJson = rawJson.replaceFirst('```json\n', '');
          rawJson = rawJson.replaceFirst('```', '');
        } else if (rawJson.startsWith('```')) {
          rawJson = rawJson.replaceFirst('```\n', '');
          rawJson = rawJson.replaceFirst('```', '');
        }

        final Map<String, dynamic> data = jsonDecode(rawJson.trim());

        // Map documentType string to enum
        DocumentType type = DocumentType.driversLicense; // Default
        final typeStr = data['documentType']?.toString().toLowerCase();
        if (typeStr == 'registration') type = DocumentType.registration;
        if (typeStr == 'fitness') type = DocumentType.fitness;
        if (typeStr == 'insurance') type = DocumentType.insurance;
        if (typeStr == 'trn') type = DocumentType.trn;
        if (typeStr == 'passport') type = DocumentType.passport;

        // Parse Personal Info
        PersonalInfo? pInfo;
        if (data['personalInfo'] != null) {
          final p = data['personalInfo'] as Map<String, dynamic>;
          pInfo = PersonalInfo(
            name: p['name'],
            address: p['address'],
            trn: p['trn'],
            sex: p['sex'],
            dateOfBirth: _parseDate(p['dateOfBirth']),
          );
        }

        // Parse Vehicle Info
        VehicleInfo? vInfo;
        if (data['vehicleInfo'] != null) {
          final v = data['vehicleInfo'] as Map<String, dynamic>;
          vInfo = VehicleInfo(
            plateNumber: v['plateNumber'],
            make: v['make'],
            model: v['model'],
            year: v['year']?.toString(), // Handle integers sometimes returned
            color: v['color'],
            bodyType: v['bodyType'],
            chassisNumber: v['chassisNumber'],
            engineNumber: v['engineNumber'],
            fuelType: v['fuelType'],
            ccRating: v['ccRating']?.toString(),
          );
        }

        // Parse Authority Info
        final a = data['authorityInfo'] as Map<String, dynamic>? ?? {};
        final aInfo = DocumentAuthorityInfo(
          documentNumber: a['documentNumber'],
          issueDate: _parseDate(a['issueDate']),
          expiryDate: _parseDate(a['expiryDate']),
          issuerLocation: a['issuerLocation'],
          feePaid: a['feePaid']?.toString(),
        );

        // Parse metadata
        Map<String, dynamic> metadataMap = {};
        if (data['metadata'] is Map) {
          metadataMap = Map<String, dynamic>.from(data['metadata'] as Map);
        }

        return VehicleDocument(
          id: DateTime.now()
              .millisecondsSinceEpoch
              .toString(), // Temporary, will be overridden on save
          type: type,
          title: data['documentTitle'] ?? '',
          subtitle: '',
          isEncrypted: false, // Placeholder
          personalInfo: pInfo,
          vehicleInfo: vInfo,
          authorityInfo: aInfo,
          metadata: metadataMap,
        );
      }
    } catch (e) {
      debugPrint("Gemini Extraction Error: $e");
      rethrow;
    }

    return null;
  }

  static DateTime? _parseDate(dynamic dateStr) {
    if (dateStr == null || dateStr.toString().isEmpty) return null;
    try {
      return DateTime.parse(dateStr.toString());
    } catch (e) {
      return null;
    }
  }
}
