import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';
import '../configs.dart';
import '../models/copilot_report_model.dart';
import '../models/patient_model.dart';
import '../models/practitioner_model.dart';

class StorageService extends GetxService {
  static StorageService get to => Get.find<StorageService>();

  final GetStorage _box = GetStorage('consult_ia_storage');
  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  static const String _keyPractitioner = 'practitioner_profile';
  static const String _keyIsLoggedIn = 'is_logged_in';
  static const String _keyLocalReports = 'local_copilot_reports';
  static const String _keyPatients = 'consult_ia_patients';
  static const String _keySecurePassword = 'consult_ia_user_password';
  static const String _keySecureSignaturePin = 'koramed_signature_pin';
  static const String _keyBiometricSignEnabled = 'koramed_biometric_sign_enabled';

  static const String _keyFreeCredits = 'consult_ia_free_credits';
  static const String _keyPaidCredits = 'consult_ia_paid_credits';
  static const String _keySubPlanId = 'consult_ia_sub_plan_id';
  static const String _keySubPlanTitle = 'consult_ia_sub_plan_title';
  static const String _keySubExpiresAt = 'consult_ia_sub_expires_at';
  static const String _keyPaymentHistory = 'consult_ia_payment_history';

  final Rx<PractitionerProfile> practitioner = PractitionerProfile().obs;
  final RxBool isLoggedIn = false.obs;
  final RxList<PatientItem> patients = <PatientItem>[].obs;
  final RxBool biometricSignEnabled = true.obs;

  final RxInt freeCreditsRemaining = kDefaultFreeReportsQuota.obs;
  final RxInt paidCreditsRemaining = 0.obs;
  final RxString subscriptionPlanId = 'free'.obs;
  final RxString subscriptionPlanTitle = 'Essai Découverte'.obs;
  final Rxn<DateTime> subscriptionExpiresAt = Rxn<DateTime>();
  final RxList<Map<String, dynamic>> paymentHistory = <Map<String, dynamic>>[].obs;

  Future<StorageService> init() async {
    await GetStorage.init('consult_ia_storage');
    final savedProfile = _box.read(_keyPractitioner);
    if (savedProfile is Map) {
      practitioner.value = PractitionerProfile.fromJson(
        Map<String, dynamic>.from(savedProfile),
      );
    } else if (savedProfile is String && savedProfile.isNotEmpty) {
      try {
        practitioner.value = PractitionerProfile.fromJson(jsonDecode(savedProfile));
      } catch (_) {}
    }
    isLoggedIn.value = _box.read(_keyIsLoggedIn) == true &&
        practitioner.value.apiToken.isNotEmpty;

    _loadPatientsFromBox();
    _loadSubscriptionFromBox();
    biometricSignEnabled.value = _box.read(_keyBiometricSignEnabled) != false;
    return this;
  }

  void _loadSubscriptionFromBox() {
    final storedFree = _box.read(_keyFreeCredits);
    if (storedFree is int) {
      freeCreditsRemaining.value = storedFree;
    } else {
      freeCreditsRemaining.value = kDefaultFreeReportsQuota;
      _box.write(_keyFreeCredits, kDefaultFreeReportsQuota);
    }

    final storedPaid = _box.read(_keyPaidCredits);
    if (storedPaid is int) {
      paidCreditsRemaining.value = storedPaid;
    }

    final storedPlanId = _box.read(_keySubPlanId);
    if (storedPlanId is String && storedPlanId.isNotEmpty) {
      subscriptionPlanId.value = storedPlanId;
    }

    final storedPlanTitle = _box.read(_keySubPlanTitle);
    if (storedPlanTitle is String && storedPlanTitle.isNotEmpty) {
      subscriptionPlanTitle.value = storedPlanTitle;
    }

    final storedExpires = _box.read(_keySubExpiresAt);
    if (storedExpires is String && storedExpires.isNotEmpty) {
      subscriptionExpiresAt.value = DateTime.tryParse(storedExpires);
    }

    final rawHistory = _box.read(_keyPaymentHistory);
    if (rawHistory is List) {
      paymentHistory.assignAll(
        rawHistory.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );
    }
  }

  bool get hasActiveUnlimitedSubscription {
    final exp = subscriptionExpiresAt.value;
    if (exp == null) return false;
    return exp.isAfter(DateTime.now());
  }

