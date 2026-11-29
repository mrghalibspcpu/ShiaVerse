import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../astro/hijri_calendar.dart';
import '../astro/lunar_hijri.dart';
import '../astro/prayer_format.dart';
import '../services/prayer_controller.dart';
import '../services/prayer_scope.dart';
import '../widgets/glass_panel.dart';
import '../widgets/section_background.dart';

/// The crescent that opens the Hijri month, read for the reader's own sky.
///
/// 1.32 redesign: the page is an **observation console** rather than a stack
/// of lists. A live phase dial, the evening's three moments on one rail, and a
/// segmented Odeh gauge make the measurement itself the subject; the printed
/// tables (month length, conjunction, the coming months) stay below for
/// anyone who wants to check the arithmetic. Everything is still computed
/// offline from `lunar_hijri.dart`; nothing here is a new astronomical claim.
class CrescentScreen extends StatelessWidget {
  const CrescentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = PrayerScope.of(context);
    final calendar = controller.lunarHijri;
    final offset = controller.schedule.zoneOffset;
    final today = controller.hijriToday.date;

    final months = <_MonthRow>[];
    var year = today.year;
    var month = today.month;
    for (var step = 0; step < 6; step++) {
      months.add(_MonthRow(
        year: year,
        month: month,
        start: calendar.civilStartOfMonth(year, month),
        length: calendar.lengthOfMonth(year, month),
        sighting: calendar.sightingOfMonth(year, month),
        conjunction: calendar.conjunctionOfMonth(year, month),
        offset: offset,
      ));
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
    }
    final current = months.first;
    // The shared clock is a UTC-coded local wall clock. Remove the location's
    // offset before comparing it to the astronomical conjunction (UT).
    final instant = controller.now.value.toUtc().subtract(offset);
    final phase = _lunarPhase(instant, current.conjunction);
    final ageDays = instant.difference(current.conjunction).inMinutes / 1440.0;

    return SectionBackground(
      asset: 'assets/images/wall_crescent.jpg',
      dim: 0.58,
      builder: (context) {
        final palette = GlassPalette.of(context);
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            scrolledUnderElevation: 0,
            // The wallpaper is always dark, so the status-bar icons are always
            // light, in both app themes.
            systemOverlayStyle: SystemUiOverlayStyle.light,
            title: const Text('چاند کی رویت',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            actions: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: _ConsoleChip(
                  icon: Icons.public_rounded,
                  label: controller.location.label,
                  palette: palette,
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
            children: <Widget>[
              _HeroConsole(
                phase: phase,
                ageDays: ageDays,
                today: today,
                location: controller.location.label,
                sighting: current.sighting,
                palette: palette,
              ),
              const SizedBox(height: 12),
              _MonthCard(month: current, palette: palette, running: true),
              const SizedBox(height: 12),
              _SightingTimeline(month: current, palette: palette),
              const SizedBox(height: 12),
              if (current.sighting != null)
                _VisibilityConsole(sighting: current.sighting!, palette: palette)
              else
                _NoSightingCard(palette: palette),
              const SizedBox(height: 12),
              _PayloadGrid(sighting: current.sighting, palette: palette),
              const SizedBox(height: 12),
              _ComingMonths(months: months.skip(1).toList(), palette: palette),
              const SizedBox(height: 12),
              _MethodCard(controller: controller, palette: palette),
            ],
          ),
        );
      },
    );
  }
}

double _lunarPhase(DateTime instant, DateTime conjunction) {
  const synodicMonth = 29.530588853;
  final ageDays = instant.difference(conjunction).inMicroseconds / 86400000000.0;
  final fraction = (ageDays / synodicMonth) % 1.0;
  return (fraction + 1.0) % 1.0;
}

