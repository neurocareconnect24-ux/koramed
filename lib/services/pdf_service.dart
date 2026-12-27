import 'dart:io';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/copilot_report_model.dart';
import '../models/practitioner_model.dart';
import '../models/prescription_model.dart';
import '../widgets/koramed_logo.dart';
import 'api_service.dart';

class PdfService {
  static Future<Uint8List> generateReportPdf({
    required PractitionerProfile practitioner,
    required CopilotReportItem report,
  }) async {
    // Chargement des polices TrueType Roboto (rendu net et professionnel des accents français)
    pw.Font regularFont;
    pw.Font boldFont;
    pw.Font italicFont;
    try {
      regularFont = await PdfGoogleFonts.robotoRegular();
      boldFont = await PdfGoogleFonts.robotoBold();
      italicFont = await PdfGoogleFonts.robotoItalic();
    } catch (_) {
      regularFont = pw.Font.helvetica();
      boldFont = pw.Font.helveticaBold();
      italicFont = pw.Font.helveticaOblique();
    }

    final pdf = pw.Document(
      title: report.title,
      author: practitioner.fullName,
      theme: pw.ThemeData.withFont(
        base: regularFont,
        bold: boldFont,
        italic: italicFont,
      ),
    );

    final primaryNavy = PdfColor.fromHex('#0A4370');
    final textDark = PdfColor.fromHex('#1F2937');
    final textMuted = PdfColor.fromHex('#4B5563');
    final borderGrey = PdfColor.fromHex('#D1D5DB');

    final cleanedBody = ApiService.cleanMedicalText(report.reportText);
    final paragraphs = cleanedBody.split('\n');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 46, vertical: 42),
        header: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          practitioner.fullName,
                          style: pw.TextStyle(
                            fontSize: 13.5,
                            fontWeight: pw.FontWeight.bold,
                            color: primaryNavy,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          practitioner.specialtyLabel,
                          style: pw.TextStyle(
                            fontSize: 10.5,
                            fontWeight: pw.FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                        if (practitioner.rppsOrOrderNumber.isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 2),
                            child: pw.Text(
                              'N° RPPS / Ordre : ${practitioner.rppsOrOrderNumber}',
                              style: pw.TextStyle(fontSize: 9, color: textMuted),
                            ),
                          ),
                      ],
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        if (practitioner.clinicName.isNotEmpty)
                          pw.Text(
                            practitioner.clinicName,
                            style: pw.TextStyle(
                              fontSize: 11,
                              fontWeight: pw.FontWeight.bold,
                              color: textDark,
                            ),
                            textAlign: pw.TextAlign.right,
                          ),
                        if (practitioner.address.isNotEmpty)
                          pw.Text(
                            practitioner.address,
                            style: pw.TextStyle(fontSize: 9.5, color: textMuted),
                            textAlign: pw.TextAlign.right,
                          ),
                        if (practitioner.mobile.isNotEmpty)
                          pw.Text(
                            'Tél : ${practitioner.mobile}',
                            style: pw.TextStyle(fontSize: 9.5, color: textMuted),
                            textAlign: pw.TextAlign.right,
                          ),
                        if (practitioner.email.isNotEmpty)
                          pw.Text(
                            practitioner.email,
                            style: pw.TextStyle(fontSize: 9.5, color: textMuted),
                            textAlign: pw.TextAlign.right,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Divider(color: primaryNavy, thickness: 1),
              pw.SizedBox(height: 14),
            ],
          );
        },
        footer: (context) {
          return pw.Column(
            children: [
              pw.Divider(color: borderGrey, thickness: 0.6),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Document médical confidentiel',
                    style: pw.TextStyle(fontSize: 8.5, color: textMuted),
                  ),
                  pw.Text(
                    'Page ${context.pageNumber} / ${context.pagesCount}',
                    style: pw.TextStyle(fontSize: 8.5, color: textMuted),
                  ),
                ],
              ),
            ],
          );
        },
        build: (context) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        ApiService.cleanMedicalText(report.title).toUpperCase(),
                        style: pw.TextStyle(
                          fontSize: 12.5,
                          fontWeight: pw.FontWeight.bold,
                          color: primaryNavy,
                        ),
                      ),
                      if (report.patientName != null &&
                          report.patientName!.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Patient(e) : ${report.patientName}',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                pw.Text(
                  'Le ${report.formattedDate}',
                  style: pw.TextStyle(fontSize: 10, color: textMuted),
                ),
              ],
            ),
            pw.SizedBox(height: 16),
            ...paragraphs.map((rawLine) {
              final line = rawLine.trim();
              if (line.isEmpty) {
                return pw.SizedBox(height: 7);
              }

              // Détection d'un titre de section médical (ex: "MOTIF DE CONSULTATION :" ou "1. EXAMEN CLINIQUE")
              final isSectionTitle = (line.length < 75 &&
                      line == line.toUpperCase() &&
                      RegExp(r'[A-ZÉÈÊÀ]').hasMatch(line)) ||
                  RegExp(r'^[1-9][\.\)]\s+[A-ZÉÈÊÀ]').hasMatch(line);

              if (isSectionTitle) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 10, bottom: 3),
                  child: pw.Text(
                    line,
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryNavy,
                    ),
                  ),
                );
              }

              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3.5),
                child: pw.Text(
                  line,
                  style: pw.TextStyle(
                    fontSize: 10.5,
                    lineSpacing: 2.5,
                    color: textDark,
                  ),
                ),
              );
            }),
            pw.SizedBox(height: 30),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    practitioner.fullName,
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  if (practitioner.specialtyLabel.isNotEmpty)
                    pw.Text(
                      practitioner.specialtyLabel,
                      style: pw.TextStyle(fontSize: 9.5, color: textMuted),
                    ),
                ],
              ),
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static Future<void> previewAndPrint({
    required PractitionerProfile practitioner,
    required CopilotReportItem report,
  }) async {
    await Printing.layoutPdf(
      name: '${report.title.replaceAll(' ', '_')}.pdf',
      onLayout: (format) => generateReportPdf(
        practitioner: practitioner,
        report: report,
      ),
    );
  }

  static Future<void> shareReportPdf({
    required PractitionerProfile practitioner,
    required CopilotReportItem report,
  }) async {
    final bytes = await generateReportPdf(
      practitioner: practitioner,
      report: report,
    );
    final dir = await getTemporaryDirectory();
    final safeName = report.title
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .replaceAll(' ', '_');
    final file = File('${dir.path}/${safeName.isEmpty ? "Compte_Rendu" : safeName}.pdf');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: report.title,
      text: 'Compte-rendu médical (${report.title}) - ${practitioner.fullName}.',
    );
  }

  /// Génère le PDF officiel de l'e-ordonnance sécurisée avec QR Code KoraMed.
  static Future<Uint8List> generatePrescriptionPdf({
    required Prescription prescription,
    required PractitionerProfile practitioner,
  }) async {
    pw.Font regularFont;
    pw.Font boldFont;
    pw.Font italicFont;
    try {
      regularFont = await PdfGoogleFonts.robotoRegular();
      boldFont = await PdfGoogleFonts.robotoBold();
      italicFont = await PdfGoogleFonts.robotoItalic();
    } catch (_) {
      regularFont = pw.Font.helvetica();
      boldFont = pw.Font.helveticaBold();
      italicFont = pw.Font.helveticaOblique();
    }

    final pdf = pw.Document(
      title: 'Ordonnance ${prescription.shortCode} - ${prescription.patientName}',
      author: prescription.doctorName,
      theme: pw.ThemeData.withFont(
        base: regularFont,
        bold: boldFont,
        italic: italicFont,
      ),
    );

    final primaryNavy = PdfColor.fromHex('#0C4B43');
    final accentGreen = PdfColor.fromHex('#10B981');
    final textDark = PdfColor.fromHex('#1F2937');
    final textMuted = PdfColor.fromHex('#4B5563');
    final borderGrey = PdfColor.fromHex('#D1D5DB');
    final lightBg = PdfColor.fromHex('#F8FAFC');
    final bwLogoSvg = KoraMedLogo.buildIconSvg(monochrome: true);

    final createdStr = DateFormat('dd/MM/yyyy à HH:mm').format(prescription.createdAt);
    final expiresStr = DateFormat('dd/MM/yyyy').format(prescription.expiresAt);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 42, vertical: 36),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.SvgImage(
                        svg: bwLogoSvg,
                        width: 30,
                        height: 30,
                      ),
                      pw.SizedBox(width: 10),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              prescription.doctorName,
                              style: pw.TextStyle(
                                fontSize: 13.5,
                                fontWeight: pw.FontWeight.bold,
                                color: primaryNavy,
                              ),
                            ),
                            if (prescription.doctorSpecialty.isNotEmpty)
                              pw.Text(
                                prescription.doctorSpecialty,
                                style: pw.TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: textDark,
                                ),
                              ),
                            if (prescription.doctorLicenseNumber.isNotEmpty)
                              pw.Text(
                                'N° Ordre / RPPS : ${prescription.doctorLicenseNumber}',
                                style: pw.TextStyle(fontSize: 9, color: textMuted),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      if (prescription.clinicName.isNotEmpty)
                        pw.Text(
                          prescription.clinicName,
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: textDark,
                          ),
                          textAlign: pw.TextAlign.right,
                        ),
                      if (practitioner.address.isNotEmpty)
                        pw.Text(
                          practitioner.address,
                          style: pw.TextStyle(fontSize: 9.5, color: textMuted),
                          textAlign: pw.TextAlign.right,
                        ),
                      if (practitioner.mobile.isNotEmpty)
                        pw.Text(
                          'Tél : ${practitioner.mobile}',
                          style: pw.TextStyle(fontSize: 9.5, color: textMuted),
                          textAlign: pw.TextAlign.right,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 10),
            pw.Divider(color: primaryNavy, thickness: 1.2),
            pw.SizedBox(height: 12),
          ],
        ),
        footer: (context) => pw.Column(
          children: [
            pw.Divider(color: borderGrey, thickness: 0.6),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'KoraMed e-Ordonnance • Réf : ${prescription.shortCode}',
                  style: pw.TextStyle(fontSize: 8.5, color: textMuted),
                ),
                pw.Text(
                  'Page ${context.pageNumber} / ${context.pagesCount}',
                  style: pw.TextStyle(fontSize: 8.5, color: textMuted),
                ),
              ],
            ),
          ],
        ),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'ORDONNANCE MÉDICALE',
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryNavy,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Patient(e) : ${prescription.patientName}'
                    '${prescription.patientAge > 0 ? " (${prescription.patientAge} ans)" : ""}',
                    style: pw.TextStyle(
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Établie le $createdStr',
                    style: pw.TextStyle(fontSize: 9.5, color: textDark),
                  ),
                  pw.Text(
                    'Valable jusqu\'au $expiresStr',
                    style: pw.TextStyle(fontSize: 9, color: textMuted),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          ...prescription.items.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final item = entry.value;
            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 10),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: lightBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: borderGrey, width: 0.7),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '$idx.',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryNavy,
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Expanded(
                              child: pw.Text(
                                '${item.medicationName}${item.dosage.isNotEmpty ? " — ${item.dosage}" : ""}',
                                style: pw.TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: textDark,
                                ),
                              ),
                            ),
                            pw.Text(
                              'Qté : ${item.quantityLabel}',
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: primaryNavy,
                              ),
                            ),
                          ],
                        ),
                        if (item.fullInstructionsForSync.isNotEmpty) ...[
                          pw.SizedBox(height: 3),
                          pw.Text(
                            item.fullInstructionsForSync,
                            style: pw.TextStyle(fontSize: 10, color: textDark),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          pw.SizedBox(height: 22),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: primaryNavy, width: 0.8),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: prescription.verifyUrl,
                  width: 88,
                  height: 88,
                ),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Signé électroniquement par ${prescription.doctorName}',
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: accentGreen,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Date et heure : $createdStr',
                        style: pw.TextStyle(fontSize: 9, color: textDark),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Code de vérification pharmacie : ${prescription.shortCode}',
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: primaryNavy,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Vérifier sur : ${prescription.verifyUrl}',
                        style: pw.TextStyle(fontSize: 8, color: textMuted),
                      ),
                      pw.Text(
                        'Empreinte SHA-256 : ${prescription.signatureHash.substring(0, 16)}...',
                        style: pw.TextStyle(fontSize: 7.5, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static Future<void> previewAndPrintPrescription({
    required Prescription prescription,
    required PractitionerProfile practitioner,
  }) async {
    await Printing.layoutPdf(
      name: 'Ordonnance_${prescription.shortCode}.pdf',
      onLayout: (format) => generatePrescriptionPdf(
        prescription: prescription,
        practitioner: practitioner,
      ),
    );
  }

  /// Partage le PDF de l'ordonnance et prépare un message WhatsApp si un numéro est disponible.
  static Future<void> sharePrescriptionViaWhatsApp({
    required Prescription prescription,
    required PractitionerProfile practitioner,
  }) async {
    final bytes = await generatePrescriptionPdf(
      prescription: prescription,
      practitioner: practitioner,
    );
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/Ordonnance_${prescription.shortCode}.pdf');
    await file.writeAsBytes(bytes);

    final summaryText = StringBuffer()
      ..writeln('Bonjour ${prescription.patientName},')
      ..writeln('Voici votre ordonnance électronique (${prescription.doctorName}) :')
      ..writeln('Code pharmacie : ${prescription.shortCode}')
      ..writeln('Lien de vérification : ${prescription.verifyUrl}');

    // Partage natif du fichier PDF (l'utilisateur peut sélectionner WhatsApp directement)
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Ordonnance KoraMed ${prescription.shortCode}',
      text: summaryText.toString(),
    );
  }

  /// Ouvre directement la conversation WhatsApp du patient avec le code et le lien.
  static Future<bool> openWhatsAppDirectMessage({
    required Prescription prescription,
  }) async {
    final phone = prescription.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final msg = Uri.encodeComponent(
      'Bonjour ${prescription.patientName},\n'
      'Voici votre ordonnance électronique délivrée par ${prescription.doctorName}.\n'
      'Code pharmacie : ${prescription.shortCode}\n'
      'Vérification : ${prescription.verifyUrl}',
    );
    final url = phone.length >= 8
        ? Uri.parse('https://wa.me/$phone?text=$msg')
        : Uri.parse('https://wa.me/?text=$msg');
    if (await canLaunchUrl(url)) {
      return launchUrl(url, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}
