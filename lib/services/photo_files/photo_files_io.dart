import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

Directory? _dir;

Future<void> init(String? debugDir) async {
  if (_dir != null && debugDir == null) return;
  final base = debugDir ?? (await getApplicationDocumentsDirectory()).path;
  _dir = Directory('$base${Platform.pathSeparator}progress_photos');
  await _dir!.create(recursive: true);
}

File _file(String name) => File('${_dir!.path}${Platform.pathSeparator}$name');

Future<void> save(String name, List<int> bytes) async {
  await _file(name).writeAsBytes(bytes, flush: true);
}

Future<void> delete(String name) async {
  final f = _file(name);
  if (await f.exists()) await f.delete();
}

bool exists(String name) => _dir != null && _file(name).existsSync();

ImageProvider provider(String name) => FileImage(_file(name));
