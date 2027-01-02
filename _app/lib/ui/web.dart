/// Organizer websites and application forms, opened inside SWABUD with its own top bar.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'theme.dart';
import 'widgets.dart';

class WebScreen extends StatefulWidget {
  final String url;
  final String? title;
  const WebScreen({super.key, required this.url, this.title});
  @override
  State<WebScreen> createState() => _WebScreenState();
}

class _WebScreenState extends State<WebScreen> {
  WebViewController? _c;
  double _progress = 0;
  String _title = '';
  String _url = '';
  bool _canBack = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _url = widget.url;
    _title = widget.title ?? '';
    if (kIsWeb) return; // previews in a desktop browser: no embedded web view there
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => mounted ? setState(() => _progress = p / 100) : null,
        onPageStarted: (u) => mounted ? setState(() {
              _url = u;
              _failed = false;
            }) : null,
        onPageFinished: (u) => _sync(),
        onUrlChange: (ch) {
          if (ch.url != null && mounted) setState(() => _url = ch.url!);
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) setState(() => _failed = true);
        },
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          if (u == null) return NavigationDecision.prevent;
          if (u.scheme != 'http' && u.scheme != 'https') {
            // mailto:, tel:, whatsapp: and the like open in the app that handles them
            launchUrl(u, mode: LaunchMode.externalNonBrowserApplication).catchError((_) => false);
            return NavigationDecision.prevent;
          }
          if (r.isMainFrame && u.path.toLowerCase().endsWith('.pdf') && u.host != 'docs.google.com') {
            _c?.loadRequest(Uri.parse('https://docs.google.com/gview?embedded=1&url=${Uri.encodeComponent(r.url)}'));
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ));
    final p = c.platform;
    if (p is AndroidWebViewController) {
      p.setOnShowFileSelector(_pickFiles);
      p.setMediaPlaybackRequiresUserGesture(false);
    }
    c.loadRequest(Uri.parse(widget.url));
    _c = c;
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      if (params.mode == FileSelectorMode.openMultiple) {
        final files = await FilePicker.pickFiles();
        return [for (final f in files) f.uri.toString()];
      }
      final f = await FilePicker.pickFile();
      return f == null ? [] : [f.uri.toString()];
    } catch (_) {
      return [];
    }
  }

  Future<void> _sync() async {
    final c = _c;
    if (c == null) return;
    final t = await c.getTitle();
    final b = await c.canGoBack();
    if (!mounted) return;
    setState(() {
      if (t != null && t.trim().isNotEmpty && !t.startsWith('http')) _title = t.trim();
      _canBack = b;
    });
  }

  String get _host => Uri.tryParse(_url)?.host.replaceFirst('www.', '') ?? '';
  bool get _secure => _url.startsWith('https://');
  bool get _googleLogin => _host == 'accounts.google.com';

  Future<void> _openOutside() async {
    await launchUrl(Uri.parse(_url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return PopScope(
      canPop: !_canBack,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && _c != null && await _c!.canGoBack()) {
          await _c!.goBack();
          _sync();
        }
      },
      child: Scaffold(
        backgroundColor: s.surface,
        appBar: AppBar(
          backgroundColor: s.surface,
          titleSpacing: 0,
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title.isEmpty ? _host : _title,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(16, FontWeight.w700, s.ink, 1.2)),
            const SizedBox(height: 2),
            Row(children: [
              Icon(_secure ? Icons.lock_rounded : Icons.lock_open_rounded, size: 12, color: _secure ? s.ok : s.crimson),
              const SizedBox(width: 4),
              Flexible(
                child: Text(_host, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(12.5, FontWeight.w600, s.muted, 1.2)),
              ),
            ]),
          ]),
          actions: [
            IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh_rounded), onPressed: () => _c?.reload()),
            PopupMenuButton<String>(
              tooltip: 'More',
              icon: const Icon(Icons.more_vert_rounded),
              color: s.raised,
              onSelected: (v) async {
                if (v == 'copy') {
                  await Clipboard.setData(ClipboardData(text: _url));
                  if (context.mounted) toast(context, 'Link copied');
                } else if (v == 'share') {
                  await SharePlus.instance.share(ShareParams(uri: Uri.parse(_url)));
                } else if (v == 'outside') {
                  await _openOutside();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'copy', child: Text('Copy link')),
                PopupMenuItem(value: 'share', child: Text('Share link')),
                PopupMenuItem(value: 'outside', child: Text('Open in Chrome')),
              ],
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: AnimatedOpacity(
              opacity: _progress > 0 && _progress < 1 ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: LinearProgressIndicator(value: _progress, minHeight: 3, backgroundColor: Colors.transparent),
            ),
          ),
        ),
        body: Column(children: [
          if (_googleLogin)
            Container(
              width: double.infinity,
              color: s.raised,
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(children: [
                Icon(Icons.info_outline_rounded, size: 20, color: s.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Google doesn\'t allow signing in inside other apps. Open this page in Chrome to continue.',
                      style: txt(13.5, FontWeight.w600, s.ink2, 1.35)),
                ),
                TextButton(onPressed: _openOutside, child: const Text('Open')),
              ]),
            ),
          Expanded(
            child: _c == null
                ? EmptyState(
                    icon: Icons.language_rounded,
                    title: _host,
                    text: 'The organizer\'s page opens here, inside SWABUD, on your phone.',
                  )
                : Stack(children: [
                    Positioned.fill(child: WebViewWidget(controller: _c!)),
                    if (_failed)
                      Positioned.fill(
                        child: ColoredBox(
                          color: s.surface,
                          child: Center(
                            child: EmptyState(
                              icon: Icons.wifi_off_rounded,
                              title: 'This page didn\'t load',
                              text: 'Check your internet connection, then try again.',
                              button: 'Try again',
                              onButton: () {
                                setState(() => _failed = false);
                                _c!.reload();
                              },
                            ),
                          ),
                        ),
                      ),
                  ]),
          ),
        ]),
      ),
    );
  }
}
