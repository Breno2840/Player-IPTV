import 'dart:async';
import 'dart:io';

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

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  InAppWebViewController? _controller;
  int? _popupWindowId;
  bool _isLoading = true;
  bool _handlingPopup = false;
  bool _canGoBack = false;
  bool _isNavigatingBack = false;
  String? _error;

  WebUri get _initialUri => WebUri(widget.server.embedUrl);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && Platform.isAndroid) {
      unawaited(_resumeAndroidWebView());
    }
  }

  Future<void> _resumeAndroidWebView() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    final controller = _controller;
    if (controller == null) return;

    try {
      await controller.resumeTimers();
    } catch (_) {
      // The WebView may already be disposed while the route is closing.
    }
  }

  /// Runs the observer's pause/resume recovery path after a popup navigation.
  ///
  /// This is an app-side callback simulation only. It does not change the
  /// Android Activity lifecycle or the page's document.visibilityState.
  Future<void> _simulateLifecycleRecovery() async {
    didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    didChangeAppLifecycleState(AppLifecycleState.resumed);
  }

  Future<bool> _handleCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction action,
  ) async {
    final popupUrl = action.request.url;
    if (action.windowId == null ||
        popupUrl == null ||
        (popupUrl.scheme != 'http' && popupUrl.scheme != 'https') ||
        _popupWindowId != null) {
      return false;
    }

    // Keep the original embed alive below a real secondary WebView.
    if (mounted) {
      setState(() {
        _popupWindowId = action.windowId;
        _error = null;
      });
    }
    return true;
  }

  void _closePopup() {
    if (!mounted || _popupWindowId == null) return;
    setState(() => _popupWindowId = null);
  }
  Future<void> _refreshBackState() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    try {
      final canGoBack = await controller.canGoBack();
      if (mounted && canGoBack != _canGoBack) {
        setState(() => _canGoBack = canGoBack);
      }
    } catch (_) {
      // Ignore transient WebView state while it is being disposed.
    }
  }

  Future<void> _handleBack() async {
    if (_isNavigatingBack || !mounted) return;
    _isNavigatingBack = true;
    try {
      final controller = _controller;
      if (_popupWindowId != null) {
        _closePopup();
      } else if (controller != null && await controller.canGoBack()) {
        await controller.goBack();
        await _refreshBackState();
      } else if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) Navigator.of(context).pop();
    } finally {
      _isNavigatingBack = false;
    }
  }

  Future<void> _reloadPlayer() async {
    if (mounted) {
      setState(() {
        _error = null;
        _isLoading = true;
      });
    }
    await _controller?.loadUrl(
      urlRequest: URLRequest(url: _initialUri),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_handleBack());
      },
      child: Scaffold(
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
            initialUrlRequest: URLRequest(url: _initialUri),
            initialSettings: InAppWebViewSettings(
              supportMultipleWindows: true,
              mediaPlaybackRequiresUserGesture: false,
              javaScriptEnabled: true,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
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
              unawaited(_refreshBackState());
            },
            onUpdateVisitedHistory: (controller, url, isReload) {
              unawaited(_refreshBackState());
            },
            onReceivedError: (controller, request, error) {
              if (!mounted || request.isForMainFrame != true) return;
              setState(() {
                _isLoading = false;
                _error =
                    'Não foi possível carregar o player. Verifique a disponibilidade do serviço.';
              });
            },
          ),
          if (_popupWindowId != null)
            Positioned.fill(
              child: Stack(
                children: [
                  InAppWebView(
                    windowId: _popupWindowId,
                    initialSettings: InAppWebViewSettings(
                      supportMultipleWindows: true,
                      javaScriptEnabled: true,
                      mediaPlaybackRequiresUserGesture: false,
                    ),
                    onCloseWindow: (controller) => _closePopup(),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: SafeArea(
                      child: Material(
                        color: Colors.black87,
                        shape: const CircleBorder(),
                        elevation: 6,
                        child: IconButton(
                          tooltip: 'Fechar janela e voltar ao vídeo',
                          onPressed: _closePopup,
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
                          onPressed: _reloadPlayer,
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
      ),
    );
  }
}