  int get totalAvailableCredits =>
      freeCreditsRemaining.value + paidCreditsRemaining.value;

  bool get canGenerateReport =>
      hasActiveUnlimitedSubscription || totalAvailableCredits > 0;

  String get subscriptionStatusLabel {
    if (hasActiveUnlimitedSubscription) {
      final expStr = DateFormat('dd/MM/yyyy').format(subscriptionExpiresAt.value!);
      return '${subscriptionPlanTitle.value} • Illimité jusqu\'au $expStr';
    }
    if (paidCreditsRemaining.value > 0) {
      return '$totalAvailableCredits consultations disponibles (Pack Pro)';
    }
    if (freeCreditsRemaining.value > 0) {
      return 'Essai gratuit : ${freeCreditsRemaining.value} consultation${freeCreditsRemaining.value > 1 ? "s" : ""} offerte${freeCreditsRemaining.value > 1 ? "s" : ""}';
    }
    return 'Quota d\'essai épuisé • Passer à ConsultIA Pro';
  }

  Future<void> consumeConsultationCredit() async {
    if (hasActiveUnlimitedSubscription) return;
    if (freeCreditsRemaining.value > 0) {
      freeCreditsRemaining.value--;
      await _box.write(_keyFreeCredits, freeCreditsRemaining.value);
    } else if (paidCreditsRemaining.value > 0) {
      paidCreditsRemaining.value--;
      await _box.write(_keyPaidCredits, paidCreditsRemaining.value);
    }
  }

  Future<void> activateSubscriptionPlan(
    SubscriptionPlanItem plan, {
    required String transactionId,
  }) async {
    if (plan.isUnlimited && plan.durationDays > 0) {
      final now = DateTime.now();
      final baseDate = hasActiveUnlimitedSubscription
          ? subscriptionExpiresAt.value!
          : now;
      final newExpiry = baseDate.add(Duration(days: plan.durationDays));
      subscriptionPlanId.value = plan.id;
      subscriptionPlanTitle.value = plan.title;
      subscriptionExpiresAt.value = newExpiry;

      await _box.write(_keySubPlanId, plan.id);
      await _box.write(_keySubPlanTitle, plan.title);
      await _box.write(_keySubExpiresAt, newExpiry.toIso8601String());
    } else if (plan.creditsIncluded > 0) {
      paidCreditsRemaining.value += plan.creditsIncluded;
      if (!hasActiveUnlimitedSubscription) {
        subscriptionPlanId.value = plan.id;
        subscriptionPlanTitle.value = plan.title;
        await _box.write(_keySubPlanId, plan.id);
        await _box.write(_keySubPlanTitle, plan.title);
      }
      await _box.write(_keyPaidCredits, paidCreditsRemaining.value);
    }

    final record = {
      'id': transactionId,
      'plan_id': plan.id,
      'plan_title': plan.title,
      'amount_xof': plan.priceXof,
      'date': DateFormat('dd/MM/yyyy à HH:mm').format(DateTime.now()),
    };
    paymentHistory.insert(0, record);
    await _box.write(_keyPaymentHistory, paymentHistory.toList());
  }

