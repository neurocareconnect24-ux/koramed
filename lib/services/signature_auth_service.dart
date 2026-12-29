import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:nb_utils/nb_utils.dart';
import '../theme/app_theme.dart';
import 'storage_service.dart';

/// Service de confirmation d'identité du praticien avant signature d'une e-ordonnance :
/// - Biométrie (Face ID / Empreinte) sur Android/iOS si activée et disponible
/// - Code PIN praticien à 4 chiffres en secours (ou sur Web)
class SignatureAuthService {
  static final LocalAuthentication _localAuth = LocalAuthentication();

  static Future<bool> _canUseBiometrics() async {
    if (kIsWeb) return false;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  /// Demande la confirmation du praticien avant de signer une e-ordonnance.
  /// Retourne `true` si l'identité est confirmée, `false` si annulé.
  static Future<bool> confirmPractitionerIdentity(BuildContext context) async {
    final storage = StorageService.to;
    final savedPin = await storage.readSignaturePin();

    // 1. Première signature : inviter à définir un Code PIN à 4 chiffres
    if (savedPin == null || savedPin.isEmpty) {
      if (!context.mounted) return false;
      return setupOrChangePinDialog(context, isInitialSetup: true);
    }

    // 2. Biométrie si disponible et activée
    if (storage.biometricSignEnabled.value && await _canUseBiometrics()) {
      try {
        final ok = await _localAuth.authenticate(
          localizedReason:
              'Confirmez votre identité pour signer électroniquement cette ordonnance',
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
          ),
        );
        if (ok) return true;
      } catch (_) {}
    }

    // 3. Fallback (ou Web) : Code PIN à 4 chiffres
    if (!context.mounted) return false;
    return _verifyPinDialog(context, savedPin);
  }

  static Future<bool> setupOrChangePinDialog(
    BuildContext context, {
    bool isInitialSetup = false,
  }) async {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final canBio = await _canUseBiometrics();
    bool enableBio = StorageService.to.biometricSignEnabled.value;

    if (!context.mounted) {
      pinCtrl.dispose();
      confirmCtrl.dispose();
      return false;
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: !isInitialSetup,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isInitialSetup
                      ? 'Sécuriser vos signatures'
                      : 'Modifier le Code PIN de signature',
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isInitialSetup
                      ? 'Définissez un Code PIN personnel à 4 chiffres pour authentifier chaque ordonnance signée en votre nom.'
                      : 'Choisissez votre nouveau Code PIN à 4 chiffres.',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Code PIN (4 chiffres)',
                    counterText: '',
                    prefixIcon: Icon(Icons.pin_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  decoration: const InputDecoration(
                    labelText: 'Confirmer le Code PIN',
                    counterText: '',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                if (canBio) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Activer Face ID / Empreinte',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    value: enableBio,
                    activeThumbColor: AppColors.accent,
                    onChanged: (v) => setDialogState(() => enableBio = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                final pin = pinCtrl.text.trim();
                final conf = confirmCtrl.text.trim();
                if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                  toast('Le Code PIN doit contenir exactement 4 chiffres.');
                  return;
                }
                if (pin != conf) {
                  toast('Les deux codes PIN ne correspondent pas.');
                  return;
                }
                await StorageService.to.saveSignaturePin(pin);
                await StorageService.to.setBiometricSignEnabled(enableBio);
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: Text(isInitialSetup ? 'Enregistrer et signer' : 'Enregistrer'),
            ),
          ],
        ),
      ),
    );

    pinCtrl.dispose();
    confirmCtrl.dispose();
    return result == true;
  }

  static Future<bool> _verifyPinDialog(
    BuildContext context,
    String expectedPin,
  ) async {
    final pinCtrl = TextEditingController();
    final practitioner = StorageService.to.practitioner.value;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Confirmer la signature',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Saisissez votre Code PIN praticien (${practitioner.fullName}) pour signer électroniquement cette ordonnance.',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Code PIN à 4 chiffres',
                counterText: '',
                prefixIcon: Icon(Icons.pin_outlined),
              ),
              onSubmitted: (_) {
                if (pinCtrl.text.trim() == expectedPin) {
                  Navigator.of(ctx).pop(true);
                } else {
                  toast('Code PIN incorrect.');
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
            onPressed: () {
              if (pinCtrl.text.trim() == expectedPin) {
                Navigator.of(ctx).pop(true);
              } else {
                toast('Code PIN incorrect.');
              }
            },
            child: const Text('Valider et Signer'),
          ),
        ],
      ),
    );

    pinCtrl.dispose();
    return result == true;
  }
}
