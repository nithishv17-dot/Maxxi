import 'weight_ocr_service.dart';

Future<WeightExtractionResult> extractWeightFromPathImpl(
  String imagePath, {
  String preferredUnit = 'kg',
}) async {
  // On Web, on-device ML Kit text recognition is unavailable; prompt manual review/entry
  return const WeightExtractionResult(
    rawText: '',
    ocrSupported: false,
  );
}
