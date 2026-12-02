import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'photo_storage_web.dart'
    if (dart.library.io) 'photo_storage_io.dart' as impl;

/// Cross-platform persistence and rendering for captured weekly check-in photos.
class PhotoStorageService {
  /// Persists an [XFile] photo permanently (AppDocumentsDirectory on mobile,
  /// base64 data URI on Web) and returns the stored reference string.
  static Future<String> persistPhoto(XFile file, {String prefix = 'body'}) {
    return impl.persistPhotoImpl(file, prefix: prefix);
  }

  /// Builds a Flutter image widget for a stored photo reference.
  static Widget buildPhotoWidget(
    String path, {
    BoxFit fit = BoxFit.cover,
    double? width,
    double? height,
  }) {
    return impl.buildPhotoWidgetImpl(
      path,
      fit: fit,
      width: width,
      height: height,
    );
  }
}
