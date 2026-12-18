import 'package:flutter/material.dart';

import '../astro/sky_phase.dart';
import '../services/prayer_controller.dart';
import '../services/prayer_scope.dart';

/// Rebuilds only when the prayer card changes sky, not on every clock tick.
class SkyCardTheme extends StatefulWidget {
  const SkyCardTheme({super.key, required this.builder});

  final Widget Function(BuildContext context, SkyPhase phase) builder;

  @override
  State<SkyCardTheme> createState() => _SkyCardThemeState();
}

class _SkyCardThemeState extends State<SkyCardTheme> {
  PrayerController? _controller;
  SkyPhase? _phase;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = PrayerScope.maybeOf(context);
    if (controller == _controller) return;
    _controller?.removeListener(_update);
    _controller?.now.removeListener(_update);
    _controller = controller;
    _controller?.addListener(_update);
    _controller?.now.addListener(_update);
    _phase = controller == null ? null : skyPhaseFor(controller.schedule, controller.now.value);
  }

  void _update() {
    final controller = _controller;
    if (controller == null) return;
    final phase = skyPhaseFor(controller.schedule, controller.now.value);
    if (phase != _phase) setState(() => _phase = phase);
  }

  @override
  void dispose() {
    _controller?.removeListener(_update);
    _controller?.now.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _phase ?? SkyPhase.night);
  }
}
