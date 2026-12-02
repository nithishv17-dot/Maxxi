import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'weight_ocr_service.dart';

Future<WeightExtractionResult> extractWeightFromPathImpl(
  String imagePath, {
  String preferredUnit = 'kg',
}) async {
  final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizedText = await textRecognizer.processImage(inputImage);
    return WeightOcrService.parseWeightFromText(
      recognizedText.text,
      preferredUnit: preferredUnit,
    );
  } catch (e) {
    return WeightExtractionResult(
      rawText: '',
      ocrSupported: false,
    );
  } finally {
    await textRecognizer.close();
  }
}
