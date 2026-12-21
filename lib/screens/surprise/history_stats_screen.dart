import 'package:flutter/material.dart';

import '../../services/app_language_service.dart';
import '../../services/poi_history_service.dart';

class HistoryStatsScreen extends StatefulWidget {
  const HistoryStatsScreen({super.key});

  @override
  State<HistoryStatsScreen> createState() =>
      _HistoryStatsScreenState();
}

class _HistoryStatsScreenState
    extends State<HistoryStatsScreen> {
  final PoiHistoryService _historyService =
  PoiHistoryService();

  static const _background = Color(0xFF0B2028);
  static const _cardColor = Color(0xFF142F3B);
  static const _turquoise = Color(0xFF10D9D1);
  static const _secondaryText = Color(0xFF9BB5C1);
  static const _green = Color(0xFF57D38C);

  bool _isLoading = true;
  int _visitedCount = 0;
  int _selectedCount = 0;
  int _generatedCount = 0;

  List<PoiHistoryEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _cardColor,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          icon: const Icon(
            Icons.delete_outline,
            color: Colors.redAccent,
            size: 36,
          ),
          title: Text(
            AppLanguageService.tr(
              lv: 'Notīrīt vēsturi?',
              en: 'Clear history?',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            AppLanguageService.tr(
              lv: 'Tiks dzēsta visa POI vēsture un apmeklējumu dati.',
              en: 'All POI history and visited data will be deleted.',
            ),
            style: const TextStyle(
              color: _secondaryText,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: Text(
                AppLanguageService.tr(
                  lv: 'Atcelt',
                  en: 'Cancel',
                ),
                style: const TextStyle(
                  color: _turquoise,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: Text(
                AppLanguageService.tr(
                  lv: 'Dzēst',
                  en: 'Delete',
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await _historyService.clearHistory();

    if (!mounted) return;

    await _loadStats();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _cardColor,
        content: Text(
          AppLanguageService.tr(
            lv: 'Vēsture notīrīta',
            en: 'History cleared',
          ),
          style: const TextStyle(
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Future<void> _loadStats() async {
    final history = await _historyService.loadHistory();

    final entries = history.values.where((entry) {
      return entry.selectedCount > 0 || entry.visited;
    }).toList();

    entries.sort((a, b) {
      if (a.visited != b.visited) {
        return b.visited ? 1 : -1;
      }

      final activityA =
          a.selectedCount + a.generatedCount;
      final activityB =
          b.selectedCount + b.generatedCount;

      return activityB.compareTo(activityA);
    });

    if (!mounted) return;

    setState(() {
      _entries = entries;

      _visitedCount =
          entries.where((entry) => entry.visited).length;

      _selectedCount = entries.fold<int>(
        0,
            (sum, entry) => sum + entry.selectedCount,
      );

      _generatedCount = entries.fold<int>(
        0,
            (sum, entry) => sum + entry.generatedCount,
      );

      _isLoading = false;
    });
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
            lv: 'Mana vēsture',
            en: 'My History',
          ),
          style: const TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.delete_outline,
              color: _secondaryText,
            ),
            tooltip: AppLanguageService.tr(
              lv: 'Notīrīt vēsturi',
              en: 'Clear history',
            ),
            onPressed: _confirmClearHistory,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(
          color: _turquoise,
        ),
      )
          : ListView(
        padding: const EdgeInsets.fromLTRB(
          16, 16, 16, 28,
        ),
        children: [
          _statCard(
            title: AppLanguageService.tr(
              lv: 'Apmeklētie POI',
              en: 'Visited POIs',
            ),
            value: _visitedCount.toString(),
            icon: Icons.check_circle_outline,
            accent: _green,
          ),
          const SizedBox(height: 12),
          _statCard(
            title: AppLanguageService.tr(
              lv: 'Izvēlētie POI kopā',
              en: 'Selected POIs total',
            ),
            value: _selectedCount.toString(),
            icon: Icons.touch_app_outlined,
          ),
          const SizedBox(height: 12),
          _statCard(
            title: AppLanguageService.tr(
              lv: 'Ģenerētie POI kopā',
              en: 'Generated POIs total',
            ),
            value: _generatedCount.toString(),
            icon: Icons.auto_awesome,
          ),
          const SizedBox(height: 28),
          Text(
            AppLanguageService.tr(
              lv: 'POI vēsture',
              en: 'POI History',
            ),
            style: const TextStyle(
              color: _turquoise,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          if (_entries.isEmpty)
            _buildEmptyState()
          else
            ..._entries.map(_historyTile),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _turquoise.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.history,
            color: _turquoise,
            size: 44,
          ),
          const SizedBox(height: 14),
          Text(
            AppLanguageService.tr(
              lv: 'Vēsture vēl ir tukša',
              en: 'History is still empty',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLanguageService.tr(
              lv: 'Izvēlies vai apmeklē POI, un tie parādīsies šeit.',
              en: 'Select or visit POIs, and they will appear here.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _secondaryText,
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyTile(PoiHistoryEntry entry) {
    final subtitleParts = <String>[
      AppLanguageService.tr(
        lv: 'Izvēlēts: ${entry.selectedCount}',
        en: 'Selected: ${entry.selectedCount}',
      ),
      AppLanguageService.tr(
        lv: 'Ģenerēts: ${entry.generatedCount}',
        en: 'Generated: ${entry.generatedCount}',
      ),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: entry.visited
            ? const Color(0xFF12382F)
            : _cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: entry.visited
              ? _green.withValues(alpha: 0.30)
              : _turquoise.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: entry.visited
                  ? _green.withValues(alpha: 0.14)
                  : _turquoise.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              entry.visited
                  ? Icons.check_circle_outline
                  : Icons.place_outlined,
              color: entry.visited
                  ? _green
                  : _turquoise,
              size: 25,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name.isEmpty
                      ? AppLanguageService.tr(
                    lv: 'Bez nosaukuma',
                    en: 'Unnamed',
                  )
                      : entry.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                if (entry.visited) ...[
                  Text(
                    AppLanguageService.tr(
                      lv: '✓ Apmeklēts',
                      en: '✓ Visited',
                    ),
                    style: const TextStyle(
                      color: _green,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  subtitleParts.join(' • '),
                  style: const TextStyle(
                    color: _secondaryText,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    Color accent = _turquoise,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF163440),
            Color(0xFF132733),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _turquoise.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF7135DC),
                  Color(0xFFAA65FF),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 27,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}