String _phaseNameUrdu(double phase) {
  if (phase < 0.04 || phase > 0.96) return 'نیا چاند';
  if (phase < 0.21) return 'ہلالِ افزوں';
  if (phase < 0.29) return 'تربیعِ اوّل';
  if (phase < 0.46) return 'بڑھتا ہوا چاند';
  if (phase < 0.54) return 'بدر';
  if (phase < 0.71) return 'گھٹتا ہوا چاند';
  if (phase < 0.79) return 'تربیعِ آخر';
  return 'ہلالِ گھٹتا ہوا';
}

/// The console's own ink: cyan for measurement, amber for the crescent.
const Color _cyan = Color(0xFF5FE3C4);
const Color _deepInk = Color(0xFF040B12);

class _ConsoleChip extends StatelessWidget {
  const _ConsoleChip({required this.icon, required this.label, required this.palette});

  final IconData icon;
  final String label;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _cyan.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cyan.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: _cyan),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFCFEDE4)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The phase dial and the night's headline numbers: the top instrument.
class _HeroConsole extends StatelessWidget {
  const _HeroConsole({
    required this.phase,
    required this.ageDays,
    required this.today,
    required this.location,
    required this.sighting,
    required this.palette,
  });

  final double phase;
  final double ageDays;
  final HijriDate today;
  final String location;
  final CrescentObservation? sighting;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    final illumination = ((1 - math.cos(phase * 2 * math.pi)) * 50).round();
    final age = ageDays < 0 ? 0.0 : ageDays;
    return Container(
      height: 214,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFF071A26), Color(0xFF04101A), Color(0xFF02080D)],
        ),
        border: Border.all(color: _cyan.withValues(alpha: 0.30), width: 1.1),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 22, offset: const Offset(0, 10)),
          BoxShadow(color: _cyan.withValues(alpha: 0.06), blurRadius: 30, spreadRadius: 2),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: CustomPaint(painter: const _ConsoleGridPainter())),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const _LiveDot(),
                      const SizedBox(width: 6),
                      Text(
                        'لائیو فلکیاتی کیفیت',
                        style: TextStyle(
                          fontSize: 11.5,
                          letterSpacing: 0.2,
                          color: _cyan.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatHijriUrdu(today),
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF9EB9B2)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 118,
                          height: 118,
                          child: CustomPaint(painter: _PhaseDialPainter(phase: phase)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                _phaseNameUrdu(phase),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 24,
                                  height: 1.25,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$illumination٪ روشن • عمر ${age.toStringAsFixed(1)} دن',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, color: Color(0xFFBFD4CE)),
                              ),
                              const SizedBox(height: 7),
                              Wrap(
                                spacing: 6,
                                runSpacing: 5,
                                children: <Widget>[
                                  _DataTag(
                                    label: 'مقام',
                                    value: location,
                                    color: _cyan,
                                  ),
                                  _DataTag(
                                    label: 'رویت',
                                    value: sighting?.verdictUrdu() ?? 'قطبی افق',
                                    color: kGold,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _HeroMetric(
                          icon: Icons.brightness_6_rounded,
                          label: 'روشن حصہ',
                          value: '$illumination٪',
                        ),
                      ),
                      _HeroDivider(),
                      Expanded(
                        child: _HeroMetric(
                          icon: Icons.timelapse_rounded,
                          label: 'قمری عمر',
                          value: '${age.toStringAsFixed(1)} یوم',
                        ),
                      ),
                      _HeroDivider(),
                      Expanded(
                        child: _HeroMetric(
                          icon: Icons.visibility_outlined,
                          label: 'V عدد',
                          value: sighting == null
                              ? '—'
                              : sighting!.visibility.toStringAsFixed(2),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The "live" marker is intentionally static: a repeating animation would
/// keep `pumpAndSettle` running forever in the layout tests.
class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: _cyan,
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(color: _cyan.withValues(alpha: 0.55), blurRadius: 6, spreadRadius: 1),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(icon, size: 14, color: _cyan.withValues(alpha: 0.85)),
        const SizedBox(width: 5),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(label, style: const TextStyle(fontSize: 9.5, color: Color(0xFF8FB0A8))),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: kDigitFont,
                fontSize: 12.5,
                height: 1.15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 26,
        color: Colors.white.withValues(alpha: 0.10),
      );
}

class _DataTag extends StatelessWidget {
  const _DataTag({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: RichText(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        text: TextSpan(
          style: const TextStyle(fontSize: 10.5, height: 1.3, color: Color(0xFF9FB9B2)),
          children: <TextSpan>[
            TextSpan(text: '$label: ', style: TextStyle(color: color.withValues(alpha: 0.85))),
            TextSpan(text: value, style: const TextStyle(color: Color(0xFFEAF5F1))),
          ],
        ),
      ),
    );
  }
}

/// Star field, scanning ring and horizon marks behind the hero.
class _ConsoleGridPainter extends CustomPainter {
  const _ConsoleGridPainter();

  static const List<Offset> _stars = <Offset>[
    Offset(0.08, 0.18), Offset(0.22, 0.62), Offset(0.33, 0.12), Offset(0.47, 0.30),
    Offset(0.58, 0.74), Offset(0.66, 0.16), Offset(0.74, 0.52), Offset(0.85, 0.28),
    Offset(0.93, 0.66), Offset(0.40, 0.85), Offset(0.14, 0.88), Offset(0.90, 0.10),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final starPaint = Paint()..color = const Color(0x66D8FFF4);
    for (final star in _stars) {
      canvas.drawCircle(Offset(size.width * star.dx, size.height * star.dy), 0.9, starPaint);
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = _cyan.withValues(alpha: 0.13);
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.16), size.height * 0.52, ring);
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.16), size.height * 0.70, ring);
    final horizon = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _cyan.withValues(alpha: 0.10);
    canvas.drawLine(
      Offset(0, size.height * 0.92),
      Offset(size.width, size.height * 0.92),
      horizon,
    );
    for (var tick = 0; tick <= 24; tick++) {
      final x = size.width * tick / 24;
      canvas.drawLine(
        Offset(x, size.height * 0.92),
        Offset(x, size.height * 0.92 - (tick % 4 == 0 ? 6 : 3)),
        horizon,
      );
    }
  }

  @override
  bool shouldRepaint(_ConsoleGridPainter oldDelegate) => false;
}

