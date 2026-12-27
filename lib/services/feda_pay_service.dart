import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:nb_utils/nb_utils.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import 'storage_service.dart';

class FedaPayService {
  final num totalAmount;
  final String description;
  final void Function(Map<String, dynamic>) onComplete;

  static const String _liveApiUrl = 'https://api.fedapay.com/v1/';
  static const String _sandboxApiUrl = 'https://sandbox-api.fedapay.com/v1/';

  FedaPayService({
    required this.totalAmount,
    required this.description,
    required this.onComplete,
  });

  Future<Map<String, dynamic>> _getEnvConfig() async {
    final String response = await rootBundle.loadString('env.json');
    return json.decode(response) as Map<String, dynamic>;
  }

  Future<void> payWithFedaPay(BuildContext context, {String? overridePhone}) async {
    try {
      final env = await _getEnvConfig();
      final bool isLive = env['FEDA_LIVE'] == true;
      final String apiKey = isLive
          ? (env['FEDA_LIVE_KEY'] ?? '').toString()
          : (env['FEDA_SANDBOX_KEY'] ?? '').toString();
      final String baseUrl = isLive ? _liveApiUrl : _sandboxApiUrl;
      final String callbackUrl = isLive
          ? (env['FEDA_CALLBACK_PROD_URL'] ?? '').toString()
          : (env['FEDA_CALLBACK_DEV_URL'] ?? '').toString();

      if (apiKey.isEmpty) {
        toast('Clé API FedaPay manquante dans env.json');
        return;
      }

      final practitioner = StorageService.to.practitioner.value;
      final String rawMobile = (overridePhone ?? practitioner.mobile).trim();
      final String cleanedMobile = rawMobile.replaceAll(RegExp(r'[^0-9+]'), '');
      final String email = practitioner.email.trim().isNotEmpty
          ? practitioner.email.trim()
          : 'praticien@bonkano.fr';

      final Map<String, dynamic> customerPayload = {
        'email': email,
        if (practitioner.firstName.trim().isNotEmpty)
          'firstname': practitioner.firstName.trim(),
        if (practitioner.lastName.trim().isNotEmpty)
          'lastname': practitioner.lastName.trim(),
      };

      if (cleanedMobile.length >= 8) {
        customerPayload['phone_number'] = {
          'number': cleanedMobile,
          'country': 'BJ',
        };
      }

      // ─── ÉTAPE 1 : Créer la transaction FedaPay ───────────────────────────
      final createBody = json.encode({
        'description': description,
        'amount': totalAmount.toDouble(),
        'currency': {'iso': 'XOF'},
        'callback_url': callbackUrl,
        'customer': customerPayload,
      });

      final createResp = await http
          .post(
            Uri.parse('${baseUrl}transactions'),
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json',
            },
            body: createBody,
          )
          .timeout(const Duration(seconds: 30));

      if (createResp.statusCode != 200 && createResp.statusCode != 201) {
        toast('Impossible d\'initialiser la transaction FedaPay (${createResp.statusCode}).');
        return;
      }

      final Map<String, dynamic> createData = json.decode(createResp.body);
      final Map<String, dynamic>? trxData =
          createData['v1/transaction'] as Map<String, dynamic>?;

      final int? trxId = trxData?['id'] as int?;
      if (trxId == null) {
        toast('Identifiant de transaction FedaPay introuvable.');
        return;
      }

      // ─── ÉTAPE 2 : Récupérer le token/URL de paiement ─────────────────────
      final tokenResp = await http
          .post(
            Uri.parse('${baseUrl}transactions/$trxId/token'),
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json',
            },
            body: '{}',
          )
          .timeout(const Duration(seconds: 30));

      if (tokenResp.statusCode != 200 && tokenResp.statusCode != 201) {
        toast('Impossible de générer le lien de paiement FedaPay.');
        return;
      }

