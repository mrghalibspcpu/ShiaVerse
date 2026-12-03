import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The user's Sada-e-Quran interface. The original HTML is bundled so its
/// presentation is unchanged; Quran data and recitations require the internet.
class RecitationScreen extends StatefulWidget {
  const RecitationScreen({super.key});

  @override
  State<RecitationScreen> createState() => _RecitationScreenState();
}

class _RecitationScreenState extends State<RecitationScreen> {
  late final WebViewController _web;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('ShiaVerseBack', onMessageReceived: (_) {
        if (mounted) Navigator.of(context).pop();
      });
    _load();
  }

  Future<void> _load() async {
    final html = await rootBundle.loadString('assets/recitation/sadae_quran.html');
    // Same HTTPS origin as the Quran API gives localStorage a stable origin and
    // allows its requests to work without exposing local files to remote pages.
    if (mounted) await _web.loadHtmlString(html, baseUrl: 'https://api.alquran.cloud/');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('تلاوت سنیں')),
        body: WebViewWidget(controller: _web),
      );
}