/// A monochrome phase disc with an engineered rim: the instrument itself.
class _PhaseDialPainter extends CustomPainter {
  const _PhaseDialPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.32;
    final moon = Rect.fromCircle(center: center, radius: radius);

    // Outer graduations.
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _cyan.withValues(alpha: 0.28);
    canvas.drawCircle(center, radius + 14, rim);
    for (var step = 0; step < 36; step++) {
      final angle = step * math.pi / 18;
      final outer = radius + 14;
      final inner = outer - (step % 3 == 0 ? 6 : 3);
      canvas.drawLine(
        center + Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        center + Offset(math.cos(angle) * outer, math.sin(angle) * outer),
        Paint()
          ..color = _cyan.withValues(alpha: step % 3 == 0 ? 0.55 : 0.22)
          ..strokeWidth = 1,
      );
    }
    // Glow.
    canvas.drawCircle(
      center,
      radius + 8,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[kGold.withValues(alpha: 0.18), Colors.transparent],
        ).createShader(Rect.fromCircle(center: center, radius: radius + 8)),
    );

    // The dark disc.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          colors: <Color>[Color(0xFF1B303C), Color(0xFF060D12)],
        ).createShader(moon),
    );

    final illuminated = (1 - math.cos(phase * 2 * math.pi)) / 2;
    final offset = _shadowOffset(radius, 1 - illuminated);
    final disk = Path()..addOval(moon);
    if (offset > 0.001) {
      final darkMoon = Path()
        ..addOval(Rect.fromCircle(
          center: center + Offset(phase < 0.5 ? -offset : offset, 0),
          radius: radius,
        ));
      final lightPath = offset >= radius * 2 - 0.001
          ? disk
          : Path.combine(PathOperation.difference, disk, darkMoon);
      if (lightPath.computeMetrics().isNotEmpty) {
        canvas.drawPath(
          lightPath,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.35, -0.5),
              colors: <Color>[Color(0xFFFFF6D8), Color(0xFFE8CC8A), Color(0xFFB98D45)],
            ).createShader(moon),
        );
      }
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = kGold.withValues(alpha: 0.65),
    );

    // Orbital marker: where in the lunation the disc sits.
    final markerAngle = phase * 2 * math.pi - math.pi / 2;
    final marker = center +
        Offset(math.cos(markerAngle) * (radius + 14), math.sin(markerAngle) * (radius + 14));
    canvas.drawCircle(marker, 6, Paint()..color = _deepInk);
    canvas.drawCircle(
      marker,
      5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _cyan,
    );
  }

  double _shadowOffset(double radius, double overlapFraction) {
    if (overlapFraction >= 1) return 0;
    if (overlapFraction <= 0) return radius * 2;
    var low = 0.0;
    var high = radius * 2;
    for (var step = 0; step < 28; step++) {
      final distance = (low + high) / 2;
      final ratio = distance / (2 * radius);
      final overlap =
          (2 * math.acos(ratio) - 2 * ratio * math.sqrt(1 - ratio * ratio)) / math.pi;
      if (overlap > overlapFraction) {
        low = distance;
      } else {
        high = distance;
      }
    }
    return (low + high) / 2;
  }

  @override
  bool shouldRepaint(_PhaseDialPainter oldDelegate) => oldDelegate.phase != phase;
}

