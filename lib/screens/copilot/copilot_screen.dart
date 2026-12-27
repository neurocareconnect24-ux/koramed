import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../configs.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/koramed_logo.dart';
import '../patients/patient_detail_screen.dart';
import '../prescription/prescription_screen.dart';
import '../subscription/subscription_screen.dart';
import 'copilot_controller.dart';

class CopilotScreen extends StatelessWidget {
  const CopilotScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final CopilotController controller = Get.put(CopilotController());

    return Scaffold(
      appBar: AppBar(
        title: Obx(() {
          final p = StorageService.to.practitioner.value;
          return Row(
            children: [
              const KoraMedLogo(
                variant: KoraMedLogoVariant.horizontal,
                size: 26,
                onDark: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${p.fullName} • ${controller.selectedSpecialty.value.label}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Colors.white70,
                  ),
                ),
              ),
            ],
          );
        }),
        actions: [
          Obx(() {
            final storage = StorageService.to;
            final isUnlimited = storage.hasActiveUnlimitedSubscription;
            final credits = storage.totalAvailableCredits;
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextButton.icon(
                onPressed: () => Get.to(() => const SubscriptionScreen()),
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: Icon(
                  isUnlimited
                      ? Icons.workspace_premium_rounded
                      : Icons.stars_rounded,
                  size: 16,
                  color: Colors.white,
                ),
                label: Text(
                  isUnlimited
                      ? 'Pro Illimité'
                      : '$credits crédit${credits > 1 ? "s" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            );
          }),
          Obx(() {
            if (controller.currentReport.value != null) {
              return IconButton(
                onPressed: controller.startNewConsultation,
                tooltip: 'Nouvelle consultation',
                icon: const Icon(Icons.add_circle_outline_rounded),
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
      body: Obx(() {
        if (controller.isAnalyzing.value) {
          return _buildAnalyzingState(controller);
        }
        if (controller.currentReport.value != null) {
          return _buildReviewView(context, controller);
        }
        return _buildConsultationRecorderView(context, controller);
      }),
    );
  }

  Widget _buildAnalyzingState(CopilotController controller) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.aiCyan.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const SizedBox(
                width: 48,
                height: 48,
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: AppColors.aiCyan,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Rédaction du compte-rendu en cours...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Spécialité : ${controller.selectedSpecialty.value.label}\nModèle : ${controller.selectedTemplate.value.label}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientSelectorCard(
    BuildContext context,
    CopilotController controller,
  ) {
    final selected = controller.selectedPatient.value;
    if (selected != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.primaryLight.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.primary,
              child: Text(
                selected.initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: () => Get.to(() => PatientDetailScreen(patient: selected)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          selected.fullName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.open_in_new_rounded,
                          size: 14,
                          color: AppColors.primaryDark,
                        ),
                      ],
                    ),
                    if (selected.summarySubtitle.isNotEmpty)
                      Text(
                        selected.summarySubtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    if (selected.medicalBackground.trim().isNotEmpty)
                      Text(
                        'ATCD pris en compte : ${selected.medicalBackground}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.primaryDark,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            TextButton(
              onPressed: () => controller.pickOrCreatePatient(context),
              child: const Text('Changer'),
            ),
            IconButton(
              tooltip: 'Retirer le patient',
              onPressed: controller.clearSelectedPatient,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller.patientNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Nom du patient (crée ou rattache automatiquement)',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
        ),
        const SizedBox(width: 10),
        ElevatedButton.icon(
          onPressed: () => controller.pickOrCreatePatient(context),
          icon: const Icon(Icons.people_alt_rounded, size: 18),
          label: const Text('Mes Patients'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryDark,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildConsultationRecorderView(
    BuildContext context,
    CopilotController controller,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Paramètres de la consultation (Patient + Spécialité + Type de document)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Patient & Paramètres du compte-rendu',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Sélecteur de patient (ou saisie rapide)
                    _buildPatientSelectorCard(context, controller),
                    const SizedBox(height: 14),

                    DropdownButtonFormField<MedicalSpecialtyItem>(
                      initialValue: controller.selectedSpecialty.value,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Spécialité médicale',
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
                      onChanged: controller.isRecording.value
                          ? null
                          : (val) {
                              if (val != null) {
                                controller.selectedSpecialty.value = val;
                              }
                            },
                    ),
                    const SizedBox(height: 14),

                    const Text(
                      'Format de rédaction :',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: kReportTemplates.map((tpl) {
                        final isSelected =
                            controller.selectedTemplate.value.id == tpl.id;
                        return ChoiceChip(
                          label: Text(tpl.shortLabel),
                          selected: isSelected,
                          selectedColor: AppColors.primaryLight,
                          labelStyle: TextStyle(
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? AppColors.primaryDark
                                : AppColors.textPrimary,
                          ),
                          onSelected: controller.isRecording.value
                              ? null
                              : (_) => controller.selectedTemplate.value = tpl,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      controller.selectedTemplate.value.description,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),

                    TextField(
                      controller: controller.additionalNotesCtrl,
                      maxLines: 2,
                      minLines: 1,
                      decoration: const InputDecoration(
                        labelText:
                            'Constantes ou notes cliniques non dictées (ex: TA 13/8, FC 72, Poids 68kg)',
                        prefixIcon: Icon(Icons.monitor_heart_outlined),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // 2. Zone centrale d'enregistrement vocal
              Container(
                padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: controller.isRecording.value
                        ? (controller.isPaused.value
                            ? AppColors.warning
                            : AppColors.danger)
                        : AppColors.border,
                    width: controller.isRecording.value ? 1.8 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: !controller.isRecording.value
                            ? AppColors.primaryLight.withValues(alpha: 0.7)
                            : (controller.isPaused.value
                                ? AppColors.warning.withValues(alpha: 0.15)
                                : AppColors.aiCyan.withValues(alpha: 0.15)),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            !controller.isRecording.value
                                ? Icons.verified_user_outlined
                                : (controller.isPaused.value
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.graphic_eq_rounded),
                            size: 15,
                            color: !controller.isRecording.value
                                ? AppColors.primaryDark
                                : (controller.isPaused.value
                                    ? AppColors.warning
                                    : AppColors.aiCyan),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            !controller.isRecording.value
                                ? 'Prêt à écouter la consultation'
                                : (controller.isPaused.value
                                    ? 'Consultation en pause (Écran maintenu actif)'
                                    : 'Écoute IA en cours (Écran maintenu actif)'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: !controller.isRecording.value
                                  ? AppColors.primaryDark
                                  : (controller.isPaused.value
                                      ? AppColors.warning
                                      : AppColors.aiCyan),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      controller.formattedDuration,
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w600,
                        color: controller.isRecording.value
                            ? AppColors.textPrimary
                            : AppColors.textSecondary.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (!controller.isRecording.value) ...[
                      GestureDetector(
                        onTap: controller.startRecording,
                        child: Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.22),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.mic_rounded,
                            size: 46,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Démarrer l\'écoute de la consultation',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Le compte-rendu sera structuré en texte médical sobre et rattaché au dossier patient.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: controller.cancelRecording,
                            icon: const Icon(Icons.delete_outline_rounded, size: 20),
                            label: const Text('Annuler'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textSecondary,
                              side: const BorderSide(color: AppColors.border),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: controller.togglePauseResume,
                            icon: Icon(
                              controller.isPaused.value
                                  ? Icons.play_arrow_rounded
                                  : Icons.pause_rounded,
                            ),
                            label: Text(
                              controller.isPaused.value ? 'Reprendre' : 'Pause',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.warning,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 13,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: controller.stopAndAnalyze,
                          icon: const Icon(Icons.assignment_turned_in_outlined),
                          label: const Text(
                            'Terminer et générer le compte-rendu',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  Get.to(
                    () => PrescriptionScreen(
                      patient: controller.selectedPatient.value,
                      initialPatientName: controller.patientNameCtrl.text.trim(),
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_2_rounded, color: AppColors.primary),
                label: const Text(
                  'Rédiger une e-Ordonnance directement',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReviewView(BuildContext context, CopilotController controller) {
    final report = controller.currentReport.value!;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.primaryDark,
                      size: 26,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Compte-rendu généré (${report.specialty})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const Text(
                            'Relisez, rattachez au patient si besoin, puis exportez en PDF ou copiez.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _buildPatientSelectorCard(context, controller),
              const SizedBox(height: 14),
              TextField(
                controller: controller.reportTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Titre du document',
                  prefixIcon: Icon(Icons.description_outlined),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller.reportTextCtrl,
                maxLines: 18,
                minLines: 10,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
                decoration: const InputDecoration(
                  alignLabelWithHint: true,
                  labelText: 'Contenu du compte-rendu médical (modifiable)',
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () {
                  final updatedReport = report.copyWith(
                    title: controller.reportTitleCtrl.text.trim().isNotEmpty
                        ? controller.reportTitleCtrl.text.trim()
                        : report.title,
                    reportText: controller.reportTextCtrl.text,
                    patientId: controller.selectedPatient.value?.id ?? report.patientId,
                    patientName: controller.selectedPatient.value?.fullName ??
                        (controller.patientNameCtrl.text.trim().isNotEmpty
                            ? controller.patientNameCtrl.text.trim()
                            : report.patientName),
                  );
                  Get.to(
                    () => PrescriptionScreen(
                      report: updatedReport,
                      patient: controller.selectedPatient.value,
                      initialPatientName: controller.patientNameCtrl.text.trim(),
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_2_rounded),
                label: const Text('Générer / Signer l\'e-Ordonnance'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: controller.exportOrPrintPdf,
                      icon: const Icon(Icons.picture_as_pdf_rounded),
                      label: const Text('PDF / Imprimer'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: controller.sharePdf,
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Partager PDF'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: controller.copyCurrentReport,
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copier le texte'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: controller.saveEditedReport,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Enregistrer modifs'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: controller.startNewConsultation,
                icon: const Icon(Icons.mic_none_rounded),
                label: const Text('Démarrer une nouvelle consultation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
