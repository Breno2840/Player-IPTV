import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  InAppWebViewController? _popupController;
  int? _popupWindowId;
  WebUri? _redirectUrl;
  InAppWebViewController? _redirectController;
  bool _pendingIntentRedirect = false;
  bool _isLoading = true;
  bool _canGoBack = false;
  bool _isNavigatingBack = false;
  String? _error;
  final List<String> _navigationLog = <String>[];

  WebUri get _initialUri => WebUri(widget.server.embedUrl);

  void _logNavigation(String event, {WebUri? url, String? details}) {
    final time = DateTime.now().toIso8601String().substring(11, 23);
    final line = [
      time,
      event,
      if (url != null) url.toString(),
      if (details != null && details.isNotEmpty) details,
    ].join(' | ');
    _navigationLog.add(line);
    if (_navigationLog.length > 250) {
      _navigationLog.removeAt(0);
    }
  }

  Future<void> _showNavigationLog() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171717),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.78,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Diagnóstico de navegação',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copiar registros',
                      onPressed: _navigationLog.isEmpty
                          ? null
                          : () {
                              Clipboard.setData(
                                ClipboardData(text: _navigationLog.join('\\n')),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Registros copiados'),
                                ),
                              );
                            },
                      icon: const Icon(Icons.copy, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: 'Limpar registros',
                      onPressed: () {
                        setState(_navigationLog.clear);
                        Navigator.pop(sheetContext);
                      },
                      icon: const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white24, height: 1),
              Expanded(
                child: _navigationLog.isEmpty
                    ? const Center(
                        child: Text(
                          'Nenhum evento registrado ainda.',
                          style: TextStyle(color: Colors.white70),
                        ),
                      )
                    : ListView.builder(
                        reverse: true,
                        itemCount: _navigationLog.length,
                        itemBuilder: (context, index) => Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          child: SelectableText(
                            _navigationLog[_navigationLog.length - 1 - index],
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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

  Future<bool> _handleCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction action,
  ) async {
    _logNavigation(
      'CREATE_WINDOW',
      url: action.request.url,
      details: 'windowId=${action.windowId}',
    );
    // Many embeds create the popup as about:blank first and navigate it
    // afterward. Do not reject that initial URL.
    if (_popupWindowId != null) {
      _logNavigation('CREATE_WINDOW_REJECTED', details: 'another popup is active');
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
    setState(() {
      _popupWindowId = null;
      _popupController = null;
      _canGoBack = false;
    });
    unawaited(_refreshBackState());
  }
  void _closeRedirect() {
    if (!mounted || _redirectUrl == null) return;
    setState(() {
      _redirectUrl = null;
      _redirectController = null;
    });
    unawaited(_refreshBackState());
  }

  Future<void> _refreshBackState() async {
    final controller = _redirectController ?? _popupController ?? _controller;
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
      // Back atua primeiro na navegação secundária, preservando o embed original.
      final redirectController = _redirectController;
      if (_redirectUrl != null) {
        if (redirectController != null &&
            await redirectController.canGoBack()) {
          await redirectController.goBack();
          await _refreshBackState();
        } else {
          _closeRedirect();
        }
        return;
      }

      // Back must act on the topmost (popup) WebView first.
      final popupController = _popupController;
      if (_popupWindowId != null) {
        if (popupController != null &&
            await popupController.canGoBack()) {
          await popupController.goBack();
          await _refreshBackState();
        } else {
          _closePopup();
        }
      } else {
        final controller = _controller;
        if (controller != null && await controller.canGoBack()) {
          await controller.goBack();
          await _refreshBackState();
        } else if (mounted) {
          Navigator.of(context).pop();
        }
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
        leading: IconButton(
          tooltip: _popupWindowId != null
              ? 'Voltar ou fechar aba'
              : 'Voltar à página anterior',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => unawaited(_handleBack()),
        ),
        title: Text(
          widget.channel.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Diagnóstico de navegação',
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: _showNavigationLog,
          ),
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
              javaScriptCanOpenWindowsAutomatically: true,
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
              javaScriptEnabled: true,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
            },
            onCreateWindow: _handleCreateWindow,
            shouldOverrideUrlLoading: (controller, navigationAction) async {
              final target = navigationAction.request.url;
              _logNavigation(
                'NAVIGATION_REQUEST',
                url: target,
                details: 'mainFrame=${navigationAction.isForMainFrame}, gesture=${navigationAction.hasGesture}',
              );

              // Intent links try to leave the WebView (often opening Chrome).
              // Hold the following automatic top-level fallback in a separate
              // WebView so the original embed remains alive underneath.
              if (target?.scheme.toLowerCase() == 'intent') {
                _pendingIntentRedirect = true;
                _logNavigation('INTENT_INTERCEPTED', url: target);
                return NavigationActionPolicy.CANCEL;
              }

              if (_pendingIntentRedirect &&
                  navigationAction.isForMainFrame &&
                  navigationAction.hasGesture != true &&
                  target != null) {
                _pendingIntentRedirect = false;
                if (mounted) {
                  setState(() {
                    _redirectUrl = target;
                    _redirectController = null;
                    _error = null;
                  });
                }
                _logNavigation('REDIRECT_ISOLATED', url: target);
                return NavigationActionPolicy.CANCEL;
              }

              return NavigationActionPolicy.ALLOW;
            },
            onLoadStart: (controller, url) {
              _logNavigation('LOAD_START', url: url);
              if (!mounted) return;
              setState(() {
                _isLoading = true;
                _error = null;
              });
            },
            onLoadStop: (controller, url) {
              _logNavigation('LOAD_STOP', url: url);
              if (!mounted) return;
              setState(() => _isLoading = false);
              unawaited(_refreshBackState());
            },
            onUpdateVisitedHistory: (controller, url, isReload) {
              _logNavigation(
                'HISTORY_UPDATE',
                url: url,
                details: 'reload=$isReload',
              );
              unawaited(_refreshBackState());
            },
            onReceivedError: (controller, request, error) {
              _logNavigation(
                'LOAD_ERROR',
                url: request.url,
                details: 'mainFrame=${request.isForMainFrame}, error=${error.description}',
              );
              if (!mounted || request.isForMainFrame != true) return;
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
          if (_redirectUrl != null)
            Positioned.fill(
              child: Stack(
                children: [
                  InAppWebView(
                    key: ValueKey('redirect-$_redirectUrl'),
                    initialUrlRequest: URLRequest(url: _redirectUrl),
                    initialSettings: InAppWebViewSettings(
                      supportMultipleWindows: true,
                      javaScriptCanOpenWindowsAutomatically: true,
                      javaScriptEnabled: true,
                      mediaPlaybackRequiresUserGesture: false,
                    ),
                    onWebViewCreated: (controller) {
                      _redirectController = controller;
                      _logNavigation('REDIRECT_WEBVIEW_CREATED', url: _redirectUrl);
                      unawaited(_refreshBackState());
                    },
                    shouldOverrideUrlLoading: (controller, navigationAction) async {
                      final target = navigationAction.request.url;
                      _logNavigation(
                        'REDIRECT_NAVIGATION_REQUEST',
                        url: target,
                        details: 'mainFrame=${navigationAction.isForMainFrame}, gesture=${navigationAction.hasGesture}',
                      );
                      if (target?.scheme.toLowerCase() == 'intent') {
                        _logNavigation('REDIRECT_INTENT_BLOCKED', url: target);
                        return NavigationActionPolicy.CANCEL;
                      }
                      return NavigationActionPolicy.ALLOW;
                    },
                    onLoadStart: (controller, url) {
                      _logNavigation('REDIRECT_LOAD_START', url: url);
                    },
                    onLoadStop: (controller, url) {
                      _logNavigation('REDIRECT_LOAD_STOP', url: url);
                      unawaited(_refreshBackState());
                    },
                    onUpdateVisitedHistory: (controller, url, isReload) {
                      _logNavigation(
                        'REDIRECT_HISTORY_UPDATE',
                        url: url,
                        details: 'reload=$isReload',
                      );
                      unawaited(_refreshBackState());
                    },
                    onCloseWindow: (controller) {
                      _logNavigation('REDIRECT_CLOSE_WINDOW');
                      _closeRedirect();
                    },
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
                          tooltip: 'Fechar redirecionamento e voltar ao vídeo',
                          onPressed: _closeRedirect,
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_popupWindowId != null)
            Positioned.fill(
              child: Stack(
                children: [
                  InAppWebView(
                    windowId: _popupWindowId,
                    initialSettings: InAppWebViewSettings(
                      supportMultipleWindows: true,
                      javaScriptCanOpenWindowsAutomatically: true,
                      javaScriptEnabled: true,
                      mediaPlaybackRequiresUserGesture: false,
                    ),
                    onWebViewCreated: (controller) {
                      _popupController = controller;
                      _logNavigation('POPUP_WEBVIEW_CREATED', details: 'windowId=$_popupWindowId');
                      unawaited(_refreshBackState());
                    },
                    shouldOverrideUrlLoading: (controller, navigationAction) async {
                      _logNavigation(
                        'POPUP_NAVIGATION_REQUEST',
                        url: navigationAction.request.url,
                        details: 'mainFrame=${navigationAction.isForMainFrame}, gesture=${navigationAction.hasGesture}',
                      );
                      return NavigationActionPolicy.ALLOW;
                    },
                    onLoadStart: (controller, url) {
                      _logNavigation('POPUP_LOAD_START', url: url);
                    },
                    onLoadStop: (controller, url) {
                      _logNavigation('POPUP_LOAD_STOP', url: url);
                      unawaited(_refreshBackState());
                    },
                    onUpdateVisitedHistory: (controller, url, isReload) {
                      _logNavigation(
                        'POPUP_HISTORY_UPDATE',
                        url: url,
                        details: 'reload=$isReload',
                      );
                      unawaited(_refreshBackState());
                    },
                    onCloseWindow: (controller) {
                      _logNavigation('POPUP_CLOSE_WINDOW');
                      _closePopup();
                    },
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
        ],
      ),
      ),
    );
  }
}
