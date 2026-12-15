import 'dart:io';

import '../services/pet_config.dart';
import '../services/pet_model.dart';

/// A local wardrobe shares its directory and rig with the original entry.
class Wardrobe {
  Wardrobe(this.original, this.choices);
  final String original;
  final List<({String name, String path})> choices;

  static Wardrobe open(String current) {
    final file = File(current);
    final suffix = PetModel.legacySuffix;
    final name = file.uri.pathSegments.last;
    if (!name.toLowerCase().endsWith(suffix)) {
      throw ArgumentError('请选择兼容的形象');
    }
    final base = name
        .substring(0, name.length - suffix.length)
        .split(PetModel.outfitMarker)
        .first;
    final prefix = '$base${PetModel.outfitMarker}';
    final entries = file.parent.listSync(followLinks: false).whereType<File>();
    final original = entries
        .where(
          (e) =>
              e.uri.pathSegments.last.toLowerCase() ==
              '$base$suffix'.toLowerCase(),
        )
        .firstOrNull;
    if (original == null) throw ArgumentError('未找到原装配置');
    final variants = <({String name, String path})>[];
    for (final entry in entries) {
      final leaf = entry.uri.pathSegments.last;
      if (!leaf.startsWith(prefix) || !leaf.toLowerCase().endsWith(suffix)) {
        continue;
      }
      final label = leaf
          .substring(prefix.length, leaf.length - suffix.length)
          .trim();
      if (label.isNotEmpty) variants.add((name: label, path: entry.path));
    }
    variants.sort((a, b) => a.name.compareTo(b.name));
    return Wardrobe(original.path, [
      (name: '原装', path: original.path),
      ...variants,
    ]);
  }

  Future<void> wear(PetConfig config, String path) async {
    if (!choices.any((item) => item.path == path)) {
      throw ArgumentError('请从当前衣柜选择');
    }
    await PetModel.switchAppearance(
      config,
      path,
      original: path == original ? null : original,
    );
  }
}
