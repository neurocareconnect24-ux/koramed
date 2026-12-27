import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_theme.dart';

enum KoraMedLogoVariant {
  /// Uniquement le monogramme « K » en ondes/cordes.
  icon,

  /// Le « K » suivi du texte « Kora » (#0C4B43) et « Med » (#10B981).
  horizontal,
}

/// Composant vectoriel SVG officiel du logo KoraMed.
class KoraMedLogo extends StatelessWidget {
  final KoraMedLogoVariant variant;
  final double size;
  final bool onDark;
  final bool monochrome;
  final bool showTagline;

  const KoraMedLogo({
    super.key,
    this.variant = KoraMedLogoVariant.horizontal,
    this.size = 36,
    this.onDark = false,
    this.monochrome = false,
    this.showTagline = false,
  });

  /// Génère le SVG vectoriel pur du monogramme « K » en 4 ondes/cordes.
  /// - [monochrome] = true : rendu noir/gris foncé compatible impression N&B.
  /// - [onDark] = true : rendu blanc/menthe clair sur fond émeraude profond.
  static String buildIconSvg({
    bool monochrome = false,
    bool onDark = false,
  }) {
    final String stemColor = monochrome
        ? '#111827'
        : (onDark ? '#FFFFFF' : '#0C4B43');
    final String armColor = monochrome
        ? '#374151'
        : (onDark ? '#6EE7B7' : '#10B981');

    return '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" fill="none">
  <!-- Tige gauche : 4 cordes/ondes parallèles -->
  <path d="M22 10 C25 32, 14 60, 14 90" stroke="$stemColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M30 10 C33 32, 22 60, 22 90" stroke="$stemColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M38 10 C41 32, 30 60, 30 90" stroke="$stemColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M46 10 C49 32, 38 60, 38 90" stroke="$stemColor" stroke-width="4.2" stroke-linecap="round"/>

  <!-- Branche supérieure droite : 4 ondes montantes -->
  <path d="M24 52 C34 38, 52 28, 63 10" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M31 54 C41 40, 59 29, 71 10" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M38 56 C48 42, 66 30, 79 10" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M45 58 C55 44, 73 31, 87 10" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>

  <!-- Branche inférieure droite : 4 ondes descendantes -->
  <path d="M25 56 C42 58, 54 72, 62 90" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M32 54 C49 56, 62 71, 70 90" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M39 52 C56 54, 70 70, 78 90" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M46 50 C63 52, 78 69, 86 90" stroke="$armColor" stroke-width="4.2" stroke-linecap="round"/>
</svg>''';
  }

  @override
  Widget build(BuildContext context) {
    final iconWidget = SvgPicture.string(
      buildIconSvg(monochrome: monochrome, onDark: onDark),
      width: size,
      height: size,
      fit: BoxFit.contain,
    );

    if (variant == KoraMedLogoVariant.icon) {
      return iconWidget;
    }

    final Color koraColor = monochrome
        ? const Color(0xFF111827)
        : (onDark ? Colors.white : AppColors.primary);
    final Color medColor = monochrome
        ? const Color(0xFF374151)
        : (onDark ? const Color(0xFF6EE7B7) : AppColors.accent);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        iconWidget,
        SizedBox(width: size * 0.25),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: size * 0.62,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.05,
                ),
                children: [
                  TextSpan(text: 'Kora', style: TextStyle(color: koraColor)),
                  TextSpan(text: 'Med', style: TextStyle(color: medColor)),
                ],
              ),
            ),
            if (showTagline)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'COPILOTE MÉDICAL & E-ORDONNANCE',
                  style: TextStyle(
                    fontSize: (size * 0.19).clamp(8.5, 11.0),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: onDark ? Colors.white70 : AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
