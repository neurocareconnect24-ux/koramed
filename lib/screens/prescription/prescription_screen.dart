import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../models/copilot_report_model.dart';
import '../../models/patient_model.dart';
import '../../models/prescription_model.dart';
import '../../services/pdf_service.dart';
import '../../services/prescription_extractor.dart';
import '../../services/prescription_service.dart';
import '../../services/signature_auth_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../patients/patients_controller.dart';

class PrescriptionScreen extends StatefulWidget {
  final CopilotReportItem? report;
  final PatientItem? patient;
  final String? initialPatientName;
  final Prescription? existingPrescription;

  const PrescriptionScreen({
    super.key,
    this.report,
    this.patient,
    this.initialPatientName,
    this.existingPrescription,
  });

  @override
  State<PrescriptionScreen> createState() => _PrescriptionScreenState();
}

class _PrescriptionScreenState extends State<PrescriptionScreen> {
  late final TextEditingController _patientNameCtrl;
  late final TextEditingController _patientAgeCtrl;

  PatientItem? _selectedPatient;
  List<PrescriptionItem> _draftItems = [];
  Prescription? _signedPrescription;
  bool _isSigning = false;
  bool _showPdfPreview = false;

  @override
  void initState() {
    super.initState();

    final existing = widget.existingPrescription ??
        (widget.report != null
            ? PrescriptionService.to.findByReport(widget.report!.id)
            : null);

    _signedPrescription = existing;

    if (widget.patient != null) {
      _selectedPatient = widget.patient;
    } else if (existing?.patientId != null && existing!.patientId!.isNotEmpty) {
      _selectedPatient = StorageService.to.patients
          .firstWhereOrNull((p) => p.id == existing.patientId);
    }

    final defaultName = existing?.patientName ??
        _selectedPatient?.fullName ??
        widget.initialPatientName ??
        widget.report?.patientName ??
        '';
    final defaultAge = existing != null
        ? (existing.patientAge > 0 ? existing.patientAge.toString() : '')
        : (_selectedPatient?.birthDateOrAge ?? '');

    _patientNameCtrl = TextEditingController(text: defaultName);
    _patientAgeCtrl = TextEditingController(text: defaultAge);

    if (existing != null) {
      _draftItems = List<PrescriptionItem>.from(existing.items);
    } else if (widget.report != null) {
      _draftItems = PrescriptionExtractor.extract(widget.report!.reportText);
      if (_draftItems.isEmpty) {
        _draftItems = [PrescriptionExtractor.empty()];
      }
    } else {
      _draftItems = [PrescriptionExtractor.empty()];
    }
  }

  @override
  void dispose() {
    _patientNameCtrl.dispose();
    _patientAgeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPatientFromList() async {
    final patientsCtrl = Get.put(PatientsController());
    final picked = await patientsCtrl.showSelectPatientSheet(context);
    if (picked != null) {
      setState(() {
        _selectedPatient = picked;
        _patientNameCtrl.text = picked.fullName;
        if (picked.birthDateOrAge.trim().isNotEmpty) {
          _patientAgeCtrl.text = picked.birthDateOrAge;
        }
      });
    }
  }

  Future<void> _linkSignedPrescriptionToPatient() async {
    final signed = _signedPrescription;
    if (signed == null) return;
    final patientsCtrl = Get.put(PatientsController());
    final picked = await patientsCtrl.showSelectPatientSheet(context);
    if (picked != null) {
      await PrescriptionService.to.linkPrescriptionToPatient(signed.id, picked);
      setState(() {
        _selectedPatient = picked;
        _signedPrescription = signed.copyWith(
          patientId: picked.id,
          patientPhone: picked.phone,
        );
      });
      toast('Ordonnance liée au dossier de ${picked.fullName}');
    }
  }

  void _clearSelectedPatient() {
    setState(() {
      _selectedPatient = null;
      _patientNameCtrl.clear();
      _patientAgeCtrl.clear();
    });
  }

  void _addLine() {
    setState(() {
      _draftItems.add(PrescriptionExtractor.empty());
    });
    // Ouvre directement le dialogue d'édition pour une saisie en moins de 30s
    _openEditItemDialog(_draftItems.length - 1);
  }

  void _removeLine(int index) {
    setState(() {
      _draftItems.removeAt(index);
    });
  }

  void _reExtractFromReport() {
    if (widget.report == null) return;
    final extracted = PrescriptionExtractor.extract(widget.report!.reportText);
    setState(() {
      _draftItems = extracted.isNotEmpty
          ? extracted
          : [PrescriptionExtractor.empty()];
    });
    toast(
      extracted.isNotEmpty
          ? '${extracted.length} médicament(s) extrait(s) du compte-rendu'
          : 'Aucun médicament détecté automatiquement, ajoutez manuellement.',
    );
  }

  Future<void> _signPrescription() async {
    if (_isSigning) return;

    // Demande de confirmation biométrique ou Code PIN praticien avant signature
    final confirmed = await SignatureAuthService.confirmPractitionerIdentity(context);
    if (!confirmed) return;

    setState(() => _isSigning = true);
    try {
      // Si un nom a été saisi sans patient sélectionné, on le rattache/crée dans le gestionnaire de patients
      PatientItem? linkedPatient = _selectedPatient;
      final typedName = _patientNameCtrl.text.trim();
      if (linkedPatient == null && typedName.isNotEmpty) {
        linkedPatient = await StorageService.to.findOrCreatePatientByName(typedName);
        _selectedPatient = linkedPatient;
      }

      final result = await PrescriptionService.to.signAndSave(
        practitioner: StorageService.to.practitioner.value,
        patientName: typedName,
        rawPatientAge: _patientAgeCtrl.text,
        draftItems: _draftItems,
        patient: linkedPatient,
        reportId: widget.report?.id,
      );
      setState(() {
        _signedPrescription = result.prescription;
      });
      if (result.synced) {
        toast('Ordonnance signée et synchronisée avec le réseau pharmacie');
      } else {
        toast(result.syncError ?? 'Erreur de synchronisation Firestore');
      }
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _isSigning = false);
    }
  }

