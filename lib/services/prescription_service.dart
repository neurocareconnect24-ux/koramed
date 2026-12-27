import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import '../configs.dart';
import '../models/patient_model.dart';
import '../models/practitioner_model.dart';
import '../models/prescription_model.dart';

/// Résultat de la signature et de la synchronisation Firestore.
class PrescriptionSignResult {
  final Prescription prescription;
  final bool synced;
  final String? syncError;

  const PrescriptionSignResult({
    required this.prescription,
    required this.synced,
    this.syncError,
  });
}

/// Gestion des e-ordonnances KoraMed :
/// - Signature SHA-256 + `short_code` strict (`^KM-[A-Z0-9]{4}-[A-Z0-9]{2,6}$`)
/// - Écriture atomique (`documents:commit` équivalent à `writeBatch(db)`) vers
///   la base nommée Firestore du portail pharmacien :
///   `projects/kivicareneurocare/databases/ai-studio-91e0a7a2-40c9-44d7-bfa9-a8b9cb287e05`
/// - Sauvegarde locale de secours + resynchronisation automatique.
class PrescriptionService extends GetxService {
  static PrescriptionService get to => Get.find<PrescriptionService>();

  static const String _keyPrescriptions = 'koramed_prescriptions';
  static const String _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const String _codeLetters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';

  final GetStorage _box = GetStorage('consult_ia_storage');
  final RxList<Prescription> prescriptions = <Prescription>[].obs;
  bool _syncing = false;

  static String get _firestoreBaseDocPath =>
      'projects/$FIREBASE_PROJECT_ID/databases/$FIRESTORE_DATABASE_ID/documents';

  static Uri get _firestoreCommitUri => Uri.parse(
        'https://firestore.googleapis.com/v1/$_firestoreBaseDocPath:commit?key=$FIREBASE_API_KEY',
      );

  PrescriptionService init() {
    final raw = _box.read(_keyPrescriptions);
    if (raw is List) {
      prescriptions.assignAll(
        raw.map((e) => Prescription.fromJson(Map<String, dynamic>.from(e as Map))),
      );
    }
    unawaited(syncPending());
    return this;
  }

  Prescription? findByReport(int reportId) =>
      prescriptions.firstWhereOrNull((p) => p.reportId == reportId);

  List<Prescription> forPatient(String patientId) =>
      prescriptions.where((p) => p.patientId == patientId).toList();

  Future<void> linkPrescriptionToPatient(
    String prescriptionId,
    PatientItem patient,
  ) async {
    final idx = prescriptions.indexWhere((p) => p.id == prescriptionId);
    if (idx < 0) return;
    prescriptions[idx] = prescriptions[idx].copyWith(
      patientId: patient.id,
      patientPhone: patient.phone,
    );
    await _persist();
  }

  /// Parse un âge saisi (ex: "34", "34 ans") en entier strict entre 0 et 130.
  static int parsePatientAge(String rawAge) {
    final m = RegExp(r'\d+').firstMatch(rawAge.trim());
    if (m == null) return 0;
    return (int.tryParse(m.group(0)!) ?? 0).clamp(0, 130);
  }

