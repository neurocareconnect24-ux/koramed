import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:nb_utils/nb_utils.dart';
import '../../models/copilot_report_model.dart';
import '../../models/patient_model.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../history/history_controller.dart';

class PatientsController extends GetxController {
  final RxString searchQuery = ''.obs;
  final TextEditingController searchCtrl = TextEditingController();

  List<PatientItem> get filteredPatients {
    final q = searchQuery.value.trim().toLowerCase();
    final list = StorageService.to.patients;
    if (q.isEmpty) return list;
    return list.where((p) {
      return p.fullName.toLowerCase().contains(q) ||
          p.phone.toLowerCase().contains(q) ||
          p.medicalBackground.toLowerCase().contains(q);
    }).toList();
  }

  /// Retourne tous les comptes-rendus rattachés à un patient (par ID ou par nom)
  List<CopilotReportItem> getReportsForPatient(PatientItem patient) {
    final List<CopilotReportItem> source = Get.isRegistered<HistoryController>()
        ? Get.find<HistoryController>().allReports
        : StorageService.to.getLocalReports();

    final pName = patient.fullName.trim().toLowerCase();
    return source.where((r) {
      if (r.patientId != null && r.patientId == patient.id) {
        return true;
      }
      if (r.patientName != null &&
          r.patientName!.trim().toLowerCase() == pName &&
          pName.isNotEmpty) {
        return true;
      }
      return false;
    }).toList();
  }

  Future<void> attachReportToPatient(
    CopilotReportItem report,
    PatientItem patient,
  ) async {
    final updated = report.copyWith(
      patientId: patient.id,
      patientName: patient.fullName,
    );
    await StorageService.to.saveLocalReport(updated);
    if (Get.isRegistered<HistoryController>()) {
      await Get.find<HistoryController>().loadReports();
    }
    toast('Compte-rendu rattaché à ${patient.fullName}');
  }

  Future<void> deletePatient(PatientItem patient) async {
    await StorageService.to.deletePatient(patient.id);
    toast('Dossier patient supprimé');
  }

  /// Affiche une boîte de dialogue pour créer ou modifier un patient
  Future<PatientItem?> showAddOrEditPatientDialog(
    BuildContext context, {
    PatientItem? existing,
  }) async {
    final firstNameCtrl = TextEditingController(text: existing?.firstName ?? '');
    final lastNameCtrl = TextEditingController(text: existing?.lastName ?? '');
    final ageCtrl = TextEditingController(text: existing?.birthDateOrAge ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final bgCtrl = TextEditingController(text: existing?.medicalBackground ?? '');
    String gender = existing?.gender ?? '';
    final formKey = GlobalKey<FormState>();

    return showDialog<PatientItem>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.person_add_alt_1_rounded,
                      color: AppColors.primaryDark,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      existing == null ? 'Nouveau Patient' : 'Modifier le Patient',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 440,
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: firstNameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Prénom *',
                                ),
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? 'Requis'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: lastNameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Nom *',
                                ),
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? 'Requis'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: ageCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Âge ou Date naiss.',
                                  hintText: 'ex: 42 ans',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: gender,
                                decoration: const InputDecoration(
                                  labelText: 'Sexe',
                                ),
                                items: const [
                                  DropdownMenuItem(value: '', child: Text('Non précisé')),
                                  DropdownMenuItem(value: 'F', child: Text('Femme')),
                                  DropdownMenuItem(value: 'M', child: Text('Homme')),
                                ],
                                onChanged: (val) {
                                  setState(() => gender = val ?? '');
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Téléphone (Optionnel)',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: bgCtrl,
                          maxLines: 3,
                          minLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Antécédents / Allergies / Traitement habituel',
                            hintText: 'Ces éléments aideront l\'IA lors des consultations',
                            alignLabelWithHint: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final item = PatientItem(
                      id: existing?.id ??
                          'pat_${DateTime.now().millisecondsSinceEpoch}',
                      firstName: firstNameCtrl.text.trim(),
                      lastName: lastNameCtrl.text.trim(),
                      birthDateOrAge: ageCtrl.text.trim(),
                      gender: gender,
                      phone: phoneCtrl.text.trim(),
                      medicalBackground: bgCtrl.text.trim(),
                      createdAt: existing?.createdAt ??
                          DateFormat('dd/MM/yyyy').format(DateTime.now()),
                    );
                    await StorageService.to.savePatient(item);
                    if (ctx.mounted) Navigator.of(ctx).pop(item);
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Sélecteur rapide d'un patient (BottomSheet)
  Future<PatientItem?> showSelectPatientSheet(BuildContext context) async {
    final filterCtrl = TextEditingController();
    String localQuery = '';

    return showModalBottomSheet<PatientItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            final all = StorageService.to.patients;
            final filtered = localQuery.isEmpty
                ? all
                : all
                    .where((p) =>
                        p.fullName.toLowerCase().contains(localQuery.toLowerCase()) ||
                        p.phone.toLowerCase().contains(localQuery.toLowerCase()))
                    .toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.75,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.35),
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.people_alt_rounded,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Sélectionner ou créer un patient',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final created =
                                await showAddOrEditPatientDialog(ctx);
                            if (created != null && ctx.mounted) {
                              Navigator.of(ctx).pop(created);
                            }
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Nouveau'),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: TextField(
                      controller: filterCtrl,
                      onChanged: (v) => setState(() => localQuery = v),
                      decoration: const InputDecoration(
                        hintText: 'Rechercher un patient par nom ou téléphone...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Aucun patient trouvé',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final created =
                                        await showAddOrEditPatientDialog(ctx);
                                    if (created != null && ctx.mounted) {
                                      Navigator.of(ctx).pop(created);
                                    }
                                  },
                                  icon: const Icon(Icons.person_add_alt_1_rounded),
                                  label: const Text('Créer un nouveau dossier patient'),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final p = filtered[index];
                              final count = getReportsForPatient(p).length;
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.primaryLight,
                                  child: Text(
                                    p.initials,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  p.fullName,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(
                                  p.summarySubtitle.isNotEmpty
                                      ? p.summarySubtitle
                                      : 'Dossier créé le ${p.createdAt}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Text(
                                    '$count CR',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                onTap: () => Navigator.of(ctx).pop(p),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void onClose() {
    searchCtrl.dispose();
    super.onClose();
  }
}
