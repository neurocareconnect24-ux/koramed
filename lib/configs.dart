// ignore_for_file: constant_identifier_names

const String APP_NAME = 'KoraMed';
const String APP_TAGLINE = 'Copilote médical & e-Ordonnance sécurisée';
const String DOMAIN_URL = 'https://meet.bonkano.fr';
const String BASE_URL = '$DOMAIN_URL/api/';

/// Active le paiement FedaPay intégré uniquement sur l'APK direct
/// (`--dart-define=DIRECT_FEDAPAY=true`). Désactivé par défaut sur les builds
/// Play Store / App Store pour respecter les règles Google Play & Apple 3.1.1.
const bool kEnableDirectFedaPay =
    bool.fromEnvironment('DIRECT_FEDAPAY', defaultValue: false);

//region E-ordonnance KoraMed
/// URL de vérification encodée dans le QR code de chaque ordonnance.
const String KORAMED_PHARMA_VERIFY_BASE_URL = 'https://koramed.app/rx/';

/// Durée de validité par défaut d'une ordonnance (en jours).
const int kPrescriptionValidityDays = 30;

/// Configuration Firebase Firestore (base nommée du portail pharmacien KoraMed).
const String FIREBASE_API_KEY = 'AIzaSyCI40j9uTXzmOf9bqPuoRvB1DZaFXPXHc0';
const String FIREBASE_AUTH_DOMAIN = 'kivicareneurocare.firebaseapp.com';
const String FIREBASE_PROJECT_ID = 'kivicareneurocare';
const String FIREBASE_STORAGE_BUCKET = 'kivicareneurocare.firebasestorage.app';
const String FIREBASE_MESSAGING_SENDER_ID = '214738954591';
const String FIREBASE_APP_ID = '1:214738954591:web:b2902eb9f2822f3b5f6eea';
const String FIRESTORE_DATABASE_ID = 'ai-studio-91e0a7a2-40c9-44d7-bfa9-a8b9cb287e05';
//endregion

class MedicalSpecialtyItem {
  final String id;
  final String label;
  final String category;
  final String defaultPromptHint;

  const MedicalSpecialtyItem({
    required this.id,
    required this.label,
    required this.category,
    required this.defaultPromptHint,
  });
}

