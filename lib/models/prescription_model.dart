import '../configs.dart';

/// Statuts possibles d'une ligne de médicament.
class PrescriptionItemStatus {
  static const String pending = 'pending';
  static const String dispensed = 'dispensed';
}

/// Statuts globaux d'une ordonnance.
class PrescriptionGlobalStatus {
  static const String active = 'active';
  static const String partiallyDispensed = 'partially_dispensed';
  static const String completed = 'completed';
  static const String expired = 'expired';
}

/// Ligne de la sous-collection `koramed_prescriptions/{short_code}/prescription_items`.
class PrescriptionItem {
  final String id;
  final String prescriptionId;
  final String medicationName;
  final String dosage;
  final String instructions;
  final int quantity;
  final String qsp;
  final bool isRenewable;
  final int renewalsCount;
  final String status;
  final String dispensedAt;
  final String dispensedByPharmacy;

  const PrescriptionItem({
    required this.id,
    this.prescriptionId = '',
    required this.medicationName,
    this.dosage = '',
    this.instructions = '',
    this.quantity = 1,
    this.qsp = '',
    this.isRenewable = false,
    this.renewalsCount = 1,
    this.status = PrescriptionItemStatus.pending,
    this.dispensedAt = '',
    this.dispensedByPharmacy = '',
  });

  bool get isDispensed => status == PrescriptionItemStatus.dispensed;

  String get quantityLabel => quantity <= 1 ? '1 boîte' : '$quantity boîtes';

  /// Texte complet envoyé dans `instructions` (inclut QSP et Renouvelable
  /// sans ajouter de champ supplémentaire refusé par les règles Firestore).
  String get fullInstructionsForSync {
    final parts = <String>[];
    if (instructions.trim().isNotEmpty) parts.add(instructions.trim());
    if (qsp.trim().isNotEmpty) parts.add('QSP ${qsp.trim()}');
    if (isRenewable) {
      parts.add(
        renewalsCount > 1
            ? 'Renouvelable ($renewalsCount fois)'
            : 'Renouvelable (1 fois)',
      );
    }
    return parts.join(' • ');
  }

  PrescriptionItem copyWith({
    String? id,
    String? prescriptionId,
    String? medicationName,
    String? dosage,
    String? instructions,
    int? quantity,
    String? qsp,
    bool? isRenewable,
    int? renewalsCount,
    String? status,
    String? dispensedAt,
    String? dispensedByPharmacy,
  }) {
    return PrescriptionItem(
      id: id ?? this.id,
      prescriptionId: prescriptionId ?? this.prescriptionId,
      medicationName: medicationName ?? this.medicationName,
      dosage: dosage ?? this.dosage,
      instructions: instructions ?? this.instructions,
      quantity: quantity ?? this.quantity,
      qsp: qsp ?? this.qsp,
      isRenewable: isRenewable ?? this.isRenewable,
      renewalsCount: renewalsCount ?? this.renewalsCount,
      status: status ?? this.status,
      dispensedAt: dispensedAt ?? this.dispensedAt,
      dispensedByPharmacy: dispensedByPharmacy ?? this.dispensedByPharmacy,
    );
  }

  factory PrescriptionItem.fromJson(Map<String, dynamic> json) {
    final rawQty = json['quantity'];
    int parsedQty = 1;
    if (rawQty is int) {
      parsedQty = rawQty;
    } else if (rawQty != null) {
      final m = RegExp(r'\d+').firstMatch(rawQty.toString());
      if (m != null) parsedQty = int.tryParse(m.group(0)!) ?? 1;
    }

    return PrescriptionItem(
      id: json['id']?.toString() ?? '',
      prescriptionId: json['prescription_id']?.toString() ?? '',
      medicationName: json['medication_name']?.toString() ?? '',
      dosage: json['dosage']?.toString() ?? '',
      instructions: json['instructions']?.toString() ?? '',
      quantity: parsedQty.clamp(1, 99),
      qsp: json['qsp']?.toString() ?? '',
      isRenewable: json['is_renewable'] == true,
      renewalsCount: json['renewals_count'] is int
          ? (json['renewals_count'] as int).clamp(1, 12)
          : 1,
      status: json['status']?.toString() ?? PrescriptionItemStatus.pending,
      dispensedAt: json['dispensed_at']?.toString() ?? '',
      dispensedByPharmacy: json['dispensed_by_pharmacy']?.toString() ?? '',
    );
  }

  /// Sérialisation locale.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'prescription_id': prescriptionId,
      'medication_name': medicationName,
      'dosage': dosage,
      'instructions': instructions,
      'quantity': quantityLabel,
      'qsp': qsp,
      'is_renewable': isRenewable,
      'renewals_count': renewalsCount,
      'status': status,
      'dispensed_at': dispensedAt,
      'dispensed_by_pharmacy': dispensedByPharmacy,
    };
  }
}