  void _loadPatientsFromBox() {
    final raw = _box.read(_keyPatients);
    if (raw is List) {
      final list = raw
          .map((e) => PatientItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      patients.assignAll(list);
    }
  }

  Future<void> savePatient(PatientItem patient) async {
    final idx = patients.indexWhere((p) => p.id == patient.id);
    if (idx >= 0) {
      patients[idx] = patient;
    } else {
      patients.insert(0, patient);
    }
    await _box.write(_keyPatients, patients.map((p) => p.toJson()).toList());
  }

  Future<void> deletePatient(String patientId) async {
    patients.removeWhere((p) => p.id == patientId);
    await _box.write(_keyPatients, patients.map((p) => p.toJson()).toList());
  }

  /// Trouve un patient existant par son nom complet ou en crée un automatiquement
  Future<PatientItem> findOrCreatePatientByName(String rawFullName) async {
    final cleaned = rawFullName.trim();
    final existing = patients.firstWhereOrNull(
      (p) => p.fullName.toLowerCase() == cleaned.toLowerCase(),
    );
    if (existing != null) return existing;

    final parts = cleaned.split(RegExp(r'\s+'));
    final firstName = parts.first;
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    final newPatient = PatientItem(
      id: 'pat_${DateTime.now().millisecondsSinceEpoch}',
      firstName: firstName,
      lastName: lastName,
      createdAt: DateFormat('dd/MM/yyyy').format(DateTime.now()),
    );
    await savePatient(newPatient);
    return newPatient;
  }

  Future<void> savePractitioner(PractitionerProfile profile, {bool loggedIn = true}) async {
    practitioner.value = profile;
    practitioner.refresh();
    await _box.write(_keyPractitioner, profile.toJson());
    isLoggedIn.value = loggedIn;
    await _box.write(_keyIsLoggedIn, loggedIn);
  }

  Future<void> updatePractitionerHeader({
    required String title,
    required String firstName,
    required String lastName,
    required String specialtyId,
    required String specialtyLabel,
    required String clinicName,
    required String address,
    required String mobile,
    required String rppsOrOrderNumber,
    required String defaultReportType,
  }) async {
    final current = practitioner.value;
    current.title = title;
    current.firstName = firstName;
    current.lastName = lastName;
    current.specialtyId = specialtyId;
    current.specialtyLabel = specialtyLabel;
    current.clinicName = clinicName;
    current.address = address;
    current.mobile = mobile;
    current.rppsOrOrderNumber = rppsOrOrderNumber;
    current.defaultReportType = defaultReportType;
    await savePractitioner(current, loggedIn: isLoggedIn.value);
  }

  Future<void> savePassword(String password) async {
    try {
      await _secure.write(key: _keySecurePassword, value: password);
    } catch (_) {}
  }

  Future<String?> readPassword() async {
    try {
      return await _secure.read(key: _keySecurePassword);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSignaturePin(String pin) async {
    await _box.write(_keySecureSignaturePin, pin);
    try {
      await _secure.write(key: _keySecureSignaturePin, value: pin);
    } catch (_) {}
  }

  Future<String?> readSignaturePin() async {
    try {
      final sec = await _secure.read(key: _keySecureSignaturePin);
      if (sec != null && sec.isNotEmpty) return sec;
    } catch (_) {}
    final fallback = _box.read(_keySecureSignaturePin);
    return fallback is String && fallback.isNotEmpty ? fallback : null;
  }

  Future<void> setBiometricSignEnabled(bool enabled) async {
    biometricSignEnabled.value = enabled;
    await _box.write(_keyBiometricSignEnabled, enabled);
  }

  List<CopilotReportItem> getLocalReports() {
    final raw = _box.read(_keyLocalReports);
    if (raw is List) {
      return raw
          .map((e) => CopilotReportItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return [];
  }

  Future<void> saveLocalReport(CopilotReportItem item) async {
    final current = getLocalReports();
    current.removeWhere((r) => r.id == item.id);
    current.insert(0, item);
    await _box.write(_keyLocalReports, current.map((e) => e.toJson()).toList());
  }

  Future<void> removeLocalReport(int id) async {
    final current = getLocalReports();
    current.removeWhere((r) => r.id == id);
    await _box.write(_keyLocalReports, current.map((e) => e.toJson()).toList());
  }

  Future<void> logout() async {
    final oldSpecialtyId = practitioner.value.specialtyId;
    final oldSpecialtyLabel = practitioner.value.specialtyLabel;
    final oldClinicName = practitioner.value.clinicName;
    final oldTitle = practitioner.value.title;

    isLoggedIn.value = false;
    await _box.write(_keyIsLoggedIn, false);
    practitioner.value = PractitionerProfile(
      title: oldTitle,
      specialtyId: oldSpecialtyId,
      specialtyLabel: oldSpecialtyLabel,
      clinicName: oldClinicName,
    );
    await _box.write(_keyPractitioner, practitioner.value.toJson());
    try {
      await _secure.delete(key: _keySecurePassword);
    } catch (_) {}
  }

  Future<void> deleteAllAccountData() async {
    patients.clear();
    paymentHistory.clear();
    isLoggedIn.value = false;
    practitioner.value = PractitionerProfile();
    await _box.erase();
    try {
      await _secure.deleteAll();
    } catch (_) {}
  }
}
