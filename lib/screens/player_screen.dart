import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../models/channel.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.channel,
    required this.server,
  });

  final Channel channel;
  final PlaybackServer server;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  bool _isLoading = true;
  String? _error;

  Future<bool> _handleCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction action,
  ) async {
    final newWindowUrl = action.request.url;

    if (newWindowUrl != null &&
        (newWindowUrl.scheme == 'http' || newWindowUrl.scheme == 'https')) {
      if (mounted) {
        setState(() {
          _isLoading = true;
          _error = null;
        });
      }

      // Reuse this WebView instead of allowing Android to open another window.
      await controller.loadUrl(
        urlRequest: URLRequest(url: newWindowUrl),
      );
    }

    // The popup was handled in the current WebView; do not create a second one.
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          widget.channel.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.server.quality.isNotEmpty)
            Center(
              child: Text(
                widget.server.quality,
                style: const TextStyle(color: Colors.white60),
              ),
            ),
          const SizedBox(width: 14),
        ],
      ),
      body: Stack(
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(
              url: WebUri(widget.server.embedUrl),
            ),
            initialSettings: InAppWebViewSettings(
              supportMultipleWindows: true,
              mediaPlaybackRequiresUserGesture: false,
              javaScriptEnabled: true,
            ),
            onWebViewCreated: (controller) {
              // The initial request is loaded by InAppWebView.
            },
            onCreateWindow: _handleCreateWindow,
            onLoadStart: (controller, url) {
              if (!mounted) return;
              setState(() {
                _isLoading = true;
                _error = null;
              });
            },
            onLoadStop: (controller, url) {
              if (!mounted) return;
              setState(() => _isLoading = false);
            },
            onReceivedError: (controller, request, error) {
              if (!mounted || !request.isForMainFrame) return;
              setState(() {
                _isLoading = false;
                _error =
                    'Não foi possível carregar o player. Verifique a disponibilidade do serviço.';
              });
            },
          ),
          if (_isLoading)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x66000000),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            ),
          if (_error != null)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black87,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 48,
                          color: Colors.white54,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _error = null;
                              _isLoading = true;
                            });
                            // Reload the configured embed URL on retry.
                            // The WebView controller is obtained from the widget below.
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Recarregar'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
