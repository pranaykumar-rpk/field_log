import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class PhotoStore {
  PhotoStore({this.directoryProvider});

  /// Keeps base64-encoded payloads safely under Firestore's 1 MiB document limit.
  static const maxInlinePhotoBytes = 650 * 1024;

  final Future<Directory> Function()? directoryProvider;

  Future<Directory> _directory() async {
    if (directoryProvider != null) {
      final dir = await directoryProvider!();
      return dir.create(recursive: true);
    }
    final base = await getApplicationSupportDirectory();
    return Directory(p.join(base.path, 'visit_photos')).create(recursive: true);
  }

  Future<String> persist(String sourcePath) async {
    final directory = await _directory();
    final extension = p.extension(sourcePath).toLowerCase();
    final name = '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}';
    await File(sourcePath).copy(p.join(directory.path, name));
    return name;
  }

  Future<String?> readAsBase64(String name) async {
    final file = await resolve(name);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > maxInlinePhotoBytes) return null;
    return base64Encode(bytes);
  }

  Future<String?> persistBase64(
    String base64Data, {
    String? preferredName,
  }) async {
    if (base64Data.isEmpty) return null;
    try {
      final bytes = base64Decode(base64Data);
      if (bytes.isEmpty) return null;
      final directory = await _directory();
      final candidate = preferredName == null
          ? ''
          : p.basename(preferredName).trim();
      final name = candidate.isNotEmpty ? candidate : '${const Uuid().v4()}.jpg';
      final target = File(p.join(directory.path, name));
      if (!await target.exists()) {
        await target.writeAsBytes(bytes, flush: true);
      }
      return name;
    } catch (_) {
      return null;
    }
  }

  Future<File> resolve(String name) async {
    final directory = await _directory();
    return File(p.join(directory.path, p.basename(name)));
  }

  Future<void> remove(String name) async {
    final file = await resolve(name);
    if (await file.exists()) await file.delete();
  }
}
