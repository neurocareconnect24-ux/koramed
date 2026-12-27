import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../configs.dart';
import '../../models/copilot_report_model.dart';
import '../../models/patient_model.dart';
import '../../services/api_service.dart';
import '../../services/pdf_service.dart';
import '../../services/storage_service.dart';
import '../history/history_controller.dart';
import '../patients/patients_controller.dart';
import '../subscription/subscription_screen.dart';

class CopilotController extends GetxController {
  final AudioRecorder record = AudioRecorder();

  final RxBool isRecording = false.obs;
  final RxBool isPaused = false.obs;
  final RxBool isAnalyzing = false.obs;
  final RxInt elapsedSeconds = 0.obs;

  Timer? _timer;
  String? audioPath;

  final Rx<MedicalSpecialtyItem> selectedSpecialty = kMedicalSpecialties.first.obs;
  final Rx<ReportTemplateItem> selectedTemplate = kReportTemplates.first.obs;

  /// Patient sélectionné ou rattaché à la consultation en cours
  final Rxn<PatientItem> selectedPatient = Rxn<PatientItem>();

  final TextEditingController patientNameCtrl = TextEditingController();
  final TextEditingController additionalNotesCtrl = TextEditingController();
  final TextEditingController reportTitleCtrl = TextEditingController();
  final TextEditingController reportTextCtrl = TextEditingController();

  final Rxn<CopilotReportItem> currentReport = Rxn<CopilotReportItem>();

  @override
  void onInit() {
    super.onInit();
    syncFromPractitionerProfile();
    ever(StorageService.to.practitioner, (_) => syncFromPractitionerProfile());
  }

  void syncFromPractitionerProfile() {
    final profile = StorageService.to.practitioner.value;
    final foundSpec = kMedicalSpecialties.firstWhere(
      (s) => s.id == profile.specialtyId || s.label == profile.specialtyLabel,
      orElse: () => kMedicalSpecialties.first,
    );
    selectedSpecialty.value = foundSpec;

    final foundTemplate = kReportTemplates.firstWhere(
      (t) => t.id == profile.defaultReportType,
      orElse: () => kReportTemplates.first,
    );
    selectedTemplate.value = foundTemplate;
  }

  void selectPatientForConsultation(PatientItem patient) {
    selectedPatient.value = patient;
    patientNameCtrl.text = patient.fullName;
  }

  void clearSelectedPatient() {
    selectedPatient.value = null;
    patientNameCtrl.clear();
  }

  Future<void> pickOrCreatePatient(BuildContext context) async {
    final patientsCtrl = Get.put(PatientsController());
    final picked = await patientsCtrl.showSelectPatientSheet(context);
    if (picked != null) {
      selectPatientForConsultation(picked);
      if (currentReport.value != null) {
        await saveEditedReport();
      }
    }
  }

