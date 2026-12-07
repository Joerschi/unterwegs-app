import 'package:home_widget/home_widget.dart';

import 'format.dart';
import 'models.dart';
import 'system.dart';

/// Hält das Startbildschirm-Widget „Tour starten“ aktuell.
class TourWidget {
  static Future<void> update({required bool recording, bool paused = false, Tour? tour}) async {
    try {
      String status = 'Bereit für die nächste Tour';
      if (recording && tour != null) {
        final st = tour.stats;
        status = '${paused ? 'Pausiert' : 'Läuft'} · ${fmtDistance(st.distance)} · ↑ ${st.ascent.round()} m';
      }
      await HomeWidget.saveWidgetData<bool>('recording', recording);
      await HomeWidget.saveWidgetData<String>('status', status);
      final apps = await SystemService.motoApps();
      await HomeWidget.saveWidgetData<String>('motoApps', apps.map((a) => a['label'] ?? '').join(', '));
      await HomeWidget.updateWidget(androidName: 'TourWidgetProvider');
    } catch (_) {
      // Widget ist optional
    }
  }
}
