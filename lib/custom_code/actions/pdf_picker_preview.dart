// =============================================================================
// CARTLEDGER — CUSTOM ACTION: PDF PICKER & MULTI-PAGE RASTERIZER
// =============================================================================
// Packages:
//   file_picker: ^8.1.2
//   pdfx: ^2.6.0
// =============================================================================

import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:pdfx/pdfx.dart';
import 'multi_page_capture.dart';

class PdfPickerRasterizerAction {
  /// Picks a PDF file and rasterizes pages to image buffers for preview & upload
  static Future<List<CapturedReceiptPage>> pickAndRasterizePdf() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) return [];

    final PlatformFile file = result.files.first;
    if (file.bytes == null) {
      throw Exception('Could not read PDF bytes from picker');
    }

    // Check 15MB file size limit
    if (file.size > 15 * 1024 * 1024) {
      throw Exception('PDF file exceeds maximum allowed size of 15 MB');
    }

    final pdfDocument = await PdfDocument.openData(file.bytes!);
    final int pageCount = pdfDocument.pagesCount;
    final int pagesToRender = pageCount > 10 ? 10 : pageCount; // Max 10 pages limit

    final List<CapturedReceiptPage> renderedPages = [];

    for (int i = 1; i <= pagesToRender; i++) {
      final page = await pdfDocument.getPage(i);
      final PdfPageImage? pageImage = await page.render(
        width: page.width * 2,
        height: page.height * 2,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
      );
      await page.close();

      if (pageImage != null) {
        renderedPages.add(
          CapturedReceiptPage(
            pageIndex: i - 1,
            bytes: pageImage.bytes,
            width: pageImage.width ?? (page.width * 2).toInt(),
            height: pageImage.height ?? (page.height * 2).toInt(),
          ),
        );
      }
    }

    await pdfDocument.close();
    return renderedPages;
  }
}
