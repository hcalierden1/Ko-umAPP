import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The browser has no private file system here; keep images in local storage.
final _mem = <String, Uint8List>{};
const _prefix = 'photo_img_';

Future<void> init(String? debugDir) async {
  final prefs = await SharedPreferences.getInstance();
  for (final k in prefs.getKeys()) {
    if (k.startsWith(_prefix) &&
        !_mem.containsKey(k.substring(_prefix.length))) {
      _mem[k.substring(_prefix.length)] = base64Decode(prefs.getString(k)!);
    }
  }
}

Future<void> save(String name, List<int> bytes) async {
  _mem[name] = Uint8List.fromList(bytes);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('$_prefix$name', base64Encode(bytes));
}

Future<void> delete(String name) async {
  _mem.remove(name);
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('$_prefix$name');
}

bool exists(String name) => _mem.containsKey(name);

ImageProvider provider(String name) => MemoryImage(_mem[name] ?? Uint8List(0));