class _MonthRow {
  const _MonthRow({
    required this.year,
    required this.month,
    required this.start,
    required this.length,
    required this.sighting,
    required this.conjunction,
    required this.offset,
  });

  final int year;
  final int month;
  final DateTime start;
  final int length;
  final CrescentObservation? sighting;
  final DateTime conjunction;
  final Duration offset;

  String get nameUrdu => kHijriMonthsUrdu[(month - 1).clamp(0, 11)];
  String get titleUrdu => 'یکم $nameUrdu $yearھ';
}

/// The running month: its beginning, length and conjunction in one module.
class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.month, required this.palette, required this.running});

  final _MonthRow month;
  final GlassPalette palette;
  final bool running;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.calendar_month_rounded, size: 16, color: _cyan),
              const SizedBox(width: 6),
              Text(
                running ? 'جاری مہینہ' : 'مہینہ',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: palette.accent,
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),
              Text(
                '${formatCount(month.length)} دن',
                style: TextStyle(fontFamily: kDigitFont, fontSize: 12, color: palette.muted),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            month.titleUrdu,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              height: 1.35,
              fontWeight: FontWeight.w800,
              color: palette.ink,
            ),
          ),
          Text(
            formatDateUrdu(month.start),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.muted),
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _cyan.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _cyan.withValues(alpha: 0.15)),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.brightness_2_outlined, size: 15, color: _cyan.withValues(alpha: 0.85)),
                const SizedBox(width: 6),
                Text('مقارنہ (نیا چاند)',
                    style: TextStyle(fontSize: 12, color: palette.muted)),
                const Spacer(),
                Text(
                  formatClockUrdu(month.conjunction.add(month.offset)),
                  style: TextStyle(
                    fontFamily: kDigitFont,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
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

/// Sunset → best moment → moonset, as one rail, with the verdict at its foot.
class _SightingTimeline extends StatelessWidget {
  const _SightingTimeline({required this.month, required this.palette});

  final _MonthRow month;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    final sighting = month.sighting;
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.nightlight_round, size: 16, color: kGold),
              const SizedBox(width: 6),
              Text(
                'رویت کی شام',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: kGold,
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),
              if (sighting != null)
                Text(
                  formatDateUrdu(sighting.sunset.add(month.offset)),
                  style: TextStyle(fontSize: 11.5, color: palette.muted),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (sighting == null)
            Text(
              'اس مقام پر یہ شام مکمل نہیں ہوتی (قطبی علاقوں میں سورج ڈوبتا ہی نہیں) — '
              'ایسے مقامات کے لیے قریب ترین شہر یا مکہ کا حساب استعمال کیا جاتا ہے۔',
              style: TextStyle(fontSize: 13, height: 1.6, color: palette.muted),
            )
          else ...<Widget>[
            _TimelineRail(
              sunset: formatClockUrdu(sighting.sunset.add(month.offset)),
              best: formatClockUrdu(sighting.bestTime.add(month.offset)),
              moonset: formatClockUrdu(sighting.moonset.add(month.offset)),
              lagMinutes: sighting.lagMinutes.round(),
              palette: palette,
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _Moment(
                    label: 'غروبِ آفتاب',
                    value: formatClockUrdu(sighting.sunset.add(month.offset)),
                    icon: Icons.wb_twilight,
                    palette: palette,
                  ),
                ),
                Container(width: 1, height: 30, color: palette.border),
                Expanded(
                  child: _Moment(
                    label: 'بہترین وقت',
                    value: formatClockUrdu(sighting.bestTime.add(month.offset)),
                    icon: Icons.remove_red_eye_outlined,
                    palette: palette,
                    highlight: true,
                  ),
                ),
                Container(width: 1, height: 30, color: palette.border),
                Expanded(
                  child: _Moment(
                    label: 'غروبِ ماہتاب',
                    value: formatClockUrdu(sighting.moonset.add(month.offset)),
                    icon: Icons.nights_stay_outlined,
                    palette: palette,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    kGold.withValues(alpha: 0.20),
                    kGold.withValues(alpha: 0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kGold.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.radar_rounded, size: 16, color: kGold),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      sighting.verdictUrdu(),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFF1DCA9),
                      ),
                    ),
                  ),
                  Text(
                    'چاند سورج کے بعد ${formatCount(sighting.lagMinutes.round())} منٹ',
                    style: TextStyle(fontSize: 10.5, color: palette.muted),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimelineRail extends StatelessWidget {
  const _TimelineRail({
    required this.sunset,
    required this.best,
    required this.moonset,
    required this.lagMinutes,
    required this.palette,
  });

  final String sunset;
  final String best;
  final String moonset;
  final int lagMinutes;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    final span = math.max(lagMinutes, 1);
    return Column(
      children: <Widget>[
        SizedBox(
          height: 34,
          child: Row(
            children: <Widget>[
              _RailStop(label: sunset, color: kGold, palette: palette),
              Expanded(
                child: SizedBox(
                  height: 6,
                  child: CustomPaint(
                    painter: _RailPainter(start: 0.0, end: 4 / 9, accent: _cyan),
                  ),
                ),
              ),
              _RailStop(label: best, color: _cyan, palette: palette, ringed: true),
              Expanded(
                child: SizedBox(
                  height: 6,
                  child: CustomPaint(
                    painter: _RailPainter(start: 4 / 9, end: 1.0, accent: _cyan),
                  ),
                ),
              ),
              _RailStop(label: moonset, color: const Color(0xFF7C93A8), palette: palette),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: <Widget>[
            Text('0', style: TextStyle(fontFamily: kDigitFont, fontSize: 9, color: palette.muted)),
            const Spacer(),
            Text(
              '۴/۹',
              style: TextStyle(fontFamily: kDigitFont, fontSize: 9, color: _cyan),
            ),
            const Spacer(),
            Text('$span', style: TextStyle(fontFamily: kDigitFont, fontSize: 9, color: palette.muted)),
          ],
        ),
      ],
    );
  }
}

class _RailStop extends StatelessWidget {
  const _RailStop({
    required this.label,
    required this.color,
    required this.palette,
    this.ringed = false,
  });

  final String label;
  final Color color;
  final GlassPalette palette;
  final bool ringed;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: ringed ? 12 : 8,
          height: ringed ? 12 : 8,
          decoration: BoxDecoration(
            color: ringed ? color : palette.solid,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.6),
            boxShadow: ringed
                ? <BoxShadow>[BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)]
                : null,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(fontFamily: kDigitFont, fontSize: 10.5, color: palette.ink),
        ),
      ],
    );
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({required this.start, required this.end, required this.accent});

  final double start;
  final double end;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final from = size.width * start;
    final to = size.width * end;
    canvas.drawLine(
      Offset(from, y),
      Offset(to, y),
      Paint()
        ..strokeWidth = 2
        ..shader = LinearGradient(
          colors: <Color>[accent.withValues(alpha: 0.15), accent.withValues(alpha: 0.75)],
        ).createShader(Rect.fromLTRB(from, 0, to, size.height)),
    );
    for (var tick = 0; tick <= 6; tick++) {
      final x = from + (to - from) * tick / 6;
      canvas.drawLine(
        Offset(x, y - 3),
        Offset(x, y + 3),
        Paint()
          ..strokeWidth = 0.8
          ..color = accent.withValues(alpha: 0.30),
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter oldDelegate) =>
      oldDelegate.start != start || oldDelegate.end != end || oldDelegate.accent != accent;
}

class _Moment extends StatelessWidget {
  const _Moment({
    required this.label,
    required this.value,
    required this.icon,
    required this.palette,
    this.highlight = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final GlassPalette palette;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final color = highlight ? _cyan : palette.muted;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 15, color: color),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: kDigitFont,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: highlight ? _cyan : palette.ink,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10.5, color: palette.muted),
        ),
      ],
    );
  }
}

