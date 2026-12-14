import 'package:flutter/widgets.dart';

import 'photo_files/photo_files_io.dart'
    if (dart.library.js_interop) 'photo_files/photo_files_web.dart'
    as impl;

/// Stores progress photo images privately on the device (never the gallery).
abstract final class PhotoFiles {
  /// Tests point this at a temp folder instead of the app documents folder.
  static String? debugDir;

  static Future<void> init() => impl.init(debugDir);
  static Future<void> save(String name, List<int> bytes) =>
      impl.save(name, bytes);
  static Future<void> delete(String name) => impl.delete(name);
  static bool exists(String name) => impl.exists(name);

  /// Image for display; [width] decodes a smaller copy for thumbnails.
  static ImageProvider provider(String name, {int? width}) {
    final p = impl.provider(name);
    return width == null
        ? p
        : ResizeImage(p, width: width, allowUpscaling: false);
  }
}
