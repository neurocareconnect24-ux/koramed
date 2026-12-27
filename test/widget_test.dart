import 'package:flutter_test/flutter_test.dart';
import 'package:consult_ia/configs.dart';

void main() {
  test('KoraMed config and specialties test', () {
    expect(APP_NAME, 'KoraMed');
    expect(kMedicalSpecialties.isNotEmpty, true);
    expect(kReportTemplates.isNotEmpty, true);
  });
}