/// Document de la collection `koramed_prescriptions/{short_code}`.
class Prescription {
  final String id; // égal au short_code
  final String shortCode;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String doctorName;
  final String doctorSpecialty;
  final String doctorLicenseNumber;
  final String clinicName;
  final String patientName;
  final int patientAge;
  final String signatureHash;
  final String globalStatus;
  final List<PrescriptionItem> items;

  // Métadonnées locales uniquement (jamais envoyées vers Firestore)
  final String? patientId;
  final String patientPhone;
  final int? reportId;
  final bool isSynced;
  final String? lastSyncError;

  const Prescription({
    required this.id,
    required this.shortCode,
    required this.createdAt,
    required this.expiresAt,
    required this.doctorName,
    this.doctorSpecialty = '',
    this.doctorLicenseNumber = '',
    this.clinicName = '',
    required this.patientName,
    this.patientAge = 0,
    required this.signatureHash,
    this.globalStatus = PrescriptionGlobalStatus.active,
    this.items = const [],
    this.patientId,
    this.patientPhone = '',
    this.reportId,
    this.isSynced = false,
    this.lastSyncError,
  });

  String get verifyUrl => '$KORAMED_PHARMA_VERIFY_BASE_URL$shortCode';

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  String get computedStatus {
    if (items.isNotEmpty && items.every((i) => i.isDispensed)) {
      return PrescriptionGlobalStatus.completed;
    }
    if (isExpired) return PrescriptionGlobalStatus.expired;
    if (items.any((i) => i.isDispensed)) {
      return PrescriptionGlobalStatus.partiallyDispensed;
    }
    return PrescriptionGlobalStatus.active;
  }

  String get statusLabel {
    switch (computedStatus) {
      case PrescriptionGlobalStatus.partiallyDispensed:
        return 'Partiellement délivrée';
      case PrescriptionGlobalStatus.completed:
        return 'Entièrement délivrée';
      case PrescriptionGlobalStatus.expired:
        return 'Expirée';
      default:
        return 'Active';
    }
  }

  Prescription copyWith({
    String? globalStatus,
    List<PrescriptionItem>? items,
    String? patientId,
    String? patientPhone,
    bool? isSynced,
    String? lastSyncError,
  }) {
    return Prescription(
      id: id,
      shortCode: shortCode,
      createdAt: createdAt,
      expiresAt: expiresAt,
      doctorName: doctorName,
      doctorSpecialty: doctorSpecialty,
      doctorLicenseNumber: doctorLicenseNumber,
      clinicName: clinicName,
      patientName: patientName,
      patientAge: patientAge,
      signatureHash: signatureHash,
      globalStatus: globalStatus ?? this.globalStatus,
      items: items ?? this.items,
      patientId: patientId ?? this.patientId,
      patientPhone: patientPhone ?? this.patientPhone,
      reportId: reportId,
      isSynced: isSynced ?? this.isSynced,
      lastSyncError: lastSyncError,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'short_code': shortCode,
      'created_at': createdAt.toUtc().toIso8601String(),
      'expires_at': expiresAt.toUtc().toIso8601String(),
      'doctor_name': doctorName,
      'doctor_specialty': doctorSpecialty,
      'doctor_license_number': doctorLicenseNumber,
      'clinic_name': clinicName,
      'patient_name': patientName,
      'patient_age': patientAge,
      'signature_hash': signatureHash,
      'global_status': globalStatus,
      'items': items.map((i) => i.toJson()).toList(),
      'patient_id': patientId,
      'patient_phone': patientPhone,
      'report_id': reportId,
      'is_synced': isSynced,
      'last_sync_error': lastSyncError,
    };
  }

  factory Prescription.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final rawAge = json['patient_age'];
    int age = 0;
    if (rawAge is int) {
      age = rawAge.clamp(0, 130);
    } else if (rawAge != null) {
      final m = RegExp(r'\d+').firstMatch(rawAge.toString());
      if (m != null) age = (int.tryParse(m.group(0)!) ?? 0).clamp(0, 130);
    }

    return Prescription(
      id: json['id']?.toString() ?? '',
      shortCode: json['short_code']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now().add(const Duration(days: kPrescriptionValidityDays)),
      doctorName: json['doctor_name']?.toString() ?? '',
      doctorSpecialty: json['doctor_specialty']?.toString() ?? '',
      doctorLicenseNumber: json['doctor_license_number']?.toString() ?? '',
      clinicName: json['clinic_name']?.toString() ?? '',
      patientName: json['patient_name']?.toString() ?? '',
      patientAge: age,
      signatureHash: json['signature_hash']?.toString() ?? '',
      globalStatus: json['global_status']?.toString() ?? PrescriptionGlobalStatus.active,
      items: rawItems is List
          ? rawItems
              .map((e) => PrescriptionItem.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : const [],
      patientId: json['patient_id']?.toString(),
      patientPhone: json['patient_phone']?.toString() ?? '',
      reportId: json['report_id'] is int ? json['report_id'] : null,
      isSynced: json['is_synced'] == true,
      lastSyncError: json['last_sync_error']?.toString(),
    );
  }
}