  /// Valide, signe et tente l'écriture atomique sur Firestore.
  Future<PrescriptionSignResult> signAndSave({
    required PractitionerProfile practitioner,
    required String patientName,
    required String rawPatientAge,
    required List<PrescriptionItem> draftItems,
    PatientItem? patient,
    int? reportId,
  }) async {
    final validItems =
        draftItems.where((i) => i.medicationName.trim().isNotEmpty).toList();
    if (validItems.isEmpty) {
      throw 'Ajoutez au moins un médicament avant de signer.';
    }
    if (patientName.trim().isEmpty) {
      throw 'Le nom du patient est obligatoire.';
    }

    final shortCode = _generateUniqueShortCode();
    final now = DateTime.now().toUtc();
    final expiresAt = now.add(const Duration(days: kPrescriptionValidityDays));
    final createdAtIso = now.toIso8601String();
    final doctorName = practitioner.fullName.trim().isNotEmpty
        ? practitioner.fullName.trim()
        : 'Praticien';
    final cleanPatientName = patientName.trim();
    final age = parsePatientAge(rawPatientAge);

    final signatureHash = computeSignatureHash(
      shortCode: shortCode,
      doctorName: doctorName,
      patientName: cleanPatientName,
      createdAtIso: createdAtIso,
    );

    final items = validItems.asMap().entries.map((entry) {
      final idx = entry.key + 1;
      final itemId = 'item_${idx.toString().padLeft(2, '0')}';
      final item = entry.value;
      return item.copyWith(
        id: itemId,
        prescriptionId: shortCode,
        medicationName: item.medicationName.trim(),
        dosage: item.dosage.trim(),
        instructions: item.instructions.trim(),
        status: PrescriptionItemStatus.pending,
        dispensedAt: '',
        dispensedByPharmacy: '',
      );
    }).toList();

    final signed = Prescription(
      id: shortCode,
      shortCode: shortCode,
      createdAt: now.toLocal(),
      expiresAt: expiresAt.toLocal(),
      doctorName: doctorName,
      doctorSpecialty: practitioner.specialtyLabel.trim(),
      doctorLicenseNumber: practitioner.rppsOrOrderNumber.trim(),
      clinicName: practitioner.clinicName.trim(),
      patientName: cleanPatientName,
      patientAge: age,
      signatureHash: signatureHash,
      globalStatus: PrescriptionGlobalStatus.active,
      items: items,
      patientId: patient?.id,
      patientPhone: patient?.phone ?? '',
      reportId: reportId,
      isSynced: false,
    );

    // Sauvegarde locale immédiate
    prescriptions.insert(0, signed);
    await _persist();

    // Écriture atomique Firestore (batch.commit)
    final syncError = await _commitAtomicBatchToFirestore(signed);
    final updated = signed.copyWith(
      isSynced: syncError == null,
      lastSyncError: syncError,
    );
    prescriptions[0] = updated;
    await _persist();

    return PrescriptionSignResult(
      prescription: updated,
      synced: syncError == null,
      syncError: syncError,
    );
  }

  /// Réessaie la synchronisation atomique pour une ordonnance spécifique.
  Future<PrescriptionSignResult> retrySync(Prescription p) async {
    final err = await _commitAtomicBatchToFirestore(p);
    final updated = p.copyWith(
      isSynced: err == null,
      lastSyncError: err,
    );
    final idx = prescriptions.indexWhere((e) => e.id == p.id);
    if (idx >= 0) {
      prescriptions[idx] = updated;
      await _persist();
    }
    return PrescriptionSignResult(
      prescription: updated,
      synced: err == null,
      syncError: err,
    );
  }

  /// SHA-256 hex (64 caractères) à partir de `short_code + doctor_name + patient_name + created_at`.
  static String computeSignatureHash({
    required String shortCode,
    required String doctorName,
    required String patientName,
    required String createdAtIso,
  }) {
    final raw = '$shortCode$doctorName$patientName$createdAtIso';
    return sha256.convert(utf8.encode(raw)).toString();
  }

  /// Pousse toutes les ordonnances en attente vers Firestore.
  Future<void> syncPending() async {
    if (_syncing) return;
    _syncing = true;
    try {
      for (final p in prescriptions.where((p) => !p.isSynced).toList()) {
        final err = await _commitAtomicBatchToFirestore(p);
        if (err != null) break;
        final idx = prescriptions.indexWhere((e) => e.id == p.id);
        if (idx >= 0) {
          prescriptions[idx] = p.copyWith(isSynced: true, lastSyncError: null);
        }
        await _persist();
      }
    } finally {
      _syncing = false;
    }
  }

