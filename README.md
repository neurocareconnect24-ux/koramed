# ConsultIA — Scribe Médical IA Universel

Application Flutter autonome dédiée à la **rédaction automatique de comptes-rendus médicaux par écoute des consultations**, adressée à **tous les praticiens** (Médecine Générale, Pédiatrie, Cardiologie, Gynécologie-Obstétrique, Dermatologie, Urgences, Chirurgie, Neurologie, Psychiatrie, Kinésithérapie, Sage-femme, Soins infirmiers, etc.).

## Architecture du Projet (`D:\NEUROPSY\ConsultIA`)

- [`lib/configs.dart`](lib/configs.dart) : Configuration serveur (`https://meet.bonkano.fr/api/`), catalogue de **22 spécialités médicales** avec consignes cliniques dédiées (`kMedicalSpecialties`) et **4 formats de rédaction** (`kReportTemplates` : Consultation classique, Format SOAP, Courrier confrère, Synthèse rapide).
- [`lib/models/practitioner_model.dart`](lib/models/practitioner_model.dart) : Modèle du profil praticien et de son en-tête professionnel pour les exports PDF.
- [`lib/models/copilot_report_model.dart`](lib/models/copilot_report_model.dart) : Modèle de compte-rendu médical (synchronisé serveur + sauvegarde locale).
- [`lib/services/api_service.dart`](lib/services/api_service.dart) : Authentification multi-rôle, inscription ouverte à tout praticien, envoi audio (`POST /api/copilot/analyze`) avec spécialité & format, et récupération de l'historique.
- [`lib/services/pdf_service.dart`](lib/services/pdf_service.dart) : Génération de PDF médical au format A4 avec en-tête complet du praticien, impression directe et partage (WhatsApp, Email, etc.).
- [`lib/screens/copilot/copilot_screen.dart`](lib/screens/copilot/copilot_screen.dart) & [`lib/screens/copilot/copilot_controller.dart`](lib/screens/copilot/copilot_controller.dart) :
  - Sélecteur de spécialité médicale et de format de compte-rendu.
  - Enregistrement vocal AAC (`.m4a`) avec chronomètre, mode **Pause / Reprise** et maintien de l'écran actif (`wakelock_plus`) pendant les longues consultations.
  - Éditeur du compte-rendu généré, copie en 1 clic, export PDF et partage.
- [`lib/screens/history/history_screen.dart`](lib/screens/history/history_screen.dart) : Historique complet avec recherche instantanée et filtrage par spécialité.
- [`lib/screens/profile/profile_screen.dart`](lib/screens/profile/profile_screen.dart) : Paramétrage de l'en-tête PDF du praticien (Titre, Nom, Spécialité par défaut, Cabinet/Clinique, Adresse, Téléphone, N° Ordre/RPPS).
- [`backend_laravel/DoctorCopilotController.php`](backend_laravel/DoctorCopilotController.php) : Contrôleur Laravel mis à jour pour adapter dynamiquement le prompt IA à la spécialité et au format de document envoyés par **ConsultIA**, tout en restant 100% rétrocompatible avec **Bonkano Pro**.

## Commandes utiles

```bash
cd D:\NEUROPSY\ConsultIA
flutter pub get
flutter run
# Pour compiler l'APK Android :
flutter build apk --release
```
