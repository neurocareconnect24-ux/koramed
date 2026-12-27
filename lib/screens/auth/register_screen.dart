import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../configs.dart';
import '../../theme/app_theme.dart';
import 'auth_controller.dart';

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthController controller = Get.find<AuthController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inscription Praticien'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: controller.registerFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '1. Identité & Spécialité Médicale',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Ces informations adapteront l\'IA à votre spécialité et figureront sur l\'en-tête de vos PDF.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Civilité / Titre
                          Obx(
                            () => DropdownButtonFormField<String>(
                              initialValue: controller.selectedTitle.value,
                              decoration: const InputDecoration(
                                labelText: 'Titre professionnel',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'Dr.', child: Text('Docteur (Dr.)')),
                                DropdownMenuItem(value: 'Pr.', child: Text('Professeur (Pr.)')),
                                DropdownMenuItem(value: 'M.', child: Text('Monsieur (M.)')),
                                DropdownMenuItem(value: 'Mme', child: Text('Madame (Mme)')),
                              ],
                              onChanged: (val) {
                                if (val != null) controller.selectedTitle.value = val;
                              },
                            ),
                          ),
                          const SizedBox(height: 14),

                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: controller.firstNameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Prénom *',
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty) ? 'Requis' : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: controller.lastNameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Nom *',
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty) ? 'Requis' : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Spécialité médicale
                          Obx(
                            () => DropdownButtonFormField<MedicalSpecialtyItem>(
                              initialValue: controller.selectedSpecialty.value,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Spécialité médicale / Profession *',
                                prefixIcon: Icon(Icons.medical_services_outlined),
                              ),
                              items: kMedicalSpecialties.map((spec) {
                                return DropdownMenuItem<MedicalSpecialtyItem>(
                                  value: spec,
                                  child: Text(
                                    spec.label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) controller.selectedSpecialty.value = val;
                              },
                            ),
                          ),
                          Obx(() {
                            if (controller.selectedSpecialty.value.id == 'autre') {
                              return Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: TextFormField(
                                  controller: controller.customSpecialtyCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Précisez votre spécialité *',
                                    prefixIcon: Icon(Icons.edit_note_rounded),
                                  ),
                                  validator: (v) => (v == null || v.trim().isEmpty)
                                      ? 'Veuillez préciser votre spécialité'
                                      : null,
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          }),
                          const SizedBox(height: 14),

                          TextFormField(
                            controller: controller.clinicNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Cabinet / Clinique / Hôpital (Optionnel)',
                              prefixIcon: Icon(Icons.local_hospital_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),

                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: controller.rppsCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'N° Ordre / RPPS (Optionnel)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: controller.addressCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Ville / Adresse (Optionnel)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '2. Identifiants de connexion',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: controller.emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email professionnel *',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Email requis';
                              if (!v.contains('@')) return 'Email invalide';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: controller.mobileCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Téléphone (avec indicatif ex: +229 / +33) *',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Téléphone requis' : null,
                          ),
                          const SizedBox(height: 14),
                          Obx(
                            () => TextFormField(
                              controller: controller.passwordCtrl,
                              obscureText: controller.obscurePassword.value,
                              decoration: InputDecoration(
                                labelText: 'Mot de passe (min. 8 caractères) *',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    controller.obscurePassword.value
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                  onPressed: () => controller.obscurePassword.toggle(),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.length < 8) {
                                  return 'Minimum 8 caractères';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Obx(
                      () => ElevatedButton.icon(
                        onPressed:
                            controller.isLoading.value ? null : controller.register,
                        icon: controller.isLoading.value
                            ? const SizedBox.shrink()
                            : const Icon(Icons.check_circle_outline_rounded),
                        label: controller.isLoading.value
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Créer mon espace ConsultIA'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