const List<MedicalSpecialtyItem> kMedicalSpecialties = [
  MedicalSpecialtyItem(
    id: 'medecine_generale',
    label: 'Médecine Générale',
    category: 'Soins primaires',
    defaultPromptHint:
        'Insister sur le motif de consultation, l\'anamnèse, les constantes vitales, l\'examen clinique général par appareil, l\'évaluation diagnostique et l\'ordonnance / conduite à tenir.',
  ),
  MedicalSpecialtyItem(
    id: 'pediatrie',
    label: 'Pédiatrie',
    category: 'Mère & Enfant',
    defaultPromptHint:
        'Préciser l\'âge de l\'enfant, les paramètres anthropométriques (poids, taille, PC), le développement psychomoteur, le statut vaccinal, l\'alimentation, l\'examen pédiatrique et les conseils aux parents.',
  ),
  MedicalSpecialtyItem(
    id: 'gynecologie_obstetrique',
    label: 'Gynécologie - Obstétrique',
    category: 'Mère & Enfant',
    defaultPromptHint:
        'Préciser les antécédents gynéco-obstétricaux (gestité, parité, DDR, terme si grossesse), l\'examen gynécologique/obstétrical, l\'échographie éventuelle et le suivi.',
  ),
  MedicalSpecialtyItem(
    id: 'cardiologie',
    label: 'Cardiologie',
    category: 'Spécialités médicales',
    defaultPromptHint:
        'Structurer les facteurs de risque cardiovasculaire, les symptômes (dyspnée NYHA, douleur thoracique, palpitations), la PA/FC, l\'auscultation cardio-pulmonaire, l\'ECG/Écho et l\'adaptation thérapeutique.',
  ),
  MedicalSpecialtyItem(
    id: 'dermatologie',
    label: 'Dermatologie',
    category: 'Spécialités médicales',
    defaultPromptHint:
        'Décrire précisément les lésions élémentaires, leur topographie, leur évolution, la dermoscopie éventuelle, le diagnostic dermatologique et les soins locaux/systémiques.',
  ),
  MedicalSpecialtyItem(
    id: 'gastro_enterologie',
    label: 'Hépato-Gastro-Entérologie',
    category: 'Spécialités médicales',
    defaultPromptHint:
        'Détailler le transit, les douleurs abdominales, les signes digestifs associés, l\'examen abdominal, les bilans biologiques/endoscopiques et la prise en charge.',
  ),
  MedicalSpecialtyItem(
    id: 'pneumologie',
    label: 'Pneumologie',
    category: 'Spécialités médicales',
    defaultPromptHint:
        'Préciser le tabagisme/expositions, la dyspnée, la toux, la SpO2, l\'auscultation pulmonaire, les EFR/imagerie thoracique et le traitement inhalé ou systémique.',
  ),
  MedicalSpecialtyItem(
    id: 'rhumatologie',
    label: 'Rhumatologie',
    category: 'Spécialités médicales',
    defaultPromptHint:
        'Caractériser l\'horaire des douleurs (mécanique vs inflammatoire), le bilan articulaire/rachidien, le retentissement fonctionnel, l\'imagerie et le traitement.',
  ),
  MedicalSpecialtyItem(
    id: 'endocrinologie',
    label: 'Endocrinologie - Diabétologie',
    category: 'Spécialités médicales',
    defaultPromptHint:
        'Préciser l\'équilibre glycémique (HbA1c, glycémies), le poids/IMC, les complications dégénératives, le bilan hormonal, les règles hygiéno-diététiques et le schéma thérapeutique.',
  ),
  MedicalSpecialtyItem(
    id: 'orl',
    label: 'ORL & Chirurgie Cervico-Faciale',
    category: 'Spécialités médico-chirurgicales',
    defaultPromptHint:
        'Détailler la symptomatologie ORL (otologique, rhinologique, pharyngo-laryngée, vertiges), l\'otoscopie/nasofibroscopie, l\'audiométrie et la conduite à tenir.',
  ),
  MedicalSpecialtyItem(
    id: 'ophtalmologie',
    label: 'Ophtalmologie',
    category: 'Spécialités médico-chirurgicales',
    defaultPromptHint:
        'Structurer l\'acuité visuelle (OD/OG), le tonus oculaire, l\'examen à la lampe à fente (segment antérieur), le fond d\'œil et la prescription optique ou médicale.',
  ),
  MedicalSpecialtyItem(
    id: 'urologie_nephrologie',
    label: 'Urologie / Néphrologie',
    category: 'Spécialités médico-chirurgicales',
    defaultPromptHint:
        'Préciser les troubles mictionnels, la fonction rénale (créatinine, DFG), la bandelette urinaire/ECBU, l\'examen clinique et la prise en charge.',
  ),
  MedicalSpecialtyItem(
    id: 'chirurgie_orthopedie',
    label: 'Chirurgie & Orthopédie-Traumatologie',
    category: 'Spécialités médico-chirurgicales',
    defaultPromptHint:
        'Décrire le mécanisme lésionnel ou l\'indication opératoire, l\'examen locomoteur/local, le bilan vasculo-nerveux, l\'imagerie et l\'indication chirurgicale ou orthopédique.',
  ),
  MedicalSpecialtyItem(
    id: 'urgences',
    label: 'Médecine d\'Urgence',
    category: 'Urgences & Soins critiques',
    defaultPromptHint:
        'Format concis d\'urgence : Motif d\'admission, Constantes vitales (PA, FC, FR, SpO2, T°, GCS), Anamnèse ciblée, Examen clinique, Examens complémentaires urgents, Orientation et Prescriptions.',
  ),
  MedicalSpecialtyItem(
    id: 'neurologie',
    label: 'Neurologie',
    category: 'Neurosciences & Santé mentale',
    defaultPromptHint:
        'Détailler l\'anamnèse neurologique, la sémiologie des crises ou déficits, l\'examen neurologique complet (paires crâniennes, motricité, sensibilité, réflexes, coordination), le bilan (IRM, EEG, ENMG) et le traitement.',
  ),
  MedicalSpecialtyItem(
    id: 'psychiatrie_psychologie',
    label: 'Psychiatrie / Psychologie',
    category: 'Neurosciences & Santé mentale',
    defaultPromptHint:
        'Structurer l\'entretien clinique : biographie/contexte, symptomatologie actuelle (humeur, anxiété, sommeil, pensée, perception), évaluation du risque, alliance thérapeutique et projet de soins.',
  ),
  MedicalSpecialtyItem(
    id: 'geriatrie',
    label: 'Gériatrie',
    category: 'Spécialités médicales',
    defaultPromptHint:
        'Évaluer l\'autonomie (ADL/IADL), l\'état cognitif, le statut nutritionnel, le risque de chute, la polymédication (réévaluation de l\'ordonnance) et le maintien à domicile.',
  ),
  MedicalSpecialtyItem(
    id: 'kinesitherapie',
    label: 'Kinésithérapie & Rééducation',
    category: 'Paramédical & Rééducation',
    defaultPromptHint:
        'Bilan diagnostique kinésithérapique (BDK) : motif, évaluation de la douleur (EVA), bilan articulaire et musculaire, bilan fonctionnel, objectifs de rééducation et techniques utilisées.',
  ),
  MedicalSpecialtyItem(
    id: 'sage_femme',
    label: 'Maïeutique (Sage-femme)',
    category: 'Mère & Enfant',
    defaultPromptHint:
        'Suivi de grossesse, post-partum ou gynécologie de prévention : constantes, bien-être maternel et fœtal, allaitement, rééducation périnéale et accompagnement.',
  ),
  MedicalSpecialtyItem(
    id: 'dentisterie',
    label: 'Chirurgie Dentaire / Odontologie',
    category: 'Spécialités médico-chirurgicales',
    defaultPromptHint:
        'Motif bucco-dentaire, examen exo et endobuccal, dents concernées, bilan radiologique (panoramique/rétro-alvéolaire), soins réalisés et plan de traitement.',
  ),
  MedicalSpecialtyItem(
    id: 'soins_infirmiers',
    label: 'Soins Infirmiers (IPA / IDE)',
    category: 'Paramédical & Rééducation',
    defaultPromptHint:
        'Transmissions ciblées (Données, Actions, Résultats), constantes, évaluation des plaies/soins techniques, observance thérapeutique et coordination interprofessionnelle.',
  ),
  MedicalSpecialtyItem(
    id: 'autre',
    label: 'Autre spécialité médicale',
    category: 'Autre',
    defaultPromptHint:
        'Rédiger un compte-rendu médical complet, structuré et professionnel adapté au contexte de la consultation.',
  ),
];

