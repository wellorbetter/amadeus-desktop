import 'package:flutter/material.dart';
import '../services/shared_step.dart';
import '../attention_feedback/attention_feedback.dart';

class SharedStepPanel extends StatefulWidget {
  const SharedStepPanel(this.client, {super.key, this.policy});
  final AttentionPolicy? policy;
  final SharedStepClient client;
  @override
  State<SharedStepPanel> createState() => _SharedStepState();
}

class _SharedStepState extends State<SharedStepPanel> {
  SharedStep? step;
  String code = '';
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    if (widget.client.paired) _load();
  }

  Future<void> _load({String? pair, bool complete = false}) async {
    setState(() {
      busy = true;
      error = null;
      step = null;
    });
    final result = await widget.client.read(pair: pair, confirmed: complete);
    if (!mounted) return;
    if (result?.status == 'open') widget.client.markSeen();
    setState(() {
      busy = false;
      step = result;
      if (result == null) error = '暂时无法读取，请确认配对码、授权和工作台状态。';
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('本机共享跟进'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.policy case final AttentionPolicy policy) AttentionSettings(policy),
          if (!widget.client.paired) ...[
            const Text('在工作台的跟进中生成配对码。只读取这条摘要和状态，不加入远端对话。'),
            TextField(
              enabled: !busy,
              obscureText: true,
              decoration: const InputDecoration(labelText: '粘贴配对码'),
              onChanged: (v) => setState(() => code = v.trim()),
            ),
          ],
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (step case final SharedStep current)
            if (current.status == 'open') ...[
              Text(current.summary),
              const SizedBox(height: 12),
              Text(current.canFinish ? '确认完成后工作台将停止跟进。' : '只读 · 可在工作台处理'),
            ] else
              Text(current.status == 'done' ? '已完成，不再提醒' : '已稍后，请到期再看'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('关闭'),
      ),
      if (widget.client.paired) ...[
        TextButton(
          onPressed: busy
              ? null
              : () {
                  widget.client.disconnect();
                  Navigator.pop(context);
                },
          child: const Text('断开'),
        ),
        TextButton(
          onPressed: busy ? null : () => _load(),
          child: const Text('刷新'),
        ),
        if (step?.canFinish == true && step?.status == 'open')
          FilledButton(
            onPressed: () => _load(complete: true),
            child: const Text('确认已完成'),
          ),
      ] else
        FilledButton(
          onPressed: busy || !SharedStepClient.valid(code)
              ? null
              : () => _load(pair: code),
          child: const Text('配对并查看'),
        ),
    ],
  );
}
