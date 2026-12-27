import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../theme/app_theme.dart';
import '../../widgets/koramed_logo.dart';
import 'auth_controller.dart';
import 'register_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthController controller = Get.put(AuthController());

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: controller.loginFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo officiel KoraMed (horizontal)
                    const Center(
                      child: KoraMedLogo(
                        variant: KoraMedLogoVariant.horizontal,
                        size: 52,
                        showTagline: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Logiciel médical de rédaction de comptes-rendus et e-ordonnances.\nToutes spécialités médicales et paramédicales.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Carte de connexion
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 15,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Connexion Praticien',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Utilisez votre compte ConsultIA ou Bonkano Pro',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: controller.loginIdentifierCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email ou Téléphone',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                            validator: (val) => (val == null || val.trim().isEmpty)
                                ? 'Veuillez saisir votre email ou téléphone'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          Obx(
                            () => TextFormField(
                              controller: controller.loginPasswordCtrl,
                              obscureText: controller.obscurePassword.value,
                              decoration: InputDecoration(
                                labelText: 'Mot de passe',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    controller.obscurePassword.value
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                  onPressed: () => controller.obscurePassword.toggle(),
                                ),
                              ),
                              validator: (val) => (val == null || val.isEmpty)
                                  ? 'Veuillez saisir votre mot de passe'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Obx(
                            () => ElevatedButton(
                              onPressed:
                                  controller.isLoading.value ? null : controller.signIn,
                              child: controller.isLoading.value
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Se connecter'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Inscription ouverte à tous les praticiens
                    OutlinedButton.icon(
                      onPressed: () => Get.to(() => const RegisterScreen()),
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text('Créer un compte Praticien (Toutes spécialités)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryDark,
                        side: const BorderSide(color: AppColors.primary, width: 1.4),
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: controller.continueWithoutAccount,
                      child: const Text(
                        'Continuer directement vers l\'espace consultation',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