/// The Odeh number on a segmented gauge — the scientific centrepiece: zones,
/// needle and the plain-language reading in one instrument.
class _VisibilityConsole extends StatelessWidget {
  const _VisibilityConsole({required this.sighting, required this.palette});

  final CrescentObservation sighting;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.science_outlined, size: 16, color: _cyan),
              const SizedBox(width: 6),
              Text(
                'نظارتی عدد (V) — اوڈہ معیار',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _cyan),
              ),
              const Spacer(),
              Text(
                sighting.visibility.toStringAsFixed(2),
                style: const TextStyle(
                  fontFamily: kDigitFont,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 96,
            child: CustomPaint(
              painter: _GaugePainter(value: sighting.visibility, track: palette.track),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Text(
                  sighting.verdictUrdu(),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: palette.ink),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              _ZoneChip(label: 'دوربین', range: '0.96+', color: const Color(0xFF8C6BD6)),
              _ZoneChip(label: 'اچھا موسم', range: '2.00+', color: const Color(0xFFE0A23A)),
              _ZoneChip(label: 'ننگی آنکھ', range: '5.65+', color: _cyan),
            ],
          ),
        ],
      ),
    );
  }
}

class _ZoneChip extends StatelessWidget {
  const _ZoneChip({required this.label, required this.range, required this.color});

