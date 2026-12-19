import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';

/// The settings window has its own renderer with no desktop hit region or chat.
class ModelPreview extends StatefulWidget {
  const ModelPreview({super.key, required this.entry, required this.onReady});
  final File entry;
  final VoidCallback onReady;

  @override
  State<ModelPreview> createState() => _ModelPreviewState();
}

class _ModelPreviewState extends State<ModelPreview> {
  final _view = WebviewController();
  StreamSubscription<dynamic>? _messages;
  Timer? _timeout;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      await _view.initialize();
      if (!mounted) {
        await _view.dispose();
        return;
      }
      final exeDir = File(Platform.resolvedExecutable).parent;
      await _view.addVirtualHostNameMapping(
        'preview.local',
        '${exeDir.path}/data/flutter_assets/assets/web',
        WebviewHostResourceAccessKind.allow,
      );
      await _view.addVirtualHostNameMapping(
        'model.local',
        widget.entry.parent.path,
        WebviewHostResourceAccessKind.allow,
      );
      if (!mounted) return;
      await _view.setBackgroundColor(Colors.transparent);
      if (!mounted) return;
      _messages = _view.webMessage.listen((message) {
        if (message != '[pet] preview-ready' || _ready || _failed) return;
        _timeout?.cancel();
        setState(() => _ready = true);
        widget.onReady();
      });
      _timeout = Timer(const Duration(seconds: 20), () {
        setState(() => _failed = true);
      });
      final model = Uri.encodeComponent(widget.entry.uri.pathSegments.last);
      await _view.loadUrl('https://preview.local/kurisu.html?model=$model');
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _messages?.cancel();
    if (_view.value.isInitialized) _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 280,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
    ),
    child: _failed
        ? const Center(child: Text('预览失败，请检查模型资源及 WebView2，重新选择模型包。'))
        : Stack(
            fit: StackFit.expand,
            children: [
              ValueListenableBuilder(
                valueListenable: _view,
                builder: (context, value, _) => value.isInitialized
                    ? IgnorePointer(child: Webview(_view))
                    : const SizedBox.shrink(),
              ),
              if (!_ready) const Center(child: CircularProgressIndicator()),
            ],
          ),
  );
}
