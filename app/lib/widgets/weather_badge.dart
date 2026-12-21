import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// The Urdu word for the WMO weather code Open-Meteo returns.
///
/// The badge paints an icon from the same code; the launcher widget has no such
/// icon set, so it shows this word next to the temperature instead.
String weatherLabelUrdu(int? code) {
  if (code == null) return 'موسم';
  if (code >= 95) return 'طوفان';
  if (code >= 85) return 'برف باری';
  if (code >= 71 && code <= 77) return 'برف باری';
  if (code == 45 || code == 48) return 'دھند';
  if (code >= 61 && code <= 67) return 'بارش';
  if (code >= 80 && code <= 82) return 'تیز بارش';
  if (code >= 51 && code <= 57) return 'پھوار';
  if (code == 3) return 'گھٹا';
  if (code == 2) return 'بادل';
  if (code == 1) return 'ہلکے بادل';
  return 'صاف';
}

/// Open-Meteo's current model estimate for the same coordinates as prayer
/// times. It is not a thermometer reading; never display a fabricated value.
class WeatherBadge extends StatefulWidget {
  const WeatherBadge({super.key, required this.latitude, required this.longitude, required this.size});
  final double latitude;
  final double longitude;
  final double size;

  @override
  State<WeatherBadge> createState() => _WeatherBadgeState();
}

class _WeatherBadgeState extends State<WeatherBadge>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _animation = AnimationController(
    vsync: this, duration: const Duration(seconds: 4),
  )..repeat();
  Timer? _refresh;
  Timer? _retry;
  double? _temperature;
  int? _code;
  int _generation = 0;
  bool _loading = false;

  /// Where the launcher widget reads the same reading. The widget runs in
  /// another process with no HTTP client of its own, so the number it shows is
  /// always the last one the app actually fetched — never a guess, and never
  /// older than [widgetReadingFreshFor].
  static const String widgetTemperatureKey = 'widget_temperature';
  static const String widgetWeatherKey = 'widget_weather';
  static const String widgetWeatherAtKey = 'widget_weather_at';

  /// Older than this and the widget hides the reading instead of presenting a
  /// stale number as the current weather.
  static const Duration widgetReadingFreshFor = Duration(minutes: 90);

  /// While the badge has no reading, it asks again this often. That is how the
  /// temperature appears by itself the moment the phone is back online —
  /// without the reader reopening the app or waiting for a 15-minute tick.
  static const Duration _retryWhileOffline = Duration(seconds: 20);
  static const Duration _refreshEvery = Duration(minutes: 15);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _refresh = Timer.periodic(_refreshEvery, (_) => unawaited(_load()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back to the app counts as a fresh attempt: the phone may have
    // joined a network while the app was in the background.
    if (state == AppLifecycleState.resumed && _temperature == null) {
      unawaited(_load());
    }
  }

  @override
  void didUpdateWidget(covariant WeatherBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude || oldWidget.longitude != widget.longitude) {
      _temperature = null;
      _code = null;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    final generation = ++_generation;
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', <String, String>{
        'latitude': widget.latitude.toString(),
        'longitude': widget.longitude.toString(),
        'current': 'temperature_2m,weather_code',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw const FormatException('weather unavailable');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>;
      final temperature = (current['temperature_2m'] as num).toDouble();
      final code = (current['weather_code'] as num).toInt();
      if (!temperature.isFinite) throw const FormatException('invalid temperature');
      if (mounted && generation == _generation) {
        _retry?.cancel();
        _retry = null;
        setState(() { _temperature = temperature; _code = code; });
      }
      await _publishToWidget(temperature, code);
    } catch (_) {
      // Do not leave an old temperature pretending to be a current reading.
      if (mounted && generation == _generation) {
        setState(() { _temperature = null; _code = null; });
        // Offline, or the request timed out: try again shortly, so the
        // reading shows up as soon as there is a connection.
        _retry?.cancel();
        _retry = Timer(_retryWhileOffline, () {
          if (mounted) unawaited(_load());
        });
        await _clearWidgetReading();
      }
    } finally {
      _loading = false;
    }
  }

  /// Hands the reading to the launcher plate. Failures are silent: a widget
  /// that cannot be told is a widget that simply shows no weather.
  Future<void> _publishToWidget(double temperature, int code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(widgetTemperatureKey, temperature.round().toString());
      await prefs.setString(widgetWeatherKey, weatherLabelUrdu(code));
      await prefs.setInt(widgetWeatherAtKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// A reading that is not current must not stay on the plate.
  Future<void> _clearWidgetReading() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(widgetTemperatureKey);
      await prefs.remove(widgetWeatherKey);
      await prefs.remove(widgetWeatherAtKey);
    } catch (_) {}
  }

  @override
  void dispose() {
    _generation++;
    _refresh?.cancel();
    _retry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    final storm = code != null && code >= 95;
    final rain = code != null && ((code >= 51 && code <= 82) || storm);
    final fog = code == 45 || code == 48;
    final snow = code != null && ((code >= 71 && code <= 77) || (code >= 85 && code <= 86));
    final cloud = code != null && code >= 1 && code <= 3;
    final icon = code == null ? Icons.cloud_off : storm ? Icons.thunderstorm : snow
        ? Icons.ac_unit : rain ? Icons.water_drop : fog
        ? Icons.foggy : cloud ? Icons.cloud : Icons.wb_sunny_rounded;
    final colors = storm ? [const Color(0xff26394b), const Color(0xff596578)]
        : rain ? [const Color(0xff245a7c), const Color(0xff81a5b8)]
        : fog ? [const Color(0xff697b80), const Color(0xffb1b9b5)]
        : cloud ? [const Color(0xff5684a2), const Color(0xffb8d0d6)]
        : [const Color(0xff368aba), const Color(0xfff4b351)];
    return Tooltip(
      message: _temperature == null ? 'موسم دستیاب نہیں • انٹرنیٹ چیک کریں' : 'موجودہ اندازہ • Open-Meteo',
      child: ClipOval(
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, _) => Container(
            width: widget.size, height: widget.size,
            decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors,
            )),
            child: Stack(alignment: Alignment.center, children: <Widget>[
              Transform.translate(
                offset: Offset(math.sin(_animation.value * math.pi * 2) * 3, -widget.size * .17),
                child: Icon(icon, size: widget.size * .42, color: Colors.white.withValues(alpha: .7)),
              ),
              Positioned(
                bottom: widget.size * .12,
                child: Text(_temperature == null ? '—' : '${_temperature!.round()}°',
                  key: const ValueKey<String>('home-temperature'),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: Colors.white, fontSize: widget.size * .29,
                    fontWeight: FontWeight.w900, shadows: const [Shadow(blurRadius: 3, color: Colors.black87)])),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