  final String label;
  final String range;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.30)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                range,
                style: TextStyle(fontFamily: kDigitFont, fontSize: 11, color: color, fontWeight: FontWeight.w800),
              ),
              Text(label, style: const TextStyle(fontSize: 9.5, color: Color(0xFFA8BFB8))),
            ],
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({required this.value, required this.track});

  final double value;
  final Color track;

  static const double _start = math.pi * 0.86;
  static const double _sweep = math.pi * 1.28;
  static const double _max = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.86);
    final radius = math.min(size.width / 2, size.height * 0.82) - 10;
    final arcRect = Rect.fromCircle(center: center, radius: radius);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(arcRect, _start, _sweep, false, base);

    // Three zones, proportional to the Odeh thresholds on a 0…7 scale.
    final zones = <(double, double, Color)>[
      (0.0, 0.96, const Color(0xFF5B4A84)),
      (0.96, 2.0, const Color(0xFF8C6BD6)),
      (2.0, 5.65, const Color(0xFFE0A23A)),
      (5.65, _max, _cyan),
    ];
    for (final zone in zones) {
      final from = _start + _sweep * (zone.$1 / _max);
      final to = _start + _sweep * (zone.$2 / _max);
      canvas.drawArc(
        arcRect,
        from,
        to - from - 0.035,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..color = zone.$3.withValues(alpha: 0.65),
      );
    }
    // Ticks and labels.
    for (var tick = 0; tick <= 7; tick++) {
      final angle = _start + _sweep * tick / _max;
      final inner = radius - 10;
      final outer = radius - 4;
      canvas.drawLine(
        center + Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        center + Offset(math.cos(angle) * outer, math.sin(angle) * outer),
        Paint()..color = Colors.white.withValues(alpha: 0.30)..strokeWidth = 1,
      );
    }

    // Needle.
    final clamped = value.clamp(0.0, _max).toDouble();
    final angle = _start + _sweep * clamped / _max;
    final tip = center + Offset(math.cos(angle) * (radius - 4), math.sin(angle) * (radius - 4));
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          colors: <Color>[Color(0xFF5FE3C4), Color(0xFFFFFFFF)],
        ).createShader(Rect.fromPoints(center, tip)),
    );
    canvas.drawCircle(center, 5, Paint()..color = _deepInk);
    canvas.drawCircle(
      center,
      4.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _cyan,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.track != track;
}

