class CopilotReportItem {
  final int id;
  final int? doctorId;
  final String title;
  final String specialty;
  final String reportType;
  final String reportText;
  final String formattedDate;
  final String? patientId;
  final String? patientName;
  final bool isLocalOnly;

  CopilotReportItem({
    required this.id,
    this.doctorId,
    required this.title,
    required this.specialty,
    this.reportType = 'consultation_standard',
    required this.reportText,
    required this.formattedDate,
    this.patientId,
    this.patientName,
    this.isLocalOnly = false,
  });

  CopilotReportItem copyWith({
    int? id,
    int? doctorId,
    String? title,
    String? specialty,
    String? reportType,
    String? reportText,
    String? formattedDate,
    String? patientId,
    String? patientName,
    bool? isLocalOnly,
  }) {
    return CopilotReportItem(
      id: id ?? this.id,
      doctorId: doctorId ?? this.doctorId,
      title: title ?? this.title,
      specialty: specialty ?? this.specialty,
      reportType: reportType ?? this.reportType,
      reportText: reportText ?? this.reportText,
      formattedDate: formattedDate ?? this.formattedDate,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      isLocalOnly: isLocalOnly ?? this.isLocalOnly,
    );
  }

  factory CopilotReportItem.fromJson(Map<String, dynamic> json) {
    return CopilotReportItem(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? '') ?? DateTime.now().millisecondsSinceEpoch,
      doctorId: json['doctor_id'] is int ? json['doctor_id'] : null,
      title: (json['title'] is String && (json['title'] as String).isNotEmpty)
          ? json['title']
          : 'Compte-rendu de consultation',
      specialty: json['specialty']?.toString() ?? 'Médecine Générale',
      reportType: json['report_type']?.toString() ?? 'consultation_standard',
      reportText: json['report_text']?.toString() ?? '',
      formattedDate: json['formatted_date']?.toString() ?? '',
      patientId: json['patient_id']?.toString(),
      patientName: json['patient_name']?.toString(),
      isLocalOnly: json['is_local_only'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'doctor_id': doctorId,
      'title': title,
      'specialty': specialty,
      'report_type': reportType,
      'report_text': reportText,
      'formatted_date': formattedDate,
      'patient_id': patientId,
      'patient_name': patientName,
      'is_local_only': isLocalOnly,
    };
  }
}
