import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/services/pet_config.dart';
import 'package:timepet/services/pet_model.dart';
import 'package:timepet/ui/settings_panel.dart';

void main() {
  late Directory root;
  late Directory package;
  late PetConfig settings;
  late String configPath;

  setUp(() {
    root = Directory.systemTemp.createTempSync('preview-test-');
    package = Directory('${root.path}/Example')..createSync();
    configPath = '${root.path}/settings.json';
    settings = PetConfig(pathOverride: configPath)
      ..modelPath = 'Original.model.json'
      ..soulText = 'Example style'
      ..save();
    File('${package.path}/Example.model.json').writeAsStringSync(
      jsonEncode({
        'model': 'Example.moc',
        'textures': ['texture.png'],
      }),
    );
    File('${package.path}/Example.moc').writeAsBytesSync([1]);
    File('${package.path}/texture.png').writeAsBytesSync([2]);
  });

  tearDown(() => root.deleteSync(recursive: true));

  testWidgets('existing user can open and dismiss preview without applying', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: SettingsPage(config: settings)));
    await tester.tap(find.text('预览并更换本机模型'));
    await tester.pumpAndSettle();
    expect(find.text('选择模型包'), findsOneWidget);
    final apply = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '导入并使用'),
    );
    expect(apply.onPressed, isNull);
    await tester.ensureVisible(find.text('稍后设置'));
    await tester.tap(find.text('稍后设置'));
    await tester.pumpAndSettle();
    expect(find.text('预览并更换本机模型'), findsOneWidget);
    expect(settings.modelPath, 'Original.model.json');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'inspection does not activate a package, applying persists across reload',
    () async {
      final check = await PetModel.inspectPackage(package.path);
      expect(
        (PetConfig(pathOverride: configPath)..load()).modelPath,
        'Original.model.json',
      );
      expect(settings.modelPath, 'Original.model.json');
      final result = await PetModel.importFromFile(
        check.entryPath,
        targetRoot: '${root.path}/installed',
        config: settings,
      );
      final reopened = PetConfig(pathOverride: configPath)..load();
      expect(reopened.modelPath, result.path);
      expect(File(reopened.modelPath).existsSync(), isTrue);
      expect(reopened.soulText, 'Example style');
    },
  );

  test(
    'a missing texture blocks preview without replacing the selection',
    () async {
      File('${package.path}/texture.png').deleteSync();
      await expectLater(
        PetModel.inspectPackage(package.path),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'reason',
            contains('texture.png'),
          ),
        ),
      );
      expect(settings.modelPath, 'Original.model.json');
    },
  );

  test(
    'failed config save restores the existing model and removes the new copy',
    () async {
      final invalid = PetConfig(pathOverride: root.path)
        ..modelPath = 'Original.model.json';
      final check = await PetModel.inspectPackage(package.path);
      await expectLater(
        PetModel.importFromFile(
          check.entryPath,
          targetRoot: '${root.path}/installed',
          config: invalid,
        ),
        throwsStateError,
      );
      expect(invalid.modelPath, 'Original.model.json');
      expect(Directory('${root.path}/installed/Example').existsSync(), isFalse);
    },
  );
}
