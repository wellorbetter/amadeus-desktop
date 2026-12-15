import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/services/pet_config.dart';
import 'package:timepet/services/pet_model.dart';
import 'package:timepet/ui/settings_panel.dart';
import 'package:timepet/wardrobe/wardrobe.dart';

void main() {
  late Directory temp, source;
  late PetConfig cfg;
  void model(String name, String texture, {String rig = 'dummy.moc'}) {
    File('${source.path}/$name.model.json').writeAsStringSync(
      jsonEncode({
        'model': rig,
        'textures': [texture],
      }),
    );
  }

  setUp(() {
    temp = Directory.systemTemp.createTempSync('wardrobe-');
    source = Directory('${temp.path}/fixture')..createSync();
    for (final asset in [
      'dummy.moc',
      'original.png',
      'green.png',
      'other.moc',
    ]) {
      File('${source.path}/$asset').writeAsBytes([1, 2]);
    }
    model('demo', 'original.png');
    model('demo.outfit-Green', 'green.png');
    cfg = PetConfig(pathOverride: '${temp.path}/config.json')
      ..modelPath = '${source.path}/demo.model.json'
      ..assistantName = 'Test'
      ..soulText = 'Example'
      ..soundEnabled = true;
  });
  tearDown(() => temp.deleteSync(recursive: true));
  test('one package, switch and restore without changing identity', () async {
    final installed = await PetModel.importFromFile(
      cfg.modelPath,
      targetRoot: '${temp.path}/imported',
      config: cfg,
    );
    expect(PetModel.packageEntries(source.path), hasLength(1));
    expect(PetModel.installed(roots: [temp.path]), hasLength(2));
    final wardrobe = Wardrobe.open(installed.path);
    expect(wardrobe.choices.map((v) => v.name), ['原装', 'Green']);
    await wardrobe.wear(cfg, wardrobe.choices.last.path);
    final reloaded = PetConfig(pathOverride: cfg.path)..load();
    expect(reloaded.modelPath, endsWith('demo.outfit-Green.model.json'));
    expect(reloaded.assistantName, 'Test');
    expect(reloaded.soulText, 'Example');
    expect(reloaded.soundEnabled, isTrue);
    final closet = Wardrobe.open(reloaded.modelPath);
    await closet.wear(reloaded, closet.original);
    expect(reloaded.modelPath, installed.path);
  });
  test(
    'missing texture, other rig and invalid selection keep current look',
    () async {
      model('demo.outfit-Bad', 'missing.png');
      model('demo.outfit-Other', 'green.png', rig: 'other.moc');
      model('demo.outfit-Outside', r'..\green.png');
      final wardrobe = Wardrobe.open(cfg.modelPath);
      for (final entry in wardrobe.choices.where(
        (v) => ['Bad', 'Other', 'Outside'].contains(v.name),
      )) {
        await expectLater(wardrobe.wear(cfg, entry.path), throwsArgumentError);
        expect(cfg.modelPath, wardrobe.original);
      }
      await expectLater(wardrobe.wear(cfg, 'unknown'), throwsArgumentError);
    },
  );
  test('failed write restores the old path', () async {
    final failing = PetConfig(pathOverride: source.path)
      ..modelPath = cfg.modelPath;
    final wardrobe = Wardrobe.open(cfg.modelPath);
    await expectLater(
      wardrobe.wear(failing, wardrobe.choices.last.path),
      throwsStateError,
    );
    expect(failing.modelPath, wardrobe.original);
  });
  testWidgets('choose an outfit from settings', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SettingsPage(config: cfg)));
    await tester.tap(find.text('我的衣柜'));
    await tester.pumpAndSettle();
    expect(find.text('原装'), findsOneWidget);
    await tester.tap(find.text('Green'));
    // Dialog completion runs in the test clock. File reads run on the host.
    for (var n = 0; n < 30 && cfg.revision.value == 0; n++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    await tester.pumpAndSettle();
    expect(cfg.modelPath, endsWith('demo.outfit-Green.model.json'));
    await tester.pumpWidget(const SizedBox());
  });
}