/// The four measured quantities as instrument tiles.
class _PayloadGrid extends StatelessWidget {
  const _PayloadGrid({required this.sighting, required this.palette});

  final CrescentObservation? sighting;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    final crescent = sighting;
    if (crescent == null) return const SizedBox.shrink();
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.analytics_outlined, size: 16, color: _cyan),
              const SizedBox(width: 6),
              Text(
                'فلکیاتی پیمائشیں',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _cyan),
              ),
              const Spacer(),
              Text('Odeh 2004', style: TextStyle(fontFamily: kDigitFont, fontSize: 10, color: palette.muted)),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              _MeasureTile(label: 'کشیدگی', code: 'ARCL', value: '${crescent.arcOfLight.toStringAsFixed(2)}°'),
              const SizedBox(width: 7),
              _MeasureTile(label: 'بلندی کا فرق', code: 'ARCV', value: '${crescent.arcOfVision.toStringAsFixed(2)}°'),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: <Widget>[
              _MeasureTile(label: 'سمت کا فرق', code: 'DAZ', value: '${crescent.relativeAzimuth.toStringAsFixed(2)}°'),
              const SizedBox(width: 7),
              _MeasureTile(label: 'ہلال کی چوڑائی', code: 'W', value: '${crescent.crescentWidth.toStringAsFixed(3)}′'),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            'V بڑا ہو تو ہلال آسانی سے نظر آتا ہے: 5.65 سے اوپر ننگی آنکھ کے لیے، '
            '2 سے اوپر اچھے موسم میں، اور 0.96 تک دوربین سے۔',
            style: TextStyle(fontSize: 11.5, height: 1.5, color: palette.muted),
          ),
        ],
      ),
    );
  }
}

class _MeasureTile extends StatelessWidget {
  const _MeasureTile({required this.label, required this.code, required this.value});