  String get formattedDuration {
    final minutes = (elapsedSeconds.value ~/ 60).toString().padLeft(2, '0');
    final seconds = (elapsedSeconds.value % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isRecording.value && !isPaused.value) {
        elapsedSeconds.value++;
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> startRecording() async {
    if (!StorageService.to.canGenerateReport) {
      toast('Votre quota gratuit est atteint. Choisissez un forfait ConsultIA Pro.');
      Get.to(() => const SubscriptionScreen());
      return;
    }
    try {
      if (await record.hasPermission()) {
        final dir = await getApplicationDocumentsDirectory();
        audioPath =
            '${dir.path}/consultia_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await record.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: audioPath!,
        );
        elapsedSeconds.value = 0;
        isPaused.value = false;
        isRecording.value = true;
        currentReport.value = null;
        _startTimer();

        try {
          await WakelockPlus.enable();
        } catch (_) {}
      } else {
        toast('Permission microphone refusée. Veuillez l\'activer dans les paramètres.');
      }
    } catch (e) {
      toast('Impossible de démarrer le microphone : $e');
    }
  }

  Future<void> togglePauseResume() async {
    if (!isRecording.value) return;
    try {
      if (isPaused.value) {
        await record.resume();
        isPaused.value = false;
        toast('Écoute reprise');
      } else {
        await record.pause();
        isPaused.value = true;
        toast('Enregistrement mis en pause');
      }
    } catch (e) {
      toast('Erreur pause/reprise : $e');
    }
  }

  Future<void> cancelRecording() async {
    try {
      await record.stop();
    } catch (_) {}
    _stopTimer();
    isRecording.value = false;
    isPaused.value = false;
    elapsedSeconds.value = 0;
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    toast('Enregistrement annulé');
  }

  Future<void> stopAndAnalyze() async {
    try {
      final path = await record.stop();
      _stopTimer();
      isRecording.value = false;
      isPaused.value = false;
      try {
        await WakelockPlus.disable();
      } catch (_) {}

      final effectivePath = path ?? audioPath;
      if (effectivePath != null && File(effectivePath).existsSync()) {
        await analyzeAudioFile(File(effectivePath));
      } else {
        toast('Fichier audio introuvable.');
      }
    } catch (e) {
      toast('Erreur lors de l\'arrêt : $e');
    }
  }

  Future<void> analyzeAudioFile(File file) async {
    isAnalyzing.value = true;
    try {
      final profile = StorageService.to.practitioner.value;
      final specLabel = selectedSpecialty.value.id == profile.specialtyId &&
              profile.specialtyLabel.isNotEmpty
          ? profile.specialtyLabel
          : selectedSpecialty.value.label;

      // Si un nom de patient a été saisi sans dossier sélectionné, on crée/rattache automatiquement la fiche patient
      PatientItem? patient = selectedPatient.value;
      final typedName = patientNameCtrl.text.trim();
      if (patient == null && typedName.isNotEmpty) {
        patient = await StorageService.to.findOrCreatePatientByName(typedName);
        selectedPatient.value = patient;
      }

      // Enrichir les notes cliniques avec les antécédents connus du patient
      final combinedNotesParts = <String>[];
      if (patient != null && patient.medicalBackground.trim().isNotEmpty) {
        combinedNotesParts.add(
          'Antécédents/Terrain du patient (${patient.fullName}${patient.birthDateOrAge.isNotEmpty ? ", ${patient.birthDateOrAge}" : ""}) : ${patient.medicalBackground.trim()}',
        );
      }
      if (additionalNotesCtrl.text.trim().isNotEmpty) {
        combinedNotesParts.add(additionalNotesCtrl.text.trim());
      }

      final report = await ApiService.analyzeConsultationAudio(
        audioFile: file,
        specialtyLabel: specLabel,
        specialtyPromptHint: selectedSpecialty.value.defaultPromptHint,
        reportTypeId: selectedTemplate.value.id,
        reportTypeLabel: selectedTemplate.value.shortLabel,
        structurePrompt: selectedTemplate.value.structurePrompt,
        patientId: patient?.id,
        patientName: patient?.fullName ?? typedName,
        additionalNotes: combinedNotesParts.join('\n'),
      );

      currentReport.value = report;
      reportTitleCtrl.text = report.title;
      reportTextCtrl.text = report.reportText;

      await StorageService.to.consumeConsultationCredit();

      if (Get.isRegistered<HistoryController>()) {
        Get.find<HistoryController>().loadReports();
      }
    } catch (e) {
      toast(e.toString());
    } finally {
      isAnalyzing.value = false;
    }
  }

  Future<void> saveEditedReport() async {
    final current = currentReport.value;
    if (current == null) return;

    PatientItem? patient = selectedPatient.value;
    final typedName = patientNameCtrl.text.trim();
    if (patient == null && typedName.isNotEmpty) {
      patient = await StorageService.to.findOrCreatePatientByName(typedName);
      selectedPatient.value = patient;
    }

    final updated = current.copyWith(
      title: reportTitleCtrl.text.trim().isNotEmpty
          ? reportTitleCtrl.text.trim()
          : current.title,
      patientId: patient?.id ?? current.patientId,
      patientName: patient?.fullName ?? typedName,
      reportText: reportTextCtrl.text,
    );
    currentReport.value = updated;
    await StorageService.to.saveLocalReport(updated);
    if (Get.isRegistered<HistoryController>()) {
      Get.find<HistoryController>().loadReports();
    }
    toast('Compte-rendu enregistré et rattaché au patient');
  }

  Future<void> copyCurrentReport() async {
    await Clipboard.setData(ClipboardData(text: reportTextCtrl.text));
    toast('Compte-rendu copié dans le presse-papier !');
  }

  Future<void> exportOrPrintPdf() async {
    await saveEditedReport();
    final report = currentReport.value;
    if (report == null) return;
    await PdfService.previewAndPrint(
      practitioner: StorageService.to.practitioner.value,
      report: report,
    );
  }

  Future<void> sharePdf() async {
    await saveEditedReport();
    final report = currentReport.value;
    if (report == null) return;
    await PdfService.shareReportPdf(
      practitioner: StorageService.to.practitioner.value,
      report: report,
    );
  }

  void startNewConsultation() {
    currentReport.value = null;
    selectedPatient.value = null;
    patientNameCtrl.clear();
    additionalNotesCtrl.clear();
    reportTitleCtrl.clear();
    reportTextCtrl.clear();
    elapsedSeconds.value = 0;
  }

  @override
  void onClose() {
    _stopTimer();
    record.dispose();
    patientNameCtrl.dispose();
    additionalNotesCtrl.dispose();
    reportTitleCtrl.dispose();
    reportTextCtrl.dispose();
    super.onClose();
  }
}