class ReportTemplateItem {
  final String id;
  final String label;
  final String shortLabel;
  final String description;
  final String structurePrompt;

  const ReportTemplateItem({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.description,
    required this.structurePrompt,
  });
}

const List<ReportTemplateItem> kReportTemplates = [
  ReportTemplateItem(
    id: 'consultation_standard',
    label: 'Compte-rendu de consultation classique',
    shortLabel: 'Consultation',
    description: 'Motif, Antécédents, Histoire de la maladie, Examen clinique, Conclusion & Conduite à tenir',
    structurePrompt: '''Format attendu (texte médical brut, SANS astérisques ** ni dièses #) :
MOTIF DE CONSULTATION :
ANTÉCÉDENTS ET CONTEXTE :
HISTOIRE DE LA MALADIE :
EXAMEN CLINIQUE :
CONCLUSION :
CONDUITE À TENIR :''',
  ),
  ReportTemplateItem(
    id: 'soap',
    label: 'Format SOAP (International)',
    shortLabel: 'Format SOAP',
    description: 'Subjectif, Objectif, Analyse (Évaluation), Plan de soins',
    structurePrompt: '''Format attendu (texte médical brut, SANS astérisques ** ni dièses #) :
SUBJECTIF : Plaintes du patient, symptômes décrits, anamnèse.
OBJECTIF : Constantes vitales, données de l'examen physique, résultats d'examens.
ANALYSE : Synthèse clinique, hypothèses diagnostiques, évolution.
PLAN : Traitements prescrits, examens complémentaires demandés, suivi.''',
  ),
  ReportTemplateItem(
    id: 'courrier_confrere',
    label: 'Courrier d\'adressage / Réponse confrère',
    shortLabel: 'Courrier',
    description: 'Lettre médicale rédigée ("Cher Confrère, Chère Consœur...") prête à imprimer',
    structurePrompt: '''Format attendu (courrier médical en texte brut, SANS astérisques ** ni dièses #) :
Cher Confrère, Chère Consœur,
- Paragraphe d'introduction : Motif de la consultation ou de l'adressage du patient.
- Développement clinique : Anamnèse, éléments pertinents de l'examen clinique et examens complémentaires.
- Conclusion et prise en charge proposée.
- Formule de politesse confraternelle.''',
  ),
  ReportTemplateItem(
    id: 'synthese_rapide',
    label: 'Synthèse rapide / Note de suivi',
    shortLabel: 'Synthèse',
    description: 'Résumé synthétique en points clés (idéal pour consultation de suivi ou urgence)',
    structurePrompt: '''Format attendu (texte médical brut, SANS astérisques ** ni dièses #) :
MOTIF ET ÉVOLUTION :
EXAMEN DU JOUR :
DÉCISION THÉRAPEUTIQUE ET SUIVI :''',
  ),
];

