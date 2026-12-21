import 'package:flutter/material.dart';

import '../../services/app_language_service.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B2028),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B2028),
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          AppLanguageService.tr(
            lv: 'Kā lietot Surprise Ride',
            en: 'How to use Surprise Ride',
          ),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _HelpStep(
              icon: Icons.place,
              title: AppLanguageService.tr(
                lv: '1. Izvēlies sākumpunktu',
                en: '1. Choose a starting point',
              ),
              text: AppLanguageService.tr(
                lv: 'Ieraksti pilsētu, izmanto savu atrašanās vietu vai izvēlies punktu kartē.',
                en: 'Enter a city, use your current location, or choose a point on the map.',
              ),
            ),
            _HelpStep(
              icon: Icons.radar,
              title: AppLanguageService.tr(
                lv: '2. Iestati rādiusu',
                en: '2. Set the radius',
              ),
              text: AppLanguageService.tr(
                lv: 'Izvēlies, cik tālu ap sākumpunktu lietotne meklēs interesantus objektus.',
                en: 'Choose how far around the starting point the app should search for interesting places.',
              ),
            ),
            _HelpStep(
              icon: Icons.travel_explore,
              title: AppLanguageService.tr(
                lv: '3. Atrodi apskates vietas',
                en: '3. Find places to visit',
              ),
              text: AppLanguageService.tr(
                lv: 'Lietotne sameklē apskates vietas un piedāvā dažādus objektu tipus. Objektus vari izvēlēties gan no saraksta, gan tieši kartē.',
                en: 'The app finds different types of interesting places. You can select places from the list or directly on the map.',
              ),
            ),
            _HelpStep(
              icon: Icons.timer,
              title: AppLanguageService.tr(
                lv: '4. Izvēlies apmeklējuma laiku',
                en: '4. Choose visit time',
              ),
              text: AppLanguageService.tr(
                lv: 'Katram objektam izvēlies 15, 45 vai 90 minūtes. No tā tiek aprēķināts kopējais maršruta laiks.',
                en: 'Choose 15, 45, or 90 minutes for each place. This is used to calculate the total route time.',
              ),
            ),
            _HelpStep(
              icon: Icons.route,
              title: AppLanguageService.tr(
                lv: '5. Apskati maršrutu',
                en: '5. Preview the route',
              ),
              text: AppLanguageService.tr(
                lv: 'Pārbaudi objektu secību, kopējo laiku un karti. Maršrutu vari atvērt arī Google Maps.',
                en: 'Check the order of places, total time, and map. You can also open the route in Google Maps.',
              ),
            ),
            _HelpStep(
              icon: Icons.history,
              title: AppLanguageService.tr(
                lv: '6. Vēsture un apmeklētie objekti',
                en: '6. History and visited places',
              ),
              text: AppLanguageService.tr(
                lv: 'Atzīmē apmeklētos objektus un vēlāk vari paslēpt tos no jauniem piedāvājumiem.',
                en: 'Mark visited places and later hide them from new suggestions.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpStep extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _HelpStep({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF163440),
            Color(0xFF112833),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF10D9D1)
              .withValues(alpha: 0.16),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF7135D9),
                  Color(0xFFA45CFF),
                ],
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF10D9D1),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: Color(0xFFCFDFE5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}