  /// Écriture atomique (`writeBatch` via Firestore REST `documents:commit`) :
  /// - Parent : `koramed_prescriptions/{short_code}` (14 champs exacts)
  /// - Enfants : `koramed_prescriptions/{short_code}/prescription_items/item_01..` (11 champs exacts)
  /// Retourne `null` si succès, sinon le message d'erreur exact.
  Future<String?> _commitAtomicBatchToFirestore(Prescription p) async {
    final createdAtIso = p.createdAt.toUtc().toIso8601String();
    final expiresAtIso = p.expiresAt.toUtc().toIso8601String();
    final parentDocName =
        '$_firestoreBaseDocPath/koramed_prescriptions/${p.shortCode}';

    final writes = <Map<String, dynamic>>[
      {
        'update': {
          'name': parentDocName,
          'fields': {
            'id': {'stringValue': p.shortCode},
            'short_code': {'stringValue': p.shortCode},
            'created_at': {'stringValue': createdAtIso},
            'expires_at': {'stringValue': expiresAtIso},
            'doctor_name': {'stringValue': p.doctorName},
            'doctor_specialty': {'stringValue': p.doctorSpecialty},
            'doctor_license_number': {'stringValue': p.doctorLicenseNumber},
            'clinic_name': {'stringValue': p.clinicName},
            'patient_name': {'stringValue': p.patientName},
            'patient_age': {'integerValue': p.patientAge.clamp(0, 130).toString()},
            'signature_hash': {'stringValue': p.signatureHash},
            'global_status': {'stringValue': p.globalStatus},
          },
        },
        'updateTransforms': [
          {'fieldPath': 'createdAt', 'setToServerValue': 'REQUEST_TIME'},
          {'fieldPath': 'updatedAt', 'setToServerValue': 'REQUEST_TIME'},
        ],
      },
      ...p.items.map((item) {
        final itemDocName =
            '$parentDocName/prescription_items/${item.id}';
        return {
          'update': {
            'name': itemDocName,
            'fields': {
              'id': {'stringValue': item.id},
              'prescription_id': {'stringValue': p.shortCode},
              'medication_name': {'stringValue': item.medicationName},
              'dosage': {'stringValue': item.dosage},
              'instructions': {'stringValue': item.fullInstructionsForSync},
              'quantity': {'stringValue': item.quantityLabel},
              'status': {'stringValue': item.status},
              'dispensed_at': {'stringValue': item.dispensedAt},
              'dispensed_by_pharmacy': {'stringValue': item.dispensedByPharmacy},
            },
          },
          'updateTransforms': [
            {'fieldPath': 'createdAt', 'setToServerValue': 'REQUEST_TIME'},
            {'fieldPath': 'updatedAt', 'setToServerValue': 'REQUEST_TIME'},
          ],
        };
      }),
    ];

    try {
      final resp = await http
          .post(
            _firestoreCommitUri,
            headers: const {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({'writes': writes}),
          )
          .timeout(const Duration(seconds: 25));

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return null;
      }

      try {
        final body = jsonDecode(utf8.decode(resp.bodyBytes));
        if (body is Map && body['error'] is Map) {
          final err = body['error'] as Map;
          return 'Firestore (${resp.statusCode}) : ${err['message'] ?? resp.body}';
        }
      } catch (_) {}
      return 'Erreur Firestore (${resp.statusCode}) : ${resp.body}';
    } catch (e) {
      return 'Erreur réseau Firestore : $e';
    }
  }

  /// Génère un code court respectant `^KM-[A-Z0-9]{4}-[A-Z0-9]{2,6}$` (ex: `KM-8492-AX`).
  String _generateUniqueShortCode() {
    final rnd = Random.secure();
    String code;
    do {
      final block1 = String.fromCharCodes(List.generate(
        4,
        (_) => _codeChars.codeUnitAt(rnd.nextInt(_codeChars.length)),
      ));
      final block2 = String.fromCharCodes(List.generate(
        2,
        (_) => _codeLetters.codeUnitAt(rnd.nextInt(_codeLetters.length)),
      ));
      code = 'KM-$block1-$block2';
    } while (prescriptions.any((p) => p.shortCode == code));
    return code;
  }

  Future<void> _persist() async {
    await _box.write(
      _keyPrescriptions,
      prescriptions.map((p) => p.toJson()).toList(),
    );
  }
}
