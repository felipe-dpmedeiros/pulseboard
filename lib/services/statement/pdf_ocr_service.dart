import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:pdfx/pdfx.dart';

class PdfOcrService {
  const PdfOcrService();

  Future<String> extractText(String filePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    PdfDocument? document;
    final output = StringBuffer();

    try {
      document = await PdfDocument.openFile(filePath);
      final pageCount = document.pagesCount;
      final maxPages = pageCount > 12 ? 12 : pageCount;

      for (var pageNumber = 1; pageNumber <= maxPages; pageNumber++) {
        final page = await document.getPage(pageNumber);
        try {
          final rendered = await page.render(
            width: page.width * 2,
            height: page.height * 2,
            format: PdfPageImageFormat.jpeg,
            backgroundColor: '#FFFFFF',
          );

          if (rendered?.bytes == null) {
            continue;
          }

          final tempFile = File(
            '${Directory.systemTemp.path}/pulseboard_ocr_${DateTime.now().microsecondsSinceEpoch}_$pageNumber.jpg',
          );
          await tempFile.writeAsBytes(rendered!.bytes, flush: true);

          try {
            final inputImage = InputImage.fromFilePath(tempFile.path);
            final recognized = await recognizer.processImage(inputImage);
            if (recognized.text.trim().isNotEmpty) {
              output.writeln(recognized.text);
            }
          } finally {
            if (await tempFile.exists()) {
              await tempFile.delete();
            }
          }
        } finally {
          await page.close();
        }
      }

      return output.toString().trim();
    } finally {
      await document?.close();
      await recognizer.close();
    }
  }
}
