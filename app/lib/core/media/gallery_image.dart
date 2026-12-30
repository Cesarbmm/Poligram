import 'dart:math';

import 'package:flutter/services.dart';

Future<GalleryImage?> pickGalleryImage() async {
  final bytes = await const MethodChannel('poligram/post_photo')
      .invokeMethod<Uint8List>('choose');
  return bytes == null ? null : GalleryImage(bytes);
}

class GalleryImage {
  GalleryImage._(this.bytes, this.extension);
  final Uint8List bytes;
  final String extension;
  String get mime => extension == 'jpg' ? 'image/jpeg' : 'image/$extension';

  factory GalleryImage(Uint8List bytes) {
    if (bytes.length > 5242880 || bytes.length < 12) {
      throw const FormatException();
    }
    bool starts(List<int> signature, [int offset = 0]) {
      for (var i = 0; i < signature.length; i++) {
        if (signature[i] != bytes[i + offset]) return false;
      }
      return true;
    }

    final ext = starts([255, 216, 255])
        ? 'jpg'
        : starts([137, 80, 78, 71, 13, 10, 26, 10])
        ? 'png'
        : starts('RIFF'.codeUnits) && starts('WEBP'.codeUnits, 8)
        ? 'webp'
        : null;
    if (ext == null) throw const FormatException();
    return GalleryImage._(Uint8List.fromList(bytes).asUnmodifiableView(), ext);
  }
}

String newMediaId() {
  final random = Random.secure();
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replaceAllMapped(
    RegExp('[xy]'),
    (match) => (match[0] == 'x' ? random.nextInt(16) : 8 + random.nextInt(4))
        .toRadixString(16),
  );
}
