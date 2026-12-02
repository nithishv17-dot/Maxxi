import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

Future<String> persistPhotoImpl(XFile file, {String prefix = 'body'}) async {
  try {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return file.path;
    final b64 = base64Encode(bytes);
    return 'data:image/jpeg;base64,$b64';
  } catch (_) {
    return file.path;
  }
}

Widget buildPhotoWidgetImpl(
  String path, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
}) {
  if (path.startsWith('data:image')) {
    final commaIdx = path.indexOf(',');
    if (commaIdx != -1) {
      final bytes = base64Decode(path.substring(commaIdx + 1));
      return Image.memory(
        bytes,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => _fallbackBox(width, height),
      );
    }
  }

  return Image.network(
    path,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: (_, _, _) => _fallbackBox(width, height),
  );
}

Widget _fallbackBox(double? width, double? height) {
  return Container(
    width: width,
    height: height,
    color: const Color(0xFF1A1D24),
    child: const Center(
      child: Icon(Icons.photo_camera_outlined, color: Color(0xFF64748B)),
    ),
  );
}
