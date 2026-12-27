class PractitionerProfile {
  int id;
  String title; // Dr., Pr., M., Mme
  String firstName;
  String lastName;
  String email;
  String mobile;
  String specialtyId;
  String specialtyLabel;
  String clinicName;
  String address;
  String rppsOrOrderNumber;
  String defaultReportType;
  String apiToken;
  String userType;

  PractitionerProfile({
    this.id = -1,
    this.title = 'Dr.',
    this.firstName = '',
    this.lastName = '',
    this.email = '',
    this.mobile = '',
    this.specialtyId = 'medecine_generale',
    this.specialtyLabel = 'Médecine Générale',
    this.clinicName = '',
    this.address = '',
    this.rppsOrOrderNumber = '',
    this.defaultReportType = 'consultation_standard',
    this.apiToken = '',
    this.userType = 'doctor',
  });

  String get fullName {
    final full = '$firstName $lastName'.trim();
    if (full.isEmpty) return 'Praticien';
    return '$title $full'.trim();
  }

  factory PractitionerProfile.fromJson(Map<String, dynamic> json) {
    return PractitionerProfile(
      id: json['id'] is int ? json['id'] : -1,
      title: json['title'] is String && (json['title'] as String).isNotEmpty
          ? json['title']
          : 'Dr.',
      firstName: json['first_name'] is String ? json['first_name'] : '',
      lastName: json['last_name'] is String ? json['last_name'] : '',
      email: json['email'] is String ? json['email'] : '',
      mobile: json['mobile'] is String ? json['mobile'] : '',
      specialtyId: json['specialty_id'] is String && (json['specialty_id'] as String).isNotEmpty
          ? json['specialty_id']
          : 'medecine_generale',
      specialtyLabel: json['specialty_label'] is String && (json['specialty_label'] as String).isNotEmpty
          ? json['specialty_label']
          : 'Médecine Générale',
      clinicName: json['clinic_name'] is String ? json['clinic_name'] : '',
      address: json['address'] is String ? json['address'] : '',
      rppsOrOrderNumber: json['rpps_or_order_number'] is String ? json['rpps_or_order_number'] : '',
      defaultReportType: json['default_report_type'] is String && (json['default_report_type'] as String).isNotEmpty
          ? json['default_report_type']
          : 'consultation_standard',
      apiToken: json['api_token'] is String ? json['api_token'] : '',
      userType: json['user_type'] is String && (json['user_type'] as String).isNotEmpty
          ? json['user_type']
          : 'doctor',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'mobile': mobile,
      'specialty_id': specialtyId,
      'specialty_label': specialtyLabel,
      'clinic_name': clinicName,
      'address': address,
      'rpps_or_order_number': rppsOrOrderNumber,
      'default_report_type': defaultReportType,
      'api_token': apiToken,
      'user_type': userType,
    };
  }
}