  final String label;
  final String code;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              _cyan.withValues(alpha: 0.10),
              Colors.white.withValues(alpha: 0.02),
            ],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _cyan.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  code,
                  style: const TextStyle(
                    fontFamily: kDigitFont,
                    fontSize: 9.5,
                    letterSpacing: 0.6,
                    color: _cyan,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.north_east_rounded, size: 10, color: Color(0xFF7FA69C)),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: kDigitFont,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Color(0xFF9DB6AE)),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoSightingCard extends StatelessWidget {
  const _NoSightingCard({required this.palette});

  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 20,
      child: Row(
        children: <Widget>[
          const Icon(Icons.ac_unit_rounded, size: 18, color: _cyan),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'اس مقام کے افق پر اس شام پیمائش دستیاب نہیں؛ قریب ترین شہر یا مکہ کا حساب دیکھیں۔',
              style: TextStyle(fontSize: 12.5, height: 1.55, color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// The next five months as an orbital timeline.
class _ComingMonths extends StatelessWidget {
  const _ComingMonths({required this.months, required this.palette});

  final List<_MonthRow> months;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.timeline_rounded, size: 16, color: _cyan),
              const SizedBox(width: 6),
              Text(
                'آنے والے مہینے',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _cyan),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (var index = 0; index < months.length; index++)
            _OrbitRow(
              month: months[index],
              last: index == months.length - 1,
              palette: palette,
            ),
        ],
      ),
    );
  }
}

class _OrbitRow extends StatelessWidget {
  const _OrbitRow({required this.month, required this.last, required this.palette});

  final _MonthRow month;
  final bool last;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    final sighting = month.sighting;
    final verdict = sighting?.verdictUrdu() ?? '—';
    final visible = sighting?.visibility ?? 0;
    final strength = (visible / 7).clamp(0.0, 1.0);
    final color = sighting == null
        ? palette.muted
        : (sighting.visibleToTheEye ? _cyan : (sighting.visibleWithAid ? kGold : palette.muted));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 22,
          child: Column(
            children: <Widget>[
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(top: 7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.22),
                  border: Border.all(color: color, width: 1.4),
                ),
              ),
              if (!last)
                Container(width: 1, height: 32, color: _cyan.withValues(alpha: 0.18)),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        month.titleUrdu,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    Text(
                      formatDayMonthYearUrdu(month.start),
                      style: TextStyle(fontSize: 10.5, color: palette.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: strength,
                          minHeight: 4,
                          backgroundColor: palette.track,
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      verdict,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: color),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      visible.toStringAsFixed(1),
                      style: TextStyle(
                        fontFamily: kDigitFont,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({required this.controller, required this.palette});

  final PrayerController controller;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    final location = controller.location;
    return GlassPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: const Icon(Icons.functions_rounded, color: _cyan),
            title: Text(
              'طریقۂ کار و متناسقات',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: palette.ink),
            ),
            subtitle: Text(
              '${location.label} • ${formatCoordinatesUrdu(location.latitude, location.longitude)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: palette.muted),
            ),
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            children: <Widget>[
              _InfoLine(label: 'مقام', value: location.label, icon: Icons.place_outlined, palette: palette),
              _InfoLine(
                label: 'متناسقات',
                value: formatCoordinatesUrdu(location.latitude, location.longitude),
                icon: Icons.gps_fixed,
                palette: palette,
              ),
              const SizedBox(height: 4),
              Text(
                'چاند اور سورج کی جگہیں مکمل فلکیاتی سلسلوں (Meeus، باب 47 اور 25) سے نکالی جاتی ہیں، '
                'غروب اور ماہتاب کا غروب مقام کے افق پر، اور پھر Odeh (2004ء) کا معیار لگایا جاتا ہے: '
                'غروبِ آفتاب کے بعد پانچ اور نو کے تناسب (4/9) سے بہترین وقت نکالا جاتا ہے، اور اسی لمحے '
                'ہلال کی چوڑائی و بلندی سے V حاصل کیا جاتا ہے۔ جس شام چاند پہلی بار نظر آئے، اگلی صبح سے '
                'نیا مہینہ شروع ہوتا ہے — اور ہر مہینہ 29 یا 30 دن کا ہوتا ہے۔',
                style: TextStyle(fontSize: 12, height: 1.65, color: palette.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    required this.icon,
    required this.palette,
  });

  final String label;
  final String value;
  final IconData icon;
  final GlassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 14, color: _cyan.withValues(alpha: 0.8)),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12.5, color: palette.muted)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}
