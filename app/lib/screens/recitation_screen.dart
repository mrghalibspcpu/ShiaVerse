import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Sada-e-Quran is the only page that permits both portrait and landscape.
class RecitationScreen extends StatefulWidget {
  const RecitationScreen({super.key});

  @override
  State<RecitationScreen> createState() => _RecitationScreenState();
}

class _RecitationScreenState extends State<RecitationScreen> {
  late final WebViewController _web;
  bool _leaving = false;
  bool _canPop = false;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp, DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight,
    ]));
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('ShiaVerseBack', onMessageReceived: (_) => unawaited(_exit()));
    unawaited(_load());
  }

  Future<void> _load() async {
    final template = await rootBundle.loadString('assets/recitation/sadae_quran.html');
    final font = await rootBundle.load('assets/fonts/HashmiNastaleeq-Regular.ttf');
    if (!mounted || _leaving) return;
    final data = base64Encode(font.buffer.asUint8List(font.offsetInBytes, font.lengthInBytes));
    final html = template.replaceFirst('HASHMI_FONT_DATA', 'data:font/ttf;base64,$data');
    await _web.loadHtmlString(html, baseUrl: 'https://api.alquran.cloud/');
  }

  Future<void> _exit() async {
    if (_leaving) return;
    _leaving = true;
    try {
      // Invalidate outstanding fetches and stop every audio element before pop.
      await _web.runJavaScript('window.stopRecitation && window.stopRecitation();')
          .timeout(const Duration(seconds: 2));
      await _web.loadHtmlString('<html></html>').timeout(const Duration(seconds: 2));
    } catch (_) {
      // Route disposal still tears down the WebView if it did not respond.
    }
    await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    if (!mounted) return;
    setState(() => _canPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
    if (!_leaving) {
      unawaited(_web.runJavaScript('window.stopRecitation && window.stopRecitation();')
          .catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _canPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_exit());
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(child: WebViewWidget(controller: _web)),
        ),
      );
}
