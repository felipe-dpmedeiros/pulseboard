import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../models/ai_chat.dart';

class MediaAttachmentService {
  const MediaAttachmentService();

  Future<ChatAttachment> enrichAttachment(ChatAttachment attachment) async {
    if (attachment.type != ChatAttachmentType.image) {
      return attachment;
    }

    final file = File(attachment.path);
    if (!await file.exists()) {
      return attachment;
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFilePath(file.path);
      final recognized = await recognizer.processImage(inputImage);
      final text = recognized.text.trim();
      if (text.isEmpty) {
        return attachment;
      }

      final normalized =
          text.length > 1800 ? '${text.substring(0, 1800)}...' : text;
      return attachment.copyWith(extractedText: normalized);
    } catch (_) {
      return attachment;
    } finally {
      await recognizer.close();
    }
  }
}
