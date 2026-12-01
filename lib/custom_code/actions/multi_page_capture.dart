// =============================================================================
// CARTLEDGER — CUSTOM ACTION: MULTI-PAGE RECEIPT CAPTURE & COMPRESSION
// =============================================================================
// Packages:
//   image_picker: ^1.1.2
//   image: ^4.2.0
// =============================================================================

import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;

class CapturedReceiptPage {
  final int pageIndex;
  final Uint8List bytes;
  final int width;
  final int height;

  CapturedReceiptPage({
    required this.pageIndex,
    required this.bytes,
    required this.width,
    required this.height,
  });
}

class MultiPageCaptureAction {
  static final ImagePicker _picker = ImagePicker();

  /// Captures single photo from Camera and compresses long edge <= 2000px
  static Future<CapturedReceiptPage?> captureFromCamera({int nextPageIndex = 0}) async {
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
    );

    if (photo == null) return null;
    final bytes = await photo.readAsBytes();
    return _compressImage(bytes, nextPageIndex);
  }

  /// Selects multiple photos from Gallery and compresses each
  static Future<List<CapturedReceiptPage>> pickFromGallery({int startIndex = 0}) async {
    final List<XFile> images = await _picker.pickMultiImage();
    if (images.isEmpty) return [];

    final List<CapturedReceiptPage> pages = [];
    int currentIndex = startIndex;

    for (final xfile in images) {
      if (pages.length >= 10) break; // Max 10 pages per receipt limit
      final bytes = await xfile.readAsBytes();
      final page = await _compressImage(bytes, currentIndex++);
      if (page != null) {
        pages.add(page);
      }
    }

    return pages;
  }

  /// Compresses image to JPEG 80% with long edge max 2000px
  static Future<CapturedReceiptPage?> _compressImage(Uint8List rawBytes, int pageIndex) async {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return null;

    img.Image processed = decoded;

    // Resize if long edge > 2000 px
    const int maxEdge = 2000;
    if (decoded.width > maxEdge || decoded.height > maxEdge) {
      if (decoded.width >= decoded.height) {
        processed = img.copyResize(decoded, width: maxEdge);
      } else {
        processed = img.copyResize(decoded, height: maxEdge);
      }
    }

    // Encode to JPEG at 80% quality
    final Uint8List compressedJpg = Uint8List.fromList(img.encodeJpg(processed, quality: 80));

    return CapturedReceiptPage(
      pageIndex: pageIndex,
      bytes: compressedJpg,
      width: processed.width,
      height: processed.height,
    );
  }
}