  Future<void> _retrySync() async {
    final current = _signedPrescription;
    if (current == null || _isSigning) return;
    setState(() => _isSigning = true);
    try {
      final res = await PrescriptionService.to.retrySync(current);
      setState(() => _signedPrescription = res.prescription);
      if (res.synced) {
        toast('Ordonnance signée et synchronisée avec le réseau pharmacie');
      } else {
        toast(res.syncError ?? 'Erreur de synchronisation Firestore');
      }
    } finally {
      if (mounted) setState(() => _isSigning = false);
    }
  }

  Future<void> _openEditItemDialog(int index) async {
    final item = _draftItems[index];
    final nameCtrl = TextEditingController(text: item.medicationName);
    final dosageCtrl = TextEditingController(text: item.dosage);
    final instrCtrl = TextEditingController(text: item.instructions);
    final qspCtrl = TextEditingController(text: item.qsp);
    int qty = item.quantity;
    bool isRenewable = item.isRenewable;
    int renewalsCount = item.renewalsCount;

    final saved = await showDialog<PrescriptionItem>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            item.medicationName.isEmpty
                ? 'Ajouter un médicament'
                : 'Modifier le médicament',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Médicament (DCI ou nom commercial) *',
                    hintText: 'Ex: Amoxicilline',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: dosageCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Dosage',
                    hintText: 'Ex: 500 mg, 1 g, 100 UI...',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: instrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Posologie et durée',
                    hintText: 'Ex: 1 comprimé matin et soir pendant 7 jours',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qspCtrl,
                  decoration: const InputDecoration(
                    labelText: 'QSP (Quantité Suffisante Pour)',
                    hintText: 'Ex: 7 jours, 1 mois, 3 mois...',
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ['7 jours', '15 jours', '1 mois', '3 mois'].map((preset) {
                    return ActionChip(
                      label: Text('QSP $preset', style: const TextStyle(fontSize: 11.5)),
                      onPressed: () {
                        setDialogState(() {
                          qspCtrl.text = preset;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Quantité (boîtes / flacons)',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                    ),
                    Row(
                      children: [
                        IconButton(
                          onPressed: qty > 1
                              ? () => setDialogState(() => qty--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '$qty',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          onPressed: () => setDialogState(() => qty++),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Traitement renouvelable',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isRenewable
                        ? 'Renouvelable $renewalsCount fois'
                        : 'Non renouvelable',
                    style: const TextStyle(fontSize: 12),
                  ),
                  activeThumbColor: AppColors.accent,
                  value: isRenewable,
                  onChanged: (val) => setDialogState(() => isRenewable = val),
                ),
                if (isRenewable)
                  Wrap(
                    spacing: 8,
                    children: [1, 2, 3, 6].map((count) {
                      final selected = renewalsCount == count;
                      return ChoiceChip(
                        label: Text('$count fois'),
                        selected: selected,
                        selectedColor: AppColors.primaryLight,
                        onSelected: (_) => setDialogState(() => renewalsCount = count),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) {
                  toast('Indiquez le nom du médicament');
                  return;
                }
                Navigator.of(ctx).pop(
                  item.copyWith(
                    medicationName: nameCtrl.text.trim(),
                    dosage: dosageCtrl.text.trim(),
                    instructions: instrCtrl.text.trim(),
                    qsp: qspCtrl.text.trim(),
                    quantity: qty,
                    isRenewable: isRenewable,
                    renewalsCount: renewalsCount,
                    status: PrescriptionItemStatus.pending,
                  ),
                );
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    dosageCtrl.dispose();
    instrCtrl.dispose();
    qspCtrl.dispose();

    if (saved != null) {
      setState(() {
        _draftItems[index] = saved;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final signed = _signedPrescription;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          signed != null ? 'e-Ordonnance ${signed.shortCode}' : 'Nouvelle e-Ordonnance',
        ),
        actions: [
          if (signed == null && widget.report != null)
            IconButton(
              onPressed: _reExtractFromReport,
              tooltip: 'Ré-extraire depuis le compte-rendu',
              icon: const Icon(Icons.auto_fix_high_rounded),
            ),
        ],
      ),
      body: signed != null && _showPdfPreview
          ? _buildFullPdfPreview(signed)
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: signed != null
                      ? _buildSignedView(signed)
                      : _buildEditableDraftView(),
                ),
              ),
            ),
    );
  }

  Widget _buildFullPdfPreview(Prescription p) {
    final practitioner = StorageService.to.practitioner.value;
    return Column(
      children: [
        _buildSignedViewModeBar(),
        Expanded(
          child: PdfPreview(
            build: (format) => PdfService.generatePrescriptionPdf(
              prescription: p,
              practitioner: practitioner,
            ),
            pdfFileName: 'Ordonnance_${p.shortCode}.pdf',
            canChangeOrientation: false,
            canChangePageFormat: false,
            canDebug: false,
          ),
        ),
      ],
    );
  }

  Widget _buildSignedViewModeBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(
                value: false,
                icon: Icon(Icons.qr_code_2_rounded, size: 18),
                label: Text('Fiche & QR Code'),
              ),
              ButtonSegment<bool>(
                value: true,
                icon: Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: Text('Aperçu PDF complet'),
              ),
            ],
            selected: {_showPdfPreview},
            onSelectionChanged: (sel) {
              setState(() => _showPdfPreview = sel.first);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPatientPickerCard() {
    final selected = _selectedPatient;
    if (selected != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.primaryLight.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              radius: 18,
              child: Text(
                selected.initials,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Patient lié : ${selected.fullName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: AppColors.primary,
                    ),
                  ),
                  if (selected.summarySubtitle.isNotEmpty)
                    Text(
                      selected.summarySubtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: _pickPatientFromList,
              child: const Text('Changer'),
            ),
            IconButton(
              onPressed: _clearSelectedPatient,
              tooltip: 'Dissocier',
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: _pickPatientFromList,
      icon: const Icon(Icons.person_search_rounded),
      label: const Text('Choisir un patient existant (ou créer une fiche)'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary),
        padding: const EdgeInsets.symmetric(vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildEditableDraftView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPatientPickerCard(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                controller: _patientNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nom du patient *',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _patientAgeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Âge (ans)',
                  hintText: 'Ex: 34',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Médicaments prescrits (${_draftItems.length})',
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            TextButton.icon(
              onPressed: _addLine,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text('Ajouter une ligne'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ..._draftItems.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final isEmpty = item.medicationName.trim().isEmpty;

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isEmpty ? AppColors.warning : AppColors.border,
              ),
            ),
            child: ListTile(
              onTap: () => _openEditItemDialog(index),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: CircleAvatar(
                backgroundColor: AppColors.primaryLight,
                foregroundColor: AppColors.primaryDark,
                radius: 16,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
              title: Text(
                isEmpty
                    ? 'Appuyer pour saisir le médicament...'
                    : '${item.medicationName}${item.dosage.isNotEmpty ? " — ${item.dosage}" : ""}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: isEmpty ? AppColors.textSecondary : AppColors.textPrimary,
                ),
              ),
              subtitle: isEmpty
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.fullInstructionsForSync.isNotEmpty ? item.fullInstructionsForSync : "Posologie à préciser"} • ${item.quantityLabel}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (item.isRenewable || item.qsp.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(
                                spacing: 6,
                                children: [
                                  if (item.qsp.isNotEmpty)
                                    _miniBadge('QSP ${item.qsp}', AppColors.primary),
                                  if (item.isRenewable)
                                    _miniBadge(
                                      'Renouvelable (${item.renewalsCount}x)',
                                      AppColors.accent,
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary),
                    tooltip: 'Modifier',
                    onPressed: () => _openEditItemDialog(index),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.danger),
                    tooltip: 'Supprimer',
                    onPressed: () => _removeLine(index),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 20),
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _isSigning ? null : _signPrescription,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
            ),
            icon: _isSigning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.verified_user_outlined),
            label: const Text(
              'Valider et Signer l\'ordonnance',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  Widget _miniBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSignedView(Prescription p) {
    final practitioner = StorageService.to.practitioner.value;
    final dateStr = DateFormat('dd/MM/yyyy à HH:mm').format(p.createdAt);
    final expStr = DateFormat('dd/MM/yyyy').format(p.expiresAt);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSignedViewModeBar(),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (p.isSynced ? AppColors.success : AppColors.warning)
                .withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: (p.isSynced ? AppColors.success : AppColors.warning)
                  .withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    p.isSynced ? Icons.verified_rounded : Icons.cloud_off_rounded,
                    color: p.isSynced ? AppColors.success : AppColors.warning,
                    size: 30,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.isSynced
                              ? 'Ordonnance signée et synchronisée avec le réseau pharmacie'
                              : 'Signée localement • Synchronisation pharmacie en attente',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Par ${p.doctorName} le $dateStr • Expire le $expStr',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!p.isSynced) ...[
                if (p.lastSyncError != null && p.lastSyncError!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    p.lastSyncError!,
                    style: const TextStyle(fontSize: 12, color: AppColors.danger),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _isSigning ? null : _retrySync,
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: const Text('Réessayer la synchronisation Firestore'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Carte QR Code + Code court lisible
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              QrImageView(
                data: p.verifyUrl,
                version: QrVersions.auto,
                size: 168,
                backgroundColor: Colors.white,
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: p.shortCode));
                  toast('Code court ${p.shortCode} copié');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Code pharmacie : ${p.shortCode}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                p.verifyUrl,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Récapitulatif des médicaments signés + lien dossier patient
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Patient(e) : ${p.patientName}${p.patientAge > 0 ? " (${p.patientAge} ans)" : ""}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _linkSignedPrescriptionToPatient,
                    icon: const Icon(Icons.link_rounded, size: 16),
                    label: Text(
                      p.patientId != null ? 'Changer patient' : 'Lier à un patient',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              const Divider(height: 16, color: AppColors.border),
              ...p.items.asMap().entries.map((e) {
                final item = e.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${e.key + 1}. ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.medicationName}${item.dosage.isNotEmpty ? " — ${item.dosage}" : ""} (${item.quantityLabel})',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            if (item.fullInstructionsForSync.isNotEmpty)
                              Text(
                                item.fullInstructionsForSync,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Bouton Aperçu PDF complet + Télécharger/Imprimer + WhatsApp
        OutlinedButton.icon(
          onPressed: () => setState(() => _showPdfPreview = true),
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Prévisualiser l\'ordonnance complète en PDF'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: () => PdfService.previewAndPrintPrescription(
            prescription: p,
            practitioner: practitioner,
          ),
          icon: const Icon(Icons.picture_as_pdf_rounded),
          label: const Text('Télécharger / Imprimer PDF'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: () => PdfService.sharePrescriptionViaWhatsApp(
            prescription: p,
            practitioner: practitioner,
          ),
          icon: const Icon(Icons.chat_rounded),
          label: const Text('Envoyer au patient via WhatsApp'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accent,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final opened = await PdfService.openWhatsAppDirectMessage(prescription: p);
            if (!opened) {
              toast('WhatsApp non détecté, utilisez le bouton d\'envoi PDF ci-dessus.');
            }
          },
          icon: const Icon(Icons.send_to_mobile_rounded),
          label: const Text('Envoyer le code par message WhatsApp'),
        ),
      ],
    );
  }
}
