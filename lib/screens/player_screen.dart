import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/channel.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.channel, required this.server});
  final Channel channel;
  final PlaybackServer server;
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}
class _PlayerScreenState extends State<PlayerScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  String? _error;
  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) { if (mounted) setState(() => _progress = p); },
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) setState(() => _error = 'Não foi possível carregar o player. Verifique a disponibilidade do serviço.');
        },
      ))
      ..loadRequest(Uri.parse(widget.server.embedUrl));
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, title: Text(widget.channel.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [if (widget.server.quality.isNotEmpty) Center(child: Text(widget.server.quality, style: const TextStyle(color: Colors.white60))), const SizedBox(width: 14)]),
    body: Stack(children: [
      WebViewWidget(controller: _controller),
      if (_progress < 100 && _error == null) LinearProgressIndicator(value: _progress == 0 ? null : _progress / 100, minHeight: 2),
      if (_error != null) Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.warning_amber_rounded, size: 48, color: Colors.white54), const SizedBox(height: 12),
        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)), const SizedBox(height: 16),
        FilledButton.icon(onPressed: () { setState(() { _error = null; _progress = 0; }); _controller.reload(); }, icon: const Icon(Icons.refresh), label: const Text('Recarregar')),
      ]))),
    ]),
  );
}
