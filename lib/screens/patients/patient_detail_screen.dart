import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:nb_utils/nb_utils.dart';
import '../../models/copilot_report_model.dart';
import '../../models/patient_model.dart';
import '../../services/pdf_service.dart';
import '../../services/prescription_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../copilot/copilot_controller.dart';
import '../history/history_controller.dart';
import '../home_shell.dart';
import '../prescription/prescription_screen.dart';
import 'patients_controller.dart';

class PatientDetailScreen extends StatelessWidget {
  final PatientItem patient;

  const PatientDetailScreen({super.key, required this.patient});

  @override
  Widget build(BuildContext context) {
    final PatientsController controller = Get.find<PatientsController>();
    final HistoryController historyController = Get.put(HistoryController());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dossier Patient & Consultations'),
        actions: [
          IconButton(
            tooltip: 'Modifier la fiche patient',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              final latest = StorageService.to.patients
                      .firstWhereOrNull((p) => p.id == patient.id) ??
                  patient;
              controller.showAddOrEditPatientDialog(context, existing: latest);
            },
          ),
          IconButton(
            tooltip: 'Supprimer le dossier patient',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () {
              showConfirmDialogCustom(
                context,
                title: 'Supprimer la fiche de ${patient.fullName} ?',
                subTitle:
                    'Les comptes-rendus resteront accessibles dans l\'historique général.',
                dialogType: DialogType.DELETE,
                onAccept: (_) async {
                  await controller.deletePatient(patient);
                  Get.back();
                },
              );
            },
          ),
        ],
      ),
      body: Obx(() {
        final currentPatient = StorageService.to.patients
                .firstWhereOrNull((p) => p.id == patient.id) ??
            patient;
        final patientReports = controller.getReportsForPatient(currentPatient);
        final patientPrescriptions =
            PrescriptionService.to.forPatient(currentPatient.id);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Carte d'identité du patient
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: AppColors.primaryLight,
                              child: Text(
                                currentPatient.initials,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    currentPatient.fullName,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    currentPatient.summarySubtitle.isNotEmpty
                                        ? currentPatient.summarySubtitle
                                        : 'Dossier créé le ${currentPatient.createdAt}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (currentPatient.medicalBackground
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Antécédents / Terrain / Traitements habituels :',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  currentPatient.medicalBackground,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.textPrimary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),

                        // Bouton Nouvelle Consultation IA pour ce patient
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final copilot = Get.find<CopilotController>();
                                  copilot.selectPatientForConsultation(
                                    currentPatient,
                                  );
                                  Get.back();
                                  if (Get.isRegistered<HomeShellController>()) {
                                    Get.find<HomeShellController>().changeTab(0);
                                  }
                                },
                                icon: const Icon(Icons.mic_rounded),
                                label: const Text(
                                  'Consultation IA',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.accent,
                                ),
                                onPressed: () {
                                  Get.to(
                                    () => PrescriptionScreen(
                                      patient: currentPatient,
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.qr_code_2_rounded),
                                label: const Text('e-Ordonnance'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _showAttachExistingReportDialog(
                                  context,
                                  controller,
                                  historyController,
                                  currentPatient,
                                ),
                                icon: const Icon(Icons.link_rounded, size: 18),
                                label: const Text('Rattacher un CR'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _showAttachPrescriptionDialog(
                                  context,
                                  currentPatient,
                                ),
                                icon: const Icon(Icons.medication_outlined, size: 18),
                                label: const Text('Rattacher ordonnance'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // e-Ordonnances liées à ce patient
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'e-Ordonnances (${patientPrescriptions.length})',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (patientPrescriptions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        'Aucune e-ordonnance rattachée à ce patient pour le moment.',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    )
                  else
                    ...patientPrescriptions.map((rx) {
                      final rxDate = DateFormat('dd/MM/yyyy').format(rx.createdAt);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: ListTile(
                          onTap: () => Get.to(
                            () => PrescriptionScreen(existingPrescription: rx),
                          ),
                          leading: const Icon(
                            Icons.qr_code_2_rounded,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            'Ordonnance ${rx.shortCode} (${rx.items.length} méd.)',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          subtitle: Text(
                            'Le $rxDate • ${rx.statusLabel}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                      );
                    }),
                  const SizedBox(height: 22),

                  // 2. Liste des comptes-rendus du patient
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Comptes-rendus de consultation (${patientReports.length})',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (patientReports.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            size: 46,
                            color: AppColors.textSecondary,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Aucun compte-rendu rattaché à ce patient',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Cliquez sur "Nouvelle Consultation IA pour ce patient" ou rattachez un compte-rendu existant.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: patientReports.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final report = patientReports[index];
                        return _buildPatientReportCard(
                          context,
                          historyController,
                          report,
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPatientReportCard(
    BuildContext context,
    HistoryController historyController,
    CopilotReportItem report,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openReportEditorModal(context, historyController, report),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      report.specialty,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  Text(
                    report.formattedDate,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                report.title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                report.reportText,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: report.reportText),
                      );
                      toast('Copié !');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copier'),
                  ),
                  TextButton.icon(
                    onPressed: () => PdfService.previewAndPrint(
                      practitioner: StorageService.to.practitioner.value,
                      report: report,
                    ),
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                    label: const Text('PDF'),
                  ),
                  TextButton.icon(
                    onPressed: () => PdfService.shareReportPdf(
                      practitioner: StorageService.to.practitioner.value,
                      report: report,
                    ),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('Partager'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openReportEditorModal(
    BuildContext context,
    HistoryController historyController,
    CopilotReportItem report,
  ) {
    final editCtrl = TextEditingController(text: report.reportText);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.85,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight.withValues(alpha: 0.4),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        report.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: editCtrl,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: const InputDecoration(
                      labelText: 'Compte-rendu médical',
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final updated =
                              report.copyWith(reportText: editCtrl.text);
                          await StorageService.to.saveLocalReport(updated);
                          await historyController.loadReports();
                          await PdfService.previewAndPrint(
                            practitioner: StorageService.to.practitioner.value,
                            report: updated,
                          );
                        },
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        label: const Text('Exporter PDF'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final updated =
                              report.copyWith(reportText: editCtrl.text);
                          await StorageService.to.saveLocalReport(updated);
                          await historyController.loadReports();
                          await PdfService.shareReportPdf(
                            practitioner: StorageService.to.practitioner.value,
                            report: updated,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                        ),
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Partager PDF'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAttachExistingReportDialog(
    BuildContext context,
    PatientsController controller,
    HistoryController historyController,
    PatientItem currentPatient,
  ) {
    final all = historyController.allReports;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        if (all.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Text(
              'Aucun compte-rendu dans l\'historique.',
              textAlign: TextAlign.center,
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Choisissez un compte-rendu à rattacher à ${currentPatient.fullName}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: all.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final r = all[index];
                  return ListTile(
                    title: Text(
                      r.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('${r.specialty} • ${r.formattedDate}'),
                    trailing: const Icon(
                      Icons.add_link_rounded,
                      color: AppColors.primary,
                    ),
                    onTap: () async {
                      await controller.attachReportToPatient(r, currentPatient);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAttachPrescriptionDialog(
    BuildContext context,
    PatientItem currentPatient,
  ) {
    final all = PrescriptionService.to.prescriptions
        .where((p) => p.patientId != currentPatient.id)
        .toList();
    if (all.isEmpty) {
      toast('Aucune autre e-ordonnance disponible à rattacher.');
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Rattacher une e-ordonnance à ${currentPatient.fullName}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: all.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final rx = all[index];
                  final rxDate = DateFormat('dd/MM/yyyy').format(rx.createdAt);
                  return ListTile(
                    title: Text(
                      '${rx.shortCode} • ${rx.patientName}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('Le $rxDate • ${rx.items.length} médicament(s)'),
                    trailing: const Icon(
                      Icons.add_link_rounded,
                      color: AppColors.primary,
                    ),
                    onTap: () async {
                      await PrescriptionService.to.linkPrescriptionToPatient(
                        rx.id,
                        currentPatient,
                      );
                      toast('Ordonnance ${rx.shortCode} rattachée au patient');
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
