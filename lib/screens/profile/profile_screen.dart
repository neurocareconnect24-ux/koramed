import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../configs.dart';
import '../../services/signature_auth_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../auth/login_screen.dart';
import '../subscription/subscription_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late String _selectedTitle;
  late MedicalSpecialtyItem _selectedSpecialty;
  late ReportTemplateItem _selectedTemplate;

  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _lastNameCtrl;
  late final TextEditingController _customSpecialtyCtrl;
  late final TextEditingController _clinicNameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _mobileCtrl;
  late final TextEditingController _rppsCtrl;

  @override
  void initState() {
    super.initState();
    final p = StorageService.to.practitioner.value;
    _selectedTitle = ['Dr.', 'Pr.', 'M.', 'Mme'].contains(p.title) ? p.title : 'Dr.';
    _selectedSpecialty = kMedicalSpecialties.firstWhere(
      (s) => s.id == p.specialtyId,
      orElse: () => kMedicalSpecialties.first,
    );
    _selectedTemplate = kReportTemplates.firstWhere(
      (t) => t.id == p.defaultReportType,
      orElse: () => kReportTemplates.first,
    );

    _firstNameCtrl = TextEditingController(text: p.firstName);
    _lastNameCtrl = TextEditingController(text: p.lastName);
    _customSpecialtyCtrl = TextEditingController(
      text: _selectedSpecialty.id == 'autre' ? p.specialtyLabel : '',
    );
    _clinicNameCtrl = TextEditingController(text: p.clinicName);
    _addressCtrl = TextEditingController(text: p.address);
    _mobileCtrl = TextEditingController(text: p.mobile);
    _rppsCtrl = TextEditingController(text: p.rppsOrOrderNumber);
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _customSpecialtyCtrl.dispose();
    _clinicNameCtrl.dispose();
    _addressCtrl.dispose();
    _mobileCtrl.dispose();
    _rppsCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;
    final specLabel = _selectedSpecialty.id == 'autre' &&
            _customSpecialtyCtrl.text.trim().isNotEmpty
        ? _customSpecialtyCtrl.text.trim()
        : _selectedSpecialty.label;

    await StorageService.to.updatePractitionerHeader(
      title: _selectedTitle,
      firstName: _firstNameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      specialtyId: _selectedSpecialty.id,
      specialtyLabel: specLabel,
      clinicName: _clinicNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      mobile: _mobileCtrl.text.trim(),
      rppsOrOrderNumber: _rppsCtrl.text.trim(),
      defaultReportType: _selectedTemplate.id,
    );

    toast('Profil et en-tête PDF mis à jour !');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Praticien & En-tête PDF'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Obx(() {
                    final storage = StorageService.to;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              color: AppColors.primaryDark,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Abonnement & Crédits ConsultIA',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  storage.subscriptionStatusLabel,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => Get.to(() => const SubscriptionScreen()),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                            child: const Text('Forfaits Pro'),
                          ),
                        ],
                      ),
                    );
                  }),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Informations du Praticien (En-tête des comptes-rendus PDF)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedTitle,
                          decoration: const InputDecoration(
                            labelText: 'Titre',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Dr.', child: Text('Docteur (Dr.)')),
                            DropdownMenuItem(value: 'Pr.', child: Text('Professeur (Pr.)')),
                            DropdownMenuItem(value: 'M.', child: Text('Monsieur (M.)')),
                            DropdownMenuItem(value: 'Mme', child: Text('Madame (Mme)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedTitle = v);
                          },
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _firstNameCtrl,
                                decoration: const InputDecoration(labelText: 'Prénom'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _lastNameCtrl,
                                decoration: const InputDecoration(labelText: 'Nom'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<MedicalSpecialtyItem>(
                          initialValue: _selectedSpecialty,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Spécialité médicale par défaut',
                            prefixIcon: Icon(Icons.medical_services_outlined),
                          ),
                          items: kMedicalSpecialties.map((s) {
                            return DropdownMenuItem(
                              value: s,
                              child: Text(s.label, overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedSpecialty = v);
                          },
                        ),
                        if (_selectedSpecialty.id == 'autre') ...[
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _customSpecialtyCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Précisez votre spécialité',
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        DropdownButtonFormField<ReportTemplateItem>(
                          initialValue: _selectedTemplate,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Modèle de compte-rendu par défaut',
                            prefixIcon: Icon(Icons.article_outlined),
                          ),
                          items: kReportTemplates.map((t) {
                            return DropdownMenuItem(
                              value: t,
                              child: Text(t.label, overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedTemplate = v);
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _clinicNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Cabinet / Clinique / Service hospitalier',
                            prefixIcon: Icon(Icons.local_hospital_outlined),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _addressCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Adresse professionnelle / Ville',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _mobileCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Téléphone',
                                  prefixIcon: Icon(Icons.phone_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _rppsCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'N° Ordre / RPPS',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _saveSettings,
                            icon: const Icon(Icons.save_outlined),
                            label: const Text('Enregistrer mes paramètres'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Obx(() {
                    final loggedIn = StorageService.to.isLoggedIn.value;
                    return OutlinedButton.icon(
                      onPressed: () async {
                        await StorageService.to.logout();
                        Get.offAll(() => const LoginScreen());
                      },
                      icon: Icon(
                        loggedIn ? Icons.logout_rounded : Icons.login_rounded,
                      ),
                      label: Text(
                        loggedIn
                            ? 'Se déconnecter (${StorageService.to.practitioner.value.email})'
                            : 'Se connecter / Créer un compte synchronisé',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            loggedIn ? AppColors.danger : AppColors.primaryDark,
                        side: BorderSide(
                          color: loggedIn ? AppColors.danger : AppColors.primary,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Informations légales & Conformité médicale',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'ConsultIA est un outil d\'aide à la rédaction médicale destiné aux professionnels de santé. Il ne pose aucun diagnostic médical autonome : chaque compte-rendu doit être relu et validé par le praticien.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            TextButton.icon(
                              onPressed: () => launchUrl(
                                Uri.parse('$DOMAIN_URL/page/politique-de-confidentialite'),
                                mode: LaunchMode.externalApplication,
                              ),
                              icon: const Icon(Icons.privacy_tip_outlined, size: 16),
                              label: const Text('Politique de confidentialité'),
                            ),
                            TextButton.icon(
                              onPressed: () => launchUrl(
                                Uri.parse('$DOMAIN_URL/page/terms-conditions'),
                                mode: LaunchMode.externalApplication,
                              ),
                              icon: const Icon(Icons.description_outlined, size: 16),
                              label: const Text('Conditions d\'utilisation'),
                            ),
                          ],
                        ),
                        const Divider(height: 16, color: AppColors.border),
                        TextButton.icon(
                          onPressed: () => SignatureAuthService.setupOrChangePinDialog(context),
                          icon: const Icon(Icons.pin_outlined, size: 18),
                          label: const Text(
                            'Configurer / Modifier mon Code PIN de signature (e-Ordonnance)',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _confirmDeleteAccount(context),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          icon: const Icon(Icons.delete_forever_outlined, size: 18),
                          label: const Text(
                            'Supprimer mon compte et mes données locales',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDeleteAccount(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer mon compte ?'),
        content: const Text(
          'Cette action effacera vos dossiers patients locaux, vos comptes-rendus enregistrés sur cet appareil et déconnectera votre compte praticien. Confirmez-vous la suppression ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await StorageService.to.deleteAllAccountData();
              toast('Compte et données locales supprimés.');
              Get.offAll(() => const LoginScreen());
            },
            child: const Text('Supprimer définitivement'),
          ),
        ],
      ),
    );
  }
}
