
import 'package:flutter/material.dart';

import '../../services/route_history_service.dart';
import 'surprise_route_screen.dart';
import '../../services/app_language_service.dart';

class SavedRoutesScreen extends StatefulWidget {
  const SavedRoutesScreen({super.key});

  @override
  State<SavedRoutesScreen> createState() =>
      _SavedRoutesScreenState();
}

class _SavedRoutesScreenState
    extends State<SavedRoutesScreen> {
  final RouteHistoryService _service = RouteHistoryService();

  static const _background = Color(0xFF071C24);
  static const _cardColor = Color(0xFF102D36);
  static const _turquoise = Color(0xFF10D9D1);
  static const _violet = Color(0xFF9B5CFF);
  static const _mutedText = Color(0xFF9FB8C2);

  bool _isLoading = true;
  List<SavedRoute> _routes = [];

  @override
  void initState() {
    super.initState();
    _loadRoutes();
  }

  Future<void> _loadRoutes() async {
    final routes = await _service.loadRoutes();

    if (!mounted) return;

    setState(() {
      _routes = routes;
      _isLoading = false;
    });
  }

  Future<void> _clearRoutes() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
        title: Text(
          AppLanguageService.tr(
            lv: 'Dzēst visus maršrutus?',
            en: 'Delete all routes?',
          ),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          AppLanguageService.tr(
            lv: 'Visi saglabātie maršruti tiks dzēsti.',
            en: 'All saved routes will be deleted.',
          ),
          style: const TextStyle(color: _mutedText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              AppLanguageService.tr(
                lv: 'Atcelt',
                en: 'Cancel',
              ),
              style: const TextStyle(color: _turquoise),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              AppLanguageService.tr(
                lv: 'Dzēst',
                en: 'Delete',
              ),
              style: const TextStyle(
                color: Color(0xFFFF647C),
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _service.clearRoutes();
    await _loadRoutes();
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.'
        '${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _violet.withValues(alpha: 0.12),
                border: Border.all(
                  color: _violet.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(
                Icons.route_rounded,
                color: _violet,
                size: 44,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              AppLanguageService.tr(
                lv: 'Saglabātu maršrutu vēl nav',
                en: 'No saved routes yet',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              AppLanguageService.tr(
                lv: 'Tavi saglabātie piedzīvojumi parādīsies šeit.',
                en: 'Your saved adventures will appear here.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _mutedText,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteCard(SavedRoute route) {
    final visiblePois = route.pois.where((p) {
      final name = p.name.trim().toLowerCase();

      return name != 'atpakaļ uz sākumpunktu' &&
          name != 'back to start point';
    }).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF163541),
            Color(0xFF102832),
          ],
        ),
        border: Border.all(
          color: _turquoise.withValues(alpha: 0.15),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SurpriseRouteScreen(
                  route: route.pois,
                  start: route.start,
                  apiKey: '',
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF7135D9),
                            Color(0xFFA45BFF),
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.route_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLanguageService.tr(
                              lv: 'Saglabāts maršruts',
                              en: 'Saved route',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatDate(route.createdAt),
                            style: const TextStyle(
                              color: _mutedText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _violet.withValues(alpha: 0.18),
                        border: Border.all(
                          color: _violet.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        '${visiblePois.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                const SizedBox(height: 14),
                Text(
                  visiblePois
                      .take(4)
                      .map((p) => p.name)
                      .join('  →  '),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                if (visiblePois.length > 4) ...[
                  const SizedBox(height: 6),
                  Text(
                    AppLanguageService.tr(
                      lv: '+ vēl ${visiblePois.length - 4}',
                      en: '+ ${visiblePois.length - 4} more',
                    ),
                    style: const TextStyle(
                      color: _mutedText,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      AppLanguageService.tr(
                        lv: 'Atvērt maršrutu',
                        en: 'Open route',
                      ),
                      style: const TextStyle(
                        color: _turquoise,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: _turquoise,
                      size: 19,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          AppLanguageService.tr(
            lv: 'Mani maršruti',
            en: 'My Routes',
          ),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            color: _mutedText,
            onPressed: _routes.isEmpty ? null : _clearRoutes,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(
          child: CircularProgressIndicator(
            color: _turquoise,
          ),
        )
            : _routes.isEmpty
            ? _buildEmptyState()
            : ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            16, 12, 16, 24,
          ),
          itemCount: _routes.length,
          itemBuilder: (context, index) {
            return _buildRouteCard(_routes[index]);
          },
        ),
      ),
    );
  }
}