/// Quota gratuit offert à l'inscription pour tester ConsultIA
const int kDefaultFreeReportsQuota = 5;

class SubscriptionPlanItem {
  final String id;
  final String title;
  final String badge;
  final int priceXof;
  final String periodLabel;
  final String subtitle;
  final List<String> features;
  final bool isUnlimited;
  final int durationDays;
  final int creditsIncluded;
  final bool isPopular;

  const SubscriptionPlanItem({
    required this.id,
    required this.title,
    required this.badge,
    required this.priceXof,
    required this.periodLabel,
    required this.subtitle,
    required this.features,
    required this.isUnlimited,
    this.durationDays = 0,
    this.creditsIncluded = 0,
    this.isPopular = false,
  });

  String get formattedPriceXof {
    final s = priceXof.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buffer.write(' ');
      }
      buffer.write(s[i]);
    }
    return '${buffer.toString()} FCFA';
  }
}

const List<SubscriptionPlanItem> kSubscriptionPlans = [
  SubscriptionPlanItem(
    id: 'pack_15',
    title: 'Pack 15 Consultations',
    badge: 'À la carte • Sans expiration',
    priceXof: 2500,
    periodLabel: 'paiement unique',
    subtitle: 'Idéal pour les gardes, remplacements ou consultations ponctuelles.',
    isUnlimited: false,
    creditsIncluded: 15,
    features: [
      '15 comptes-rendus médicaux rédigés par IA',
      'Crédits valables sans limite de durée',
      'Toutes les 22 spécialités & 4 formats cliniques',
      'Export PDF avec en-tête du praticien',
    ],
  ),
  SubscriptionPlanItem(
    id: 'monthly_pro',
    title: 'Abonnement Mensuel Pro',
    badge: 'Le plus choisi',
    priceXof: 10000,
    periodLabel: '/ mois (30 jours)',
    subtitle: 'Pour une pratique quotidienne en cabinet, clinique ou hôpital.',
    isUnlimited: true,
    durationDays: 30,
    isPopular: true,
    features: [
      'Comptes-rendus de consultation illimités (30 jours)',
      'Toutes les spécialités médicales & paramédicales',
      'Formats Consultation, SOAP, Courrier confrère & Synthèse',
      'Dossiers patients & historique illimités',
      'Impression et partage PDF sur papier à en-tête',
    ],
  ),
  SubscriptionPlanItem(
    id: 'quarterly_pro',
    title: 'Forfait Trimestriel Pro',
    badge: 'Économisez 17 %',
    priceXof: 25000,
    periodLabel: '/ 3 mois (90 jours)',
    subtitle: 'Soit ~8 330 FCFA / mois pour 3 mois d\'utilisation illimitée.',
    isUnlimited: true,
    durationDays: 90,
    features: [
      'Comptes-rendus de consultation illimités (90 jours)',
      'Toutes les fonctionnalités ConsultIA Pro incluses',
      'Dossiers patients & export PDF illimités',
    ],
  ),
  SubscriptionPlanItem(
    id: 'annual_pro',
    title: 'Forfait Annuel Cabinet',
    badge: 'Meilleur tarif (-25 %)',
    priceXof: 90000,
    periodLabel: '/ an (365 jours)',
    subtitle: 'Soit 7 500 FCFA / mois. Tranquillité totale pendant 1 an.',
    isUnlimited: true,
    durationDays: 365,
    features: [
      'Comptes-rendus de consultation illimités (365 jours)',
      'Économie de 30 000 FCFA sur l\'année',
      'Toutes spécialités, dossiers patients & PDF illimités',
      'Support prioritaire Bonkano',
    ],
  ),
];
