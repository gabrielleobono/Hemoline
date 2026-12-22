/// Horaires d'ouverture d'une pharmacie (champ Firestore `openingHours`),
/// saisis dans le back-office.
///
/// Même format que l'admin : une plage par jour (`mon`…`sun`), "HH:MM-HH:MM",
/// chaîne vide = fermé ce jour-là, "00:00-24:00" = 24 h/24. Une fin antérieure
/// au début déborde sur le lendemain (ex. "20:00-02:00").
///
/// Les calculs se font à l'heure du Cameroun (UTC+1, sans heure d'été),
/// quel que soit le fuseau du téléphone.
class OpeningHours {
  const OpeningHours(this.ranges);

  static const keys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  static const dayNames = [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];
  static const allDay = '00:00-24:00';
  static const _utcOffset = Duration(hours: 1);
  static final _range = RegExp(
    r'^([01]\d|2[0-3]):([0-5]\d)-(([01]\d|2[0-3]):([0-5]\d)|24:00)$',
  );

  /// Plage par jour, lundi en premier (7 éléments).
  final List<String> ranges;

  /// Lit la valeur Firestore ; null si absente, vide ou illisible.
  static OpeningHours? fromFirestore(Object? value) {
    if (value is! Map) return null;
    final ranges = [
      for (final key in keys)
        value[key] is String && _isValid(value[key] as String)
            ? value[key] as String
            : '',
    ];
    if (ranges.every((r) => r.isEmpty)) return null;
    return OpeningHours(ranges);
  }

  Map<String, String> toMap() => {
    for (var i = 0; i < 7; i++) keys[i]: ranges[i],
  };

  static bool _isValid(String range) {
    if (range.isEmpty || range == allDay) return true;
    return _range.hasMatch(range) &&
        range.substring(0, 5) != range.substring(6);
  }

  /// Heure murale au Cameroun, portée par un DateTime UTC.
  static DateTime _wallClock(DateTime instant) =>
      instant.toUtc().add(_utcOffset);

  /// Plages ouvertes, en minutes depuis minuit le jour de [wall], de la
  /// veille à J+7, fusionnées quand elles se touchent (ex. 24 h/24).
  List<(int, int)> _intervals(DateTime wall) {
    final out = <(int, int)>[];
    for (var offset = -1; offset <= 7; offset++) {
      final weekday = (wall.weekday - 1 + offset) % 7; // 0 = lundi
      final range = ranges[weekday];
      if (range.isEmpty) continue;
      final open = _minutes(range.substring(0, 5));
      var close = _minutes(range.substring(6));
      if (close <= open) close += 1440;
      final start = offset * 1440 + open;
      final end = offset * 1440 + close;
      if (out.isNotEmpty && start <= out.last.$2) {
        final last = out.removeLast();
        out.add((last.$1, end > last.$2 ? end : last.$2));
      } else {
        out.add((start, end));
      }
    }
    return out;
  }

  static int _minutes(String time) =>
      int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3, 5));

  bool isOpenAt(DateTime instant) => statusAt(instant).isOpen;

  /// Ouvert ou fermé à [instant], avec la prochaine échéance en clair :
  /// « ferme à 20 h », « ouvre demain à 8 h », « ouvre lundi à 8 h ».
  OpeningStatus statusAt(DateTime instant) {
    final wall = _wallClock(instant);
    final now = wall.hour * 60 + wall.minute;
    final intervals = _intervals(wall);

    for (final (start, end) in intervals) {
      if (now >= start && now < end) {
        if (end - now >= 7 * 1440) {
          return const OpeningStatus(isOpen: true, detail: '24 h/24');
        }
        return OpeningStatus(
          isOpen: true,
          detail: 'ferme ${_when(wall, end, closing: true)}',
        );
      }
    }
    for (final (start, _) in intervals) {
      if (start > now) {
        return OpeningStatus(
          isOpen: false,
          detail: 'ouvre ${_when(wall, start)}',
        );
      }
    }
    return const OpeningStatus(isOpen: false, detail: '');
  }

  /// « à 20 h », « à minuit », « demain à 8 h », « lundi à 8 h 30 ».
  String _when(DateTime wall, int minute, {bool closing = false}) {
    var day = minute ~/ 1440;
    var time = minute % 1440;
    if (closing && time == 0) {
      // Fermeture à minuit : rattachée à la journée qui se termine.
      return day <= 1 ? 'à minuit' : '${_dayLabel(wall, day - 1)} à minuit';
    }
    final at = 'à ${formatTime(time)}';
    return day == 0 ? at : '${_dayLabel(wall, day)} $at';
  }

  String _dayLabel(DateTime wall, int offset) {
    if (offset == 1) return 'demain';
    return dayNames[(wall.weekday - 1 + offset) % 7].toLowerCase();
  }

  /// 480 => « 8 h », 450 => « 7 h 30 ».
  static String formatTime(int minutes) {
    final h = (minutes ~/ 60) % 24;
    final m = minutes % 60;
    return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
  }

  /// « 8 h – 20 h », « 24 h/24 », « Fermé ».
  static String formatRange(String range) {
    if (range.isEmpty) return 'Fermé';
    if (range == allDay) return '24 h/24';
    return '${formatTime(_minutes(range.substring(0, 5)))} – '
        '${formatTime(_minutes(range.substring(6)))}';
  }

  /// Jour de la semaine au Cameroun (0 = lundi), pour surligner aujourd'hui.
  static int todayIndex(DateTime instant) => _wallClock(instant).weekday - 1;
}

class OpeningStatus {
  const OpeningStatus({required this.isOpen, required this.detail});

  final bool isOpen;

  /// Prochaine échéance (« ferme à 20 h ») ; vide si aucune.
  final String detail;
}
