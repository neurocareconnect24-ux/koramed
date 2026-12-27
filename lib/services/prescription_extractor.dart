import 'package:uuid/uuid.dart';
import '../models/prescription_model.dart';

/// Extraction automatique des médicaments à partir du compte-rendu généré.
///
/// Fonctionne entièrement hors-ligne (aucun appel réseau) : on cible d'abord
/// les sections thérapeutiques (Conduite à tenir, Plan, Traitement...), puis on
/// détecte chaque ligne contenant un dosage ou une forme galénique.
/// Le résultat est un brouillon : le médecin le relit et le corrige.
class PrescriptionExtractor {
  static const _uuid = Uuid();

  static final RegExp _treatmentHeader = RegExp(
    r'^(conduite\s+[àa]\s+tenir|plan|traitements?|ordonnance|prescriptions?|'
    r'd[ée]cision\s+th[ée]rapeutique|prise\s+en\s+charge|th[ée]rapeutique)\b',
    caseSensitive: false,
  );

  // Dosage : 500 mg, 1 g, 2,5 mg, 100 UI, 5 ml, 0.1 %...
  static final RegExp _dosage = RegExp(
    r'(\d+(?:[.,]\d+)?\s?(?:mg|g|µg|mcg|ml|mL|UI|ui|%)(?:\s?/\s?\d*\s?(?:ml|mL|j|jour|kg))?)(?![a-zA-Z])',
  );

  // Formes galéniques / prises (sans dosage explicite)
  static final RegExp _form = RegExp(
    r'\b(\d+|un|une|deux|trois|1/2|demi)\s+(comprim[ée]s?|g[ée]lules?|sachets?|'
    r'cuill[eè]res?|ampoules?|gouttes?|suppositoires?|injections?|bouff[ée]es?|'
    r'applications?|ovules?|patchs?|cp)\b',
    caseSensitive: false,
  );

  // Lignes à exclure (constantes, examens, biologie)
  static final RegExp _exclude = RegExp(
    r'(mmhg|g/dl|g/l|mmol|bpm|°c|spo2|imc|kg/m|cm\b|tension|glyc[ée]mie|'
    r'h[ée]moglobine|cr[ée]atinin|bilan|scanner|irm|[ée]chographie|radiographie|ecg|eeg)',
    caseSensitive: false,
  );

  static final RegExp _quantity = RegExp(
    r'(\d+)\s*(bo[iî]tes?|flacons?|tubes?|plaquettes?)',
    caseSensitive: false,
  );

  static final RegExp _leadingNoise = RegExp(
    r'^(?:[-•*·]\s*|\d+[.)]\s*|prescription\s+(?:de|d[e\x27’])\s*|traitement\s+par\s+|'
    r'mise\s+sous\s+|introduction\s+(?:de|d[e\x27’])\s*|poursuite\s+(?:de|du|des)\s+|'
    r'prescrire\s+|prescrit\s*:?\s*)',
    caseSensitive: false,
  );

  /// Retourne une liste de lignes d'ordonnance (statut `pending`).
  static List<PrescriptionItem> extract(String reportText) {
    if (reportText.trim().isEmpty) return [];

    final lines = reportText.replaceAll('\r\n', '\n').split('\n');
    final treatmentLines = _treatmentSection(lines);
    final source = treatmentLines.isNotEmpty ? treatmentLines : lines;

    final items = <PrescriptionItem>[];
    final seen = <String>{};

    for (final rawLine in source) {
      for (final fragment in rawLine.split(RegExp(r';|\s\+\s'))) {
        final item = _parseLine(fragment);
        if (item == null) continue;
        final key = item.medicationName.toLowerCase();
        if (seen.add(key)) items.add(item);
      }
    }
    return items;
  }

  static PrescriptionItem empty() => PrescriptionItem(
        id: _uuid.v4(),
        medicationName: '',
        quantity: 1,
      );

  static List<String> _treatmentSection(List<String> lines) {
    final result = <String>[];
    var inSection = false;
    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;

      final headerCandidate = line.replaceAll(RegExp(r'[:\s]+$'), '');
      final looksLikeHeader = headerCandidate.length < 60 &&
          (line.endsWith(':') || headerCandidate == headerCandidate.toUpperCase());

      if (_treatmentHeader.hasMatch(headerCandidate)) {
        inSection = true;
        // Contenu sur la même ligne que le titre : "PLAN : Amoxicilline 1 g..."
        final idx = line.indexOf(':');
        if (idx > 0 && idx < line.length - 1) {
          result.add(line.substring(idx + 1));
        }
        continue;
      }
      if (inSection && looksLikeHeader && !_dosage.hasMatch(line)) {
        inSection = false;
        continue;
      }
      if (inSection) result.add(line);
    }
    return result;
  }

  static PrescriptionItem? _parseLine(String raw) {
    var line = raw.trim();
    if (line.length < 4 || _exclude.hasMatch(line)) return null;

    final dosageMatch = _dosage.firstMatch(line);
    final formMatch = _form.firstMatch(line);
    if (dosageMatch == null && formMatch == null) return null;

    line = line.replaceFirst(_leadingNoise, '').trim();

    String name;
    String dosage = '';
    String instructions;

    final dm = _dosage.firstMatch(line);
    if (dm != null && dm.start > 1) {
      name = line.substring(0, dm.start);
      dosage = dm.group(1)!.replaceAll(RegExp(r'\s+'), ' ').trim();
      instructions = line.substring(dm.end);
    } else {
      final fm = _form.firstMatch(line);
      if (fm == null || fm.start < 2) return null;
      name = line.substring(0, fm.start);
      instructions = line.substring(fm.start);
    }

    name = name
        .replaceAll(RegExp(r'[,:(\-–]+\s*$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (name.isEmpty || name.split(' ').length > 6) return null;
    name = name[0].toUpperCase() + name.substring(1);

    instructions = instructions
        .replaceFirst(RegExp(r'^[\s,:;\-–)]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[.;]+$'), '')
        .trim();

    var quantity = 1;
    final qm = _quantity.firstMatch(instructions);
    if (qm != null) {
      quantity = int.tryParse(qm.group(1)!) ?? 1;
      instructions = instructions.replaceFirst(qm.group(0)!, '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    }

    return PrescriptionItem(
      id: _uuid.v4(),
      medicationName: name,
      dosage: dosage,
      instructions: instructions,
      quantity: quantity.clamp(1, 99),
    );
  }
}
