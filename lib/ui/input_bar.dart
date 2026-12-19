import 'package:flutter/material.dart';
import '../services/pet_config.dart';
import '../voice/voice.dart';

/// 桌宠输入栏：底部毛玻璃输入框。
class PetInputBar extends StatefulWidget {
  const PetInputBar({
    super.key,
    required this.onSend,
    this.enabled = true,
    this.autofocus = false,
    this.spokenText = '',
    this.speechFactory = WindowsSpeech.new,
    this.onVoiceChange,
  });

  final Future<void> Function(String text) onSend;
  final bool enabled;
  final bool autofocus;
  final String spokenText;
  final LocalSpeech Function() speechFactory;
  final ValueChanged<bool>? onVoiceChange;

  @override
  State<PetInputBar> createState() => _PetInputBarState();
}

class _PetInputBarState extends State<PetInputBar> {
  final TextEditingController _controller = TextEditingController();
  bool _busy = false;
  LocalSpeech? _speech;
  bool _reading = false;

  Future<void> _toggleVoice({required bool read}) async {
    if (_speech != null) {
      _speech!.stop();
      setState(() => _speech = null);
      widget.onVoiceChange?.call(false);
      return;
    }
    final speech = widget.speechFactory();
    setState(() {
      _speech = speech;
      _reading = read;
    });
    widget.onVoiceChange?.call(true);
    final result = await speech.run(readAloud: read ? widget.spokenText : null);
    if (!mounted || _speech != speech) return;
    setState(() => _speech = null);
    widget.onVoiceChange?.call(false);
    if (result == null || (!read && result.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result == null ? '本机语音不可用，可继续打字。' : '未识别到语音。'),
      ));
    } else if (!read) {
      final text = _controller.text + result;
      _controller.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  void dispose() {
    _speech?.stop();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _busy || _speech != null) return;
    setState(() => _busy = true);
    _controller.clear();
    try {
      await widget.onSend(text);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC1C2138),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x557C8CFF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              autofocus: widget.autofocus,
              enabled: widget.enabled && !_busy,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: '和${PetConfig.instance.assistantName}说点什么…',
                hintStyle: TextStyle(color: Color(0x8899A3C7), fontSize: 13),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
              onSubmitted: (_) => _send(),
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
            ),
          ),
          if (_speech == null || !_reading)
            IconButton(
              tooltip: _speech == null ? '本机听写' : '停止听写',
              onPressed: widget.enabled && !_busy ? () => _toggleVoice(read: false) : null,
              icon: Icon(_speech == null ? Icons.mic_none : Icons.stop, color: Colors.white),
            ),
          if ((_speech == null && widget.spokenText.isNotEmpty) || (_speech != null && _reading))
            IconButton(
              tooltip: _speech == null ? '朗读气泡' : '停止朗读',
              onPressed: !_busy ? () => _toggleVoice(read: true) : null,
              icon: Icon(_speech == null ? Icons.volume_up_outlined : Icons.stop, color: Colors.white),
            ),
          IconButton(
            onPressed: (widget.enabled && !_busy && _speech == null) ? _send : null,
            icon: const Icon(
              Icons.send_rounded,
              size: 18,
              color: Color(0xFF7C8CFF),
            ),
            tooltip: '发送',
          ),
        ],
      ),
    );
  }
}