      final Map<String, dynamic> tokenData = json.decode(tokenResp.body);
      final String? paymentUrl = tokenData['url'] as String?;

      if (paymentUrl == null || paymentUrl.isEmpty) {
        toast('URL de paiement FedaPay absente.');
        return;
      }

      // ─── ÉTAPE 3 : Ouvrir FedaPay dans le navigateur externe ──────────────
      final Uri uri = Uri.parse(paymentUrl);
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        toast('Impossible d\'ouvrir la page de paiement FedaPay.');
        return;
      }

      // ─── ÉTAPE 4 : Attendre le retour puis vérifier automatiquement ────────
      if (!context.mounted) return;
      await _waitForReturnAndVerify(context, trxId, baseUrl, apiKey);
    } catch (e) {
      toast('Erreur FedaPay : $e');
    }
  }

  Future<void> _waitForReturnAndVerify(
    BuildContext context,
    int trxId,
    String baseUrl,
    String apiKey,
  ) async {
    final observer = _FedaLifecycleObserver();
    WidgetsBinding.instance.addObserver(observer);
    bool cancelled = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: 20),
              const Text(
                'Paiement FedaPay en cours…',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Validez votre paiement Mobile Money ou Carte sur FedaPay puis revenez sur ConsultIA. La vérification est automatique.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    observer.forceComplete();
                  },
                  child: const Text('J\'ai payé • Vérifier maintenant'),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () {
                  cancelled = true;
                  observer.forceComplete();
                },
                child: const Text(
                  'Annuler',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await observer.waitForResume(timeout: const Duration(minutes: 10));
    WidgetsBinding.instance.removeObserver(observer);

    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    if (cancelled) return;

    await Future.delayed(const Duration(seconds: 2));
    await _verifyWithRetries(trxId, baseUrl, apiKey);
  }

  Future<void> _verifyWithRetries(
    int trxId,
    String baseUrl,
    String apiKey,
  ) async {
    const int maxRetries = 5;
    const Duration delay = Duration(seconds: 4);

    for (int i = 1; i <= maxRetries; i++) {
      try {
        final resp = await http
            .get(
              Uri.parse('${baseUrl}transactions/$trxId'),
              headers: {
                'Authorization': 'Bearer $apiKey',
                'Content-Type': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 30));

        final data = json.decode(resp.body) as Map<String, dynamic>;
        final trxMap = data['v1/transaction'] as Map<String, dynamic>?;
        final status = (trxMap?['status'] as String?) ?? 'unknown';

        if (status == 'approved' || status == 'transferred') {
          toast('Paiement FedaPay validé avec succès !');
          onComplete({'transaction_id': trxId.toString()});
          return;
        } else if (status == 'pending' && i < maxRetries) {
          await Future.delayed(delay);
        } else if (status == 'pending') {
          toast(
            'Paiement toujours en attente de confirmation FedaPay. Si vous avez été débité, réessayez dans quelques secondes.',
          );
          return;
        } else {
          toast('Paiement non validé (statut : $status).');
          return;
        }
      } catch (e) {
        if (i == maxRetries) {
          toast('Erreur lors de la vérification du paiement : $e');
        } else {
          await Future.delayed(delay);
        }
      }
    }
  }
}

class _FedaLifecycleObserver extends WidgetsBindingObserver {
  bool _wentToBackground = false;
  final _done = _SafeCompleter<void>();

  Future<void> waitForResume({required Duration timeout}) =>
      _done.future.timeout(timeout, onTimeout: () {});

  void forceComplete() => _done.complete();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _wentToBackground = true;
    }
    if (state == AppLifecycleState.resumed && _wentToBackground) {
      _done.complete();
    }
  }
}

class _SafeCompleter<T> {
  final _c = Completer<T>();
  bool _done = false;

  Future<T> get future => _c.future;

  void complete([T? value]) {
    if (!_done) {
      _done = true;
      _c.complete(value);
    }
  }
}
