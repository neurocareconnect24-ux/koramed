import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../configs.dart';
import '../models/copilot_report_model.dart';
import '../models/practitioner_model.dart';
import 'storage_service.dart';

class ApiService {
  /// Nettoie tous les marqueurs Markdown générés par l'IA (**gras**, ### titres, * puces)
  /// pour obtenir un texte médical pur et naturel, comme rédigé par un médecin sous Word/logiciel métier.
  static String cleanMedicalText(String raw) {
    if (raw.isEmpty) return raw;
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    final cleanedLines = <String>[];

    for (var line in lines) {
      var trimmed = line.trimRight();

      // Supprimer les lignes de séparation Markdown (---, ***, ___)
      if (RegExp(r'^\s*([-*_]){3,}\s*$').hasMatch(trimmed)) {
        continue;
      }

      // Supprimer les dièses de titres Markdown (### Titre -> Titre)
      trimmed = trimmed.replaceFirst(RegExp(r'^\s*#{1,6}\s*'), '');

      // Remplacer les puces astérisques (* élément) par un tiret sobre (- élément)
      trimmed = trimmed.replaceFirst(RegExp(r'^(\s*)\*\s+'), r'$1- ');

      // Supprimer tous les marqueurs de gras/italique Markdown (**texte**, __texte__, `texte`)
      trimmed = trimmed
          .replaceAll('**', '')
          .replaceAll('__', '')
          .replaceAll('`', '');

      cleanedLines.add(trimmed);
    }

    // Réduire les sauts de lignes multiples (>2)
    return cleanedLines
        .join('\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  static Map<String, String> _buildHeaders({bool isJson = true}) {
    final token = StorageService.to.practitioner.value.apiToken;
    return {
      HttpHeaders.cacheControlHeader: 'no-cache',
      'Accept': 'application/json',
      'global-localization': 'fr',
      if (isJson) HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
      if (token.isNotEmpty) HttpHeaders.authorizationHeader: 'Bearer $token',
    };
  }

  static bool _isPhoneNumber(String value) => !value.contains('@');

  static Future<PractitionerProfile> login({
    required String identifier,
    required String password,
  }) async {
    final isPhone = _isPhoneNumber(identifier.trim());
    final rolesToTry = ['doctor', 'user', 'vendor', 'receptionist'];
    String lastError = 'Identifiants incorrects.';

    for (final role in rolesToTry) {
      final body = {
        if (isPhone) 'mobile': identifier.trim() else 'email': identifier.trim(),
        'password': password,
        'user_type': role,
      };

      final response = await http
          .post(
            Uri.parse('${BASE_URL}login'),
            headers: _buildHeaders(),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map && decoded['status'] == true && decoded['data'] is Map) {
        final data = Map<String, dynamic>.from(decoded['data']);
        final existing = StorageService.to.practitioner.value;
        final profile = PractitionerProfile(
          id: data['id'] is int ? data['id'] : -1,
          title: existing.title.isNotEmpty ? existing.title : 'Dr.',
          firstName: data['first_name']?.toString() ?? '',
          lastName: data['last_name']?.toString() ?? '',
          email: data['email']?.toString() ?? '',
          mobile: data['mobile']?.toString() ?? '',
          address: data['address']?.toString() ?? existing.address,
          specialtyId: existing.specialtyId,
          specialtyLabel: existing.specialtyLabel,
          clinicName: existing.clinicName,
          rppsOrOrderNumber: existing.rppsOrOrderNumber,
          defaultReportType: existing.defaultReportType,
          apiToken: data['api_token']?.toString() ?? '',
          userType: role,
        );
        await StorageService.to.savePractitioner(profile, loggedIn: true);
        await StorageService.to.savePassword(password);
        return profile;
      } else if (decoded is Map && decoded['message'] != null) {
        final msg = decoded['message'].toString();
        lastError = msg;
        if (msg.toLowerCase().contains('register_before') ||
            msg.toLowerCase().contains('not_matched') ||
            msg.toLowerCase().contains('ne correspondent pas')) {
          break;
        }
      }
    }

    throw lastError;
  }

  static Future<PractitionerProfile> registerPractitioner({
    required String title,
    required String firstName,
    required String lastName,
    required String email,
    required String mobile,
    required String password,
    required String specialtyId,
    required String specialtyLabel,
    required String clinicName,
    required String address,
    required String rppsOrOrderNumber,
  }) async {
    final body = {
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'email': email.trim(),
      'mobile': mobile.trim(),
      'address': address.trim(),
      'password': password,
      'user_type': 'user',
    };

    final response = await http
        .post(
          Uri.parse('${BASE_URL}register'),
          headers: _buildHeaders(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map && decoded['status'] == true) {
      final tempProfile = PractitionerProfile(
        title: title,
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        email: email.trim(),
        mobile: mobile.trim(),
        specialtyId: specialtyId,
        specialtyLabel: specialtyLabel,
        clinicName: clinicName.trim(),
        address: address.trim(),
        rppsOrOrderNumber: rppsOrOrderNumber.trim(),
        userType: 'user',
      );
      await StorageService.to.savePractitioner(tempProfile, loggedIn: false);

      return await login(identifier: email.trim(), password: password);
    } else {
      if (decoded is Map && decoded['errors'] is Map) {
        final errors = decoded['errors'] as Map;
        final firstErr = errors.values.first;
        if (firstErr is List && firstErr.isNotEmpty) {
          throw firstErr.first.toString();
        }
      }
      throw (decoded is Map ? decoded['message']?.toString() : null) ??
          'Erreur lors de la création du compte.';
    }
  }

  static Future<CopilotReportItem> analyzeConsultationAudio({
    required File audioFile,
    required String specialtyLabel,
    required String specialtyPromptHint,
    required String reportTypeId,
    required String reportTypeLabel,
    required String structurePrompt,
    String? patientId,
    String? patientName,
    String? additionalNotes,
  }) async {
    final uri = Uri.parse('${BASE_URL}copilot/analyze');
    final request = http.MultipartRequest('POST', uri);

    request.headers.addAll(_buildHeaders(isJson: false));

    request.files.add(
      await http.MultipartFile.fromPath(
        'audio_file',
        audioFile.path,
      ),
    );

    final practitioner = StorageService.to.practitioner.value;

    request.fields['specialty'] = specialtyLabel;
    request.fields['specialty_hint'] =
        '$specialtyPromptHint Rédiger en texte médical pur sans aucun formatage Markdown (ne jamais utiliser ** ni #).';
    request.fields['report_type'] = reportTypeId;
    request.fields['report_type_label'] = reportTypeLabel;
    request.fields['structure_prompt'] = structurePrompt;
    request.fields['practitioner_name'] = practitioner.fullName;
    if (patientName != null && patientName.trim().isNotEmpty) {
      request.fields['patient_name'] = patientName.trim();
    }
    if (additionalNotes != null && additionalNotes.trim().isNotEmpty) {
      request.fields['clinical_notes'] = additionalNotes.trim();
    }

    final streamedResponse = await request.send().timeout(const Duration(minutes: 4));
    final responseData = await streamedResponse.stream.bytesToString();

    if (streamedResponse.statusCode == 200) {
      final jsonResponse = jsonDecode(responseData);
      if (jsonResponse is Map &&
          jsonResponse['status'] == true &&
          jsonResponse['report_text'] != null) {
        final String text = cleanMedicalText(jsonResponse['report_text'].toString());
        final int reportId = jsonResponse['report_id'] is int
            ? jsonResponse['report_id']
            : DateTime.now().millisecondsSinceEpoch;
        final String defaultTitle = (patientName != null && patientName.trim().isNotEmpty)
            ? '$reportTypeLabel - ${patientName.trim()}'
            : '$reportTypeLabel ($specialtyLabel)';

        final item = CopilotReportItem(
          id: reportId,
          doctorId: practitioner.id,
          title: cleanMedicalText(jsonResponse['title']?.toString() ?? defaultTitle),
          specialty: specialtyLabel,
          reportType: reportTypeId,
          reportText: text,
          formattedDate: DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now()),
          patientId: patientId,
          patientName: patientName?.trim(),
        );

        await StorageService.to.saveLocalReport(item);
        return item;
      } else {
        throw (jsonResponse is Map ? jsonResponse['message']?.toString() : null) ??
            'Erreur lors de la génération du compte-rendu.';
      }
    } else {
      throw 'Erreur serveur (${streamedResponse.statusCode}) : $responseData';
    }
  }

  static Future<List<CopilotReportItem>> fetchReports() async {
    final localReports = StorageService.to
        .getLocalReports()
        .map((r) => r.copyWith(reportText: cleanMedicalText(r.reportText)))
        .toList();
    try {
      final url = Uri.parse('${BASE_URL}copilot/reports');
      final response = await http
          .get(url, headers: _buildHeaders())
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map && data['status'] == true && data['data'] is List) {
          final remoteList = (data['data'] as List).map((item) {
            final parsed = CopilotReportItem.fromJson(Map<String, dynamic>.from(item));
            final cleanedRemote = parsed.copyWith(
              title: cleanMedicalText(parsed.title),
              reportText: cleanMedicalText(parsed.reportText),
            );
            final matchingLocal = localReports.where((l) => l.id == cleanedRemote.id).firstOrNull;
            if (matchingLocal != null) {
              return cleanedRemote.copyWith(
                title: matchingLocal.title.isNotEmpty ? matchingLocal.title : cleanedRemote.title,
                reportText: matchingLocal.reportText.isNotEmpty
                    ? matchingLocal.reportText
                    : cleanedRemote.reportText,
                patientId: matchingLocal.patientId ?? cleanedRemote.patientId,
                patientName: matchingLocal.patientName ?? cleanedRemote.patientName,
              );
            }
            return cleanedRemote;
          }).toList();

          final merged = <CopilotReportItem>[...remoteList];
          for (final local in localReports) {
            final exists = merged.any(
              (r) => r.id == local.id || (r.reportText == local.reportText && r.reportText.isNotEmpty),
            );
            if (!exists) {
              merged.add(local);
            }
          }
          return merged;
        }
      }
    } catch (_) {}
    return localReports;
  }

  static Future<void> deleteReport(int id) async {
    await StorageService.to.removeLocalReport(id);
    try {
      final url = Uri.parse('${BASE_URL}copilot/reports/$id');
      await http.delete(url, headers: _buildHeaders()).timeout(const Duration(seconds: 15));
    } catch (_) {}
  }
}
