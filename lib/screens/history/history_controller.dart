import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import '../../models/copilot_report_model.dart';
import '../../services/api_service.dart';
import '../../services/pdf_service.dart';
import '../../services/storage_service.dart';

class HistoryController extends GetxController {
  final RxList<CopilotReportItem> allReports = <CopilotReportItem>[].obs;
  final RxBool isLoading = false.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedSpecialtyFilter = 'Toutes'.obs;

  final TextEditingController searchCtrl = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    loadReports();
  }

  List<String> get availableSpecialties {
    final set = <String>{'Toutes'};
    for (final r in allReports) {
      if (r.specialty.trim().isNotEmpty) {
        set.add(r.specialty.trim());
      }
    }
    return set.toList();
  }

  List<CopilotReportItem> get filteredReports {
    final q = searchQuery.value.trim().toLowerCase();
    final spec = selectedSpecialtyFilter.value;
    return allReports.where((report) {
      final matchesSpec = spec == 'Toutes' || report.specialty == spec;
      if (!matchesSpec) return false;
      if (q.isEmpty) return true;
      return report.title.toLowerCase().contains(q) ||
          (report.patientName?.toLowerCase().contains(q) ?? false) ||
          report.reportText.toLowerCase().contains(q) ||
          report.specialty.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> loadReports() async {
    isLoading.value = true;
    try {
      final list = await ApiService.fetchReports();
      allReports.assignAll(list);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteReport(int id) async {
    await ApiService.deleteReport(id);
    allReports.removeWhere((r) => r.id == id);
    toast('Compte-rendu supprimé');
  }

  Future<void> copyReport(CopilotReportItem report) async {
    await Clipboard.setData(ClipboardData(text: report.reportText));
    toast('Texte copié dans le presse-papier !');
  }

  Future<void> exportPdf(CopilotReportItem report) async {
    await PdfService.previewAndPrint(
      practitioner: StorageService.to.practitioner.value,
      report: report,
    );
  }

  Future<void> sharePdf(CopilotReportItem report) async {
    await PdfService.shareReportPdf(
      practitioner: StorageService.to.practitioner.value,
      report: report,
    );
  }

  @override
  void onClose() {
    searchCtrl.dispose();
    super.onClose();
  }
}
