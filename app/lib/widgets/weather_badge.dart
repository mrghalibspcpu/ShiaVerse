import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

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

class _WeatherBadgeState extends State<WeatherBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this, duration: const Duration(seconds: 4),
  )..repeat();
  Timer? _refresh;
  double? _temperature;
  int? _code;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _refresh = Timer.periodic(const Duration(minutes: 15), (_) => unawaited(_load()));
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
        setState(() { _temperature = temperature; _code = code; });
      }
    } catch (_) {
      // Do not leave an old temperature pretending to be a current reading.
      if (mounted && generation == _generation) setState(() { _temperature = null; _code = null; });
    }
  }

  @override
  void dispose() {
    _generation++;
    _refresh?.cancel();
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
