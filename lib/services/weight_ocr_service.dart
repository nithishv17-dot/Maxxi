import 'weight_ocr_web.dart'
    if (dart.library.io) 'weight_ocr_io.dart' as impl;

class WeightExtractionResult {
  final double? weightValue;
  final String? detectedUnit; // 'kg', 'lbs', or null
  final String rawText;
  final List<double> candidates;
  final bool ocrSupported;

  const WeightExtractionResult({
    this.weightValue,
    this.detectedUnit,
    this.rawText = '',
    this.candidates = const [],
    this.ocrSupported = true,
  });

  bool get hasDetection => weightValue != null;
}

class WeightOcrService {
  /// Runs offline OCR on [imagePath] (on Android/iOS) and extracts a weight reading.
  static Future<WeightExtractionResult> extractFromImagePath(
    String imagePath, {
    String preferredUnit = 'kg',
  }) {
    return impl.extractWeightFromPathImpl(
      imagePath,
      preferredUnit: preferredUnit,
    );
  }

  /// Parses body weight values from recognized OCR text.
  static WeightExtractionResult parseWeightFromText(
    String rawText, {
    String preferredUnit = 'kg',
  }) {
    if (rawText.trim().isEmpty) {
      return const WeightExtractionResult(rawText: '');
    }

    // Normalize common scale OCR quirks (comma decimal separator, stray spaces)
    final normalized = rawText
        .replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}.${m[2]}')
        .replaceAll('O', '0')
        .replaceAll('o', '0');

    // 1. High-confidence match: number immediately followed by kg or lb(s)
    final unitPattern = RegExp(
      r'(\d{2,3}(?:\.\d{1,2})?)\s*(kg|kgs|kilograms?|lb|lbs|pounds?)\b',
      caseSensitive: false,
    );

    final unitMatches = unitPattern.allMatches(normalized).toList();
    for (final match in unitMatches) {
      final val = double.tryParse(match.group(1) ?? '');
      final rawUnit = (match.group(2) ?? '').toLowerCase();
      final unit = rawUnit.startsWith('lb') || rawUnit.startsWith('pound')
          ? 'lbs'
          : 'kg';

      if (val != null && _isPlausibleWeight(val, unit)) {
        return WeightExtractionResult(
          weightValue: double.parse(val.toStringAsFixed(1)),
          detectedUnit: unit,
          rawText: rawText,
          candidates: [val],
          ocrSupported: true,
        );
      }
    }

    // 2. General numeric extraction: prefer decimals (e.g. 74.6) over bare integers
    final numPattern = RegExp(r'\b(\d{2,3}(?:\.\d{1,2})?)\b');
    final decimalCandidates = <double>[];
    final intCandidates = <double>[];

    for (final match in numPattern.allMatches(normalized)) {
      final token = match.group(1) ?? '';
      final val = double.tryParse(token);
      if (val == null || !_isPlausibleWeight(val, preferredUnit)) continue;

      if (token.contains('.')) {
        decimalCandidates.add(double.parse(val.toStringAsFixed(1)));
      } else {
        intCandidates.add(val);
      }
    }

    final allCandidates = [...decimalCandidates, ...intCandidates];
    if (allCandidates.isEmpty) {
      return WeightExtractionResult(rawText: rawText, ocrSupported: true);
    }

    return WeightExtractionResult(
      weightValue: allCandidates.first,
      detectedUnit: preferredUnit,
      rawText: rawText,
      candidates: allCandidates.toSet().toList(),
      ocrSupported: true,
    );
  }

  static bool _isPlausibleWeight(double value, String unit) {
    if (unit == 'lbs') {
      return value >= 55.0 && value <= 700.0;
    }
    return value >= 25.0 && value <= 350.0;
  }
}
