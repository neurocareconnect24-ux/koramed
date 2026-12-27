import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import '../../configs.dart';
import '../../models/practitioner_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../home_shell.dart';

class AuthController extends GetxController {
  final loginFormKey = GlobalKey<FormState>();
  final registerFormKey = GlobalKey<FormState>();

  final RxBool isLoading = false.obs;
  final RxBool obscurePassword = true.obs;

  // Login controllers
  final TextEditingController loginIdentifierCtrl = TextEditingController();
  final TextEditingController loginPasswordCtrl = TextEditingController();

  // Register controllers
  final RxString selectedTitle = 'Dr.'.obs;
  final TextEditingController firstNameCtrl = TextEditingController();
  final TextEditingController lastNameCtrl = TextEditingController();
  final TextEditingController emailCtrl = TextEditingController();
  final TextEditingController mobileCtrl = TextEditingController();
  final TextEditingController passwordCtrl = TextEditingController();
  final TextEditingController clinicNameCtrl = TextEditingController();
  final TextEditingController addressCtrl = TextEditingController();
  final TextEditingController rppsCtrl = TextEditingController();
  final TextEditingController customSpecialtyCtrl = TextEditingController();

  final Rx<MedicalSpecialtyItem> selectedSpecialty = kMedicalSpecialties.first.obs;

  @override
  void onInit() {
    super.onInit();
    final existing = StorageService.to.practitioner.value;
    if (existing.email.isNotEmpty) {
      loginIdentifierCtrl.text = existing.email;
    }
    StorageService.to.readPassword().then((savedPwd) {
      if (savedPwd != null && savedPwd.isNotEmpty) {
        loginPasswordCtrl.text = savedPwd;
      }
    });
  }

  Future<void> signIn() async {
    if (!loginFormKey.currentState!.validate()) return;
    hideKeyboard(Get.context!);
    isLoading.value = true;
    try {
      await ApiService.login(
        identifier: loginIdentifierCtrl.text.trim(),
        password: loginPasswordCtrl.text.trim(),
      );
      toast('Bienvenue sur ConsultIA !');
      Get.offAll(() => const HomeShell());
    } catch (e) {
      toast(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> register() async {
    if (!registerFormKey.currentState!.validate()) return;
    hideKeyboard(Get.context!);
    isLoading.value = true;
    try {
      final specLabel = selectedSpecialty.value.id == 'autre' &&
              customSpecialtyCtrl.text.trim().isNotEmpty
          ? customSpecialtyCtrl.text.trim()
          : selectedSpecialty.value.label;

      await ApiService.registerPractitioner(
        title: selectedTitle.value,
        firstName: firstNameCtrl.text.trim(),
        lastName: lastNameCtrl.text.trim(),
        email: emailCtrl.text.trim(),
        mobile: mobileCtrl.text.trim(),
        password: passwordCtrl.text.trim(),
        specialtyId: selectedSpecialty.value.id,
        specialtyLabel: specLabel,
        clinicName: clinicNameCtrl.text.trim(),
        address: addressCtrl.text.trim(),
        rppsOrOrderNumber: rppsCtrl.text.trim(),
      );
      toast('Compte praticien créé avec succès !');
      Get.offAll(() => const HomeShell());
    } catch (e) {
      toast(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> continueWithoutAccount() async {
    final existing = StorageService.to.practitioner.value;
    if (existing.firstName.isEmpty) {
      final guestProfile = PractitionerProfile(
        id: 0,
        title: 'Dr.',
        firstName: 'Praticien',
        lastName: '',
        specialtyId: 'medecine_generale',
        specialtyLabel: 'Médecine Générale',
      );
      await StorageService.to.savePractitioner(guestProfile, loggedIn: false);
    }
    Get.offAll(() => const HomeShell());
  }

  @override
  void onClose() {
    loginIdentifierCtrl.dispose();
    loginPasswordCtrl.dispose();
    firstNameCtrl.dispose();
    lastNameCtrl.dispose();
    emailCtrl.dispose();
    mobileCtrl.dispose();
    passwordCtrl.dispose();
    clinicNameCtrl.dispose();
    addressCtrl.dispose();
    rppsCtrl.dispose();
    customSpecialtyCtrl.dispose();
    super.onClose();
  }
}
