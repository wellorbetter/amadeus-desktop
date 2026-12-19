import 'dart:convert';
import 'dart:io';

abstract interface class LocalSpeech {
  Future<String?> run({String? readAloud});
  void stop();
}

class WindowsSpeech implements LocalSpeech {
  Process? _process;
  bool _stopped = false;

  // The command is fixed. Spoken text only travels through standard input.
  static const _setup = r'''
$ErrorActionPreference = 'Stop'
[Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
Add-Type -AssemblyName System.Speech
''';
  static const _listen = r'''
$engine = New-Object System.Speech.Recognition.SpeechRecognitionEngine
try {
  $engine.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar))
  $engine.SetInputToDefaultAudioDevice()
  $result = $engine.Recognize([TimeSpan]::FromSeconds(8))
  if ($result) { [Console]::Write($result.Text) }
} finally { $engine.Dispose() }
''';
  static const _play = r'''
$voice = New-Object System.Speech.Synthesis.SpeechSynthesizer
try { $voice.Speak([Console]::In.ReadToEnd()) } finally { $voice.Dispose() }
''';

  @override
  Future<String?> run({String? readAloud}) async {
    if (!Platform.isWindows) return null;
    final root = Platform.environment['SystemRoot'];
    if (root == null) return null;
    try {
      final process = await Process.start(
        '$root/System32/WindowsPowerShell/v1.0/powershell.exe',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          _setup + (readAloud == null ? _listen : _play),
        ],
      );
      _process = process;
      if (_stopped) {
        process.kill();
        return null;
      }
      final output = process.stdout.transform(utf8.decoder).join();
      final errors = process.stderr.drain<void>();
      if (readAloud != null) process.stdin.add(utf8.encode(readAloud));
      await process.stdin.close();
      final code = await process.exitCode;
      await errors;
      final text = await output;
      return code == 0 && !_stopped ? text.trim() : null;
    } on IOException {
      _process?.kill();
      return null;
    }
  }

  @override
  void stop() {
    _stopped = true;
    _process?.kill();
  }
}
