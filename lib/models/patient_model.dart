class PatientItem {
  final String id;
  final String firstName;
  final String lastName;
  final String birthDateOrAge;
  final String gender; // 'M', 'F', ''
  final String phone;
  final String medicalBackground; // Antécédents, allergies, traitements habituels
  final String createdAt;

  PatientItem({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.birthDateOrAge = '',
    this.gender = '',
    this.phone = '',
    this.medicalBackground = '',
    required this.createdAt,
  });

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final f = firstName.trim().isNotEmpty ? firstName.trim()[0].toUpperCase() : '';
    final l = lastName.trim().isNotEmpty ? lastName.trim()[0].toUpperCase() : '';
    final res = '$f$l';
    return res.isNotEmpty ? res : 'P';
  }

  String get summarySubtitle {
    final parts = <String>[];
    if (gender.isNotEmpty) parts.add(gender == 'F' ? 'Femme' : (gender == 'M' ? 'Homme' : gender));
    if (birthDateOrAge.isNotEmpty) parts.add(birthDateOrAge);
    if (phone.isNotEmpty) parts.add(phone);
    return parts.join(' • ');
  }

  PatientItem copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? birthDateOrAge,
    String? gender,
    String? phone,
    String? medicalBackground,
    String? createdAt,
  }) {
    return PatientItem(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      birthDateOrAge: birthDateOrAge ?? this.birthDateOrAge,
      gender: gender ?? this.gender,
      phone: phone ?? this.phone,
      medicalBackground: medicalBackground ?? this.medicalBackground,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory PatientItem.fromJson(Map<String, dynamic> json) {
    return PatientItem(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      firstName: json['first_name']?.toString() ?? '',
      lastName: json['last_name']?.toString() ?? '',
      birthDateOrAge: json['birth_date_or_age']?.toString() ?? '',
      gender: json['gender']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      medicalBackground: json['medical_background']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'first_name': firstName,
      'last_name': lastName,
      'birth_date_or_age': birthDateOrAge,
      'gender': gender,
      'phone': phone,
      'medical_background': medicalBackground,
      'created_at': createdAt,
    };
  }
}
