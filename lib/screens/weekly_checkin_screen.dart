import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../services/photo_storage_service.dart';
import '../services/streak_service.dart';
import '../services/weight_ocr_service.dart';

class WeeklyCheckInScreen extends StatefulWidget {
  final Future<List<CameraDescription>> Function()? availableCamerasLoader;

  const WeeklyCheckInScreen({super.key, this.availableCamerasLoader});

  @override
  State<WeeklyCheckInScreen> createState() => _WeeklyCheckInScreenState();
}

class _WeeklyCheckInScreenState extends State<WeeklyCheckInScreen> {
  final PageController _pageController = PageController();
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  int _currentPage = 0;

  // Camera state
  List<CameraDescription> _cameras = [];
  CameraController? _cameraController;
  int _selectedCameraIndex = 0;
  bool _isCameraInitializing = false;
  String? _cameraError;
  FlashMode _flashMode = FlashMode.off;

  // Captured photos & weight state
  XFile? _bodyPhotoFile;
  XFile? _scalePhotoFile;
  String _weightUnit = 'kg';
  double? _ocrDetectedWeight;
  bool _isExtractingWeight = false;
  String _weightSource = 'manual';
  String? _ocrMessage;
  bool _isSubmitting = false;

  // Swipe handle drag state on Page 0
  double _swipeDragProgress = 0.0;

  @override
  void dispose() {
    _pageController.dispose();
    _weightController.dispose();
    _notesController.dispose();
    _cameraController?.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _initCameraIfNeeded() async {
    if (_cameraController != null && _cameraController!.value.isInitialized) {
      return;
    }
    if (_isCameraInitializing) return;

    setState(() {
      _isCameraInitializing = true;
      _cameraError = null;
    });

    try {
      final loader = widget.availableCamerasLoader ?? availableCameras;
      _cameras = await loader().timeout(const Duration(seconds: 4));
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _isCameraInitializing = false;
            _cameraError = 'No live camera detected. Use photo capture options below.';
          });
        }
        return;
      }

      // Prefer front camera for body check-in if available, else first camera
      final frontIdx = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _selectedCameraIndex = frontIdx >= 0 ? frontIdx : 0;
      await _startCameraController(_cameras[_selectedCameraIndex]);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCameraInitializing = false;
          _cameraError =
              'Camera preview unavailable. Use photo capture or gallery below.';
        });
      }
    }
  }

  Future<void> _startCameraController(CameraDescription camera) async {
    final prev = _cameraController;
    _cameraController = null;
    await prev?.dispose();

    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await controller.initialize();
      if (!kIsWeb) {
        await controller.setFlashMode(_flashMode);
      }
      if (mounted) {
        setState(() {
          _cameraController = controller;
          _isCameraInitializing = false;
          _cameraError = null;
        });
      } else {
        await controller.dispose();
      }
    } catch (e) {
      await controller.dispose();
      if (mounted) {
        setState(() {
          _cameraController = null;
          _isCameraInitializing = false;
          _cameraError =
              'Could not open live camera preview. Use photo capture below.';
        });
      }
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    setState(() => _isCameraInitializing = true);
    await _startCameraController(_cameras[_selectedCameraIndex]);
  }

  Future<void> _toggleFlash() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || kIsWeb) return;
    final nextMode =
        _flashMode == FlashMode.off ? FlashMode.torch : FlashMode.off;
    try {
      await controller.setFlashMode(nextMode);
      if (mounted) setState(() => _flashMode = nextMode);
    } catch (_) {}
  }

  Future<void> _captureFromLiveCamera() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      await _pickBodyPhoto(ImageSource.camera);
      return;
    }

    try {
      final file = await controller.takePicture();
      if (mounted) {
        setState(() => _bodyPhotoFile = file);
      }
    } catch (_) {
      await _pickBodyPhoto(ImageSource.camera);
    }
  }

  Future<void> _pickBodyPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 88,
        preferredCameraDevice: CameraDevice.front,
      );
      if (picked != null && mounted) {
        setState(() => _bodyPhotoFile = picked);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not capture photo: $e')),
        );
      }
    }
  }

  Future<void> _extractWeightFromPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 92,
      );
      if (picked == null || !mounted) return;

      setState(() {
        _scalePhotoFile = picked;
        _isExtractingWeight = true;
        _ocrMessage = null;
      });

      final persistedScalePath = await PhotoStorageService.persistPhoto(
        picked,
        prefix: 'scale',
      );

      final result = await WeightOcrService.extractFromImagePath(
        persistedScalePath,
        preferredUnit: _weightUnit,
      );

      if (!mounted) return;
      setState(() {
        _isExtractingWeight = false;
        if (result.hasDetection && result.weightValue != null) {
          _ocrDetectedWeight = result.weightValue;
          if (result.detectedUnit != null) {
            _weightUnit = result.detectedUnit!;
          }
          _weightController.text = result.weightValue!.toStringAsFixed(1);
          _weightSource = 'photo_ocr';
          _ocrMessage =
              'Extracted ${result.weightValue!.toStringAsFixed(1)} $_weightUnit from scale photo. Review or edit below.';
        } else {
          _ocrDetectedWeight = null;
          _ocrMessage = result.ocrSupported
              ? 'No weight digits recognized in photo. Please enter your weight manually.'
              : 'Scale photo attached. Enter weight manually in this environment.';
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isExtractingWeight = false;
          _ocrMessage = 'Could not scan photo. Enter weight manually below.';
        });
      }
    }
  }

  Future<void> _submitCheckIn() async {
    if (_bodyPhotoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF9A3412),
          content: Text('Body photo is required. Swipe to Camera to capture it.'),
        ),
      );
      _goToPage(1);
      return;
    }

    final parsedWeight =
        double.tryParse(_weightController.text.trim().replaceAll(',', '.'));
    if (parsedWeight == null || parsedWeight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF9A3412),
          content: Text('Enter a valid weight or extract it from a scale photo.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final streakService = context.read<StreakService>();
      final bodyPhotoPath = await PhotoStorageService.persistPhoto(
        _bodyPhotoFile!,
        prefix: 'body',
      );
      String? scalePhotoPath;
      if (_scalePhotoFile != null) {
        scalePhotoPath = await PhotoStorageService.persistPhoto(
          _scalePhotoFile!,
          prefix: 'scale',
        );
      }

      String finalSource = _weightSource;
      if (_ocrDetectedWeight != null &&
          (parsedWeight - _ocrDetectedWeight!).abs() > 0.05) {
        finalSource = 'photo_ocr_edited';
      }

      await streakService.completeWeeklyCheckIn(
        weightValue: double.parse(parsedWeight.toStringAsFixed(1)),
        weightUnit: _weightUnit,
        weightSource: finalSource,
        bodyPhotoPath: bodyPhotoPath,
        scalePhotoPath: scalePhotoPath,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text(
            'Weekly Check-In saved (${parsedWeight.toStringAsFixed(1)} $_weightUnit)! Next reminder in 7 days.',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final streakService = context.watch<StreakService>();

    return Scaffold(
      backgroundColor: AppTheme.primaryBackground,
      body: SafeArea(
        child: Column(
          children: [
            // Full-Screen Header & Stepper
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: AppTheme.textPrimary),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Day ${streakService.checkInCycleDay < 7 ? 7 : streakService.checkInCycleDay} Weekly Check-In',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          _currentPage == 0
                              ? 'Swipe left into camera to start'
                              : _currentPage == 1
                                  ? 'Capture required physique photo'
                                  : 'Verify weight & complete check-in',
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StepPill(currentStep: _currentPage + 1, totalSteps: 3),
                ],
              ),
            ),

            // Progress Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: List.generate(3, (index) {
                  final active = index <= _currentPage;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index < 2 ? 6 : 0),
                      decoration: BoxDecoration(
                        color: active
                            ? AppTheme.primaryAccent
                            : AppTheme.borderSubtle,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            const SizedBox(height: 8),

            // Full-Screen Swipeable Flow
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                  if (index == 1 && _bodyPhotoFile == null) {
                    _initCameraIfNeeded();
                  }
                },
                children: [
                  _buildOverviewSwipePage(streakService),
                  _buildCameraPage(),
                  _buildWeightReviewPage(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewSwipePage(StreakService streakService) {
    final latest = streakService.latestCheckIn;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.borderHighlight, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.accentSubtle,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '7TH-DAY ACCOUNTABILITY',
                    style: TextStyle(
                      color: AppTheme.primaryAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Progress Check-In Required',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Recurring reminders stay active until you capture your required body photo and log your current weight.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                _RequirementRow(
                  icon: Icons.camera_alt_rounded,
                  title: 'Required Body Photo',
                  subtitle: 'Swipe left to open the camera interface directly',
                  completed: _bodyPhotoFile != null,
                ),
                const SizedBox(height: 12),
                _RequirementRow(
                  icon: Icons.monitor_weight_rounded,
                  title: 'Current Weight (Manual or Scale Photo)',
                  subtitle: 'Type manually or scan your scale readout via OCR',
                  completed: _weightController.text.trim().isNotEmpty,
                ),
              ],
            ),
          ),

          if (latest != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  const Icon(Icons.history_rounded,
                      color: AppTheme.textMuted, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Last check-in: ${latest.formattedWeight} on ${latest.dateString}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Spacer(),

          // Interactive Swipe-to-Camera Bar
          LayoutBuilder(
            builder: (context, constraints) {
              final maxSlide = (constraints.maxWidth - 72).clamp(60.0, 400.0);
              return GestureDetector(
                onHorizontalDragUpdate: (details) {
                  setState(() {
                    _swipeDragProgress =
                        (_swipeDragProgress + details.delta.dx / maxSlide)
                            .clamp(0.0, 1.0);
                  });
                },
                onHorizontalDragEnd: (_) {
                  if (_swipeDragProgress > 0.45) {
                    setState(() => _swipeDragProgress = 0.0);
                    _goToPage(1);
                  } else {
                    setState(() => _swipeDragProgress = 0.0);
                  }
                },
                onTap: () => _goToPage(1),
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: AppTheme.primaryAccent, width: 1.5),
                  ),
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(width: 32),
                            Text(
                              'SWIPE INTO CAMERA',
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.double_arrow_rounded,
                                color: AppTheme.primaryAccent, size: 20),
                          ],
                        ),
                      ),
                      Transform.translate(
                        offset: Offset(_swipeDragProgress * maxSlide, 0),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                            color: AppTheme.primaryAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          const Center(
            child: Text(
              'You can also swipe left anywhere on this screen',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraPage() {
    if (_bodyPhotoFile != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PhotoStorageService.buildPhotoWidget(
                      _bodyPhotoFile!.path,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      top: 16,
                      left: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xCC10B981),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle,
                                color: Colors.white, size: 16),
                            SizedBox(width: 6),
                            Text(
                              'Body Photo Ready',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: AppTheme.borderSubtle),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      setState(() => _bodyPhotoFile = null);
                      _initCameraIfNeeded();
                    },
                    icon: const Icon(Icons.refresh_rounded,
                        color: AppTheme.textPrimary),
                    label: const Text(
                      'Retake Photo',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _goToPage(2),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Use Photo & Log Weight'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final controller = _cameraController;
    final hasLiveCamera =
        controller != null && controller.value.isInitialized && _cameraError == null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasLiveCamera)
                Center(child: CameraPreview(controller))
              else if (_isCameraInitializing)
                const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.primaryAccent,
                  ),
                )
              else
                _buildCameraFallbackView(),

              // Framing guide overlay
              if (hasLiveCamera)
                IgnorePointer(
                  child: Container(
                    margin: const EdgeInsets.symmetric(
                        horizontal: 36, vertical: 72),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.28),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),

              // Top Camera Controls
              Positioned(
                top: 14,
                left: 14,
                right: 14,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'REQUIRED BODY PHOTO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        if (hasLiveCamera && !kIsWeb)
                          _CameraCircleAction(
                            icon: _flashMode == FlashMode.torch
                                ? Icons.flash_on_rounded
                                : Icons.flash_off_rounded,
                            onTap: _toggleFlash,
                          ),
                        if (hasLiveCamera && _cameras.length > 1) ...[
                          const SizedBox(width: 8),
                          _CameraCircleAction(
                            icon: Icons.cameraswitch_rounded,
                            onTap: _flipCamera,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Bottom Shutter & Gallery Controls
              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _CameraCircleAction(
                      icon: Icons.photo_library_rounded,
                      size: 48,
                      onTap: () => _pickBodyPhoto(ImageSource.gallery),
                    ),
                    GestureDetector(
                      onTap: _captureFromLiveCamera,
                      child: Container(
                        width: 74,
                        height: 74,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                        child: Container(
                          margin: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: AppTheme.primaryAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                    _CameraCircleAction(
                      icon: Icons.arrow_forward_rounded,
                      size: 48,
                      onTap: () => _goToPage(2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraFallbackView() {
    return Container(
      color: AppTheme.surfaceCard,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.camera_front_rounded,
            size: 64,
            color: AppTheme.primaryAccent,
          ),
          const SizedBox(height: 16),
          const Text(
            'Capture Required Body Photo',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _cameraError ??
                'Launch device camera or choose your check-in photo.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => _pickBodyPhoto(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_rounded),
            label: const Text('Open Camera'),
          ),
        ],
      ),
    );
  }

  Widget _buildWeightReviewPage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        // Body Photo Summary Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _bodyPhotoFile != null
                  ? const Color(0x4410B981)
                  : const Color(0x44EF4444),
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: _bodyPhotoFile != null
                      ? PhotoStorageService.buildPhotoWidget(
                          _bodyPhotoFile!.path,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: AppTheme.surfaceCardElevated,
                          child: const Icon(
                            Icons.camera_alt_outlined,
                            color: AppTheme.textMuted,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _bodyPhotoFile != null
                          ? 'Body Photo Attached'
                          : 'Body Photo Missing (Required)',
                      style: TextStyle(
                        color: _bodyPhotoFile != null
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Swipe right or tap Retake to re-open the camera.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _goToPage(1),
                child: Text(
                  _bodyPhotoFile != null ? 'Retake' : 'Capture',
                  style: const TextStyle(
                    color: AppTheme.primaryAccent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Weight Entry & Scale Photo Extraction Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Current Body Weight',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Row(
                    children: ['kg', 'lbs'].map((unit) {
                      final selected = _weightUnit == unit;
                      return GestureDetector(
                        onTap: () => setState(() => _weightUnit = unit),
                        child: Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.primaryAccent
                                : AppTheme.surfaceCardElevated,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            unit.toUpperCase(),
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Manual / Editable Weight Field
              TextField(
                controller: _weightController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
                onChanged: (_) {
                  if (_ocrDetectedWeight != null &&
                      _weightSource == 'photo_ocr') {
                    setState(() => _weightSource = 'photo_ocr_edited');
                  }
                },
                decoration: InputDecoration(
                  hintText: _weightUnit == 'kg' ? '74.5' : '164.0',
                  hintStyle: const TextStyle(color: AppTheme.textMuted),
                  suffixText: _weightUnit,
                  suffixStyle: const TextStyle(
                    color: AppTheme.primaryAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                  filled: true,
                  fillColor: AppTheme.surfaceCardElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppTheme.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppTheme.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: AppTheme.primaryAccent, width: 1.5),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Extract Weight from Photo Actions
              const Text(
                'Or extract from scale photo (review/edit anytime):',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: AppTheme.borderHighlight),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isExtractingWeight
                          ? null
                          : () => _extractWeightFromPhoto(ImageSource.camera),
                      icon: const Icon(Icons.document_scanner_rounded,
                          color: AppTheme.primaryAccent, size: 18),
                      label: const Text(
                        'Scan Scale',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: AppTheme.borderSubtle),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isExtractingWeight
                          ? null
                          : () => _extractWeightFromPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined,
                          color: AppTheme.textSecondary, size: 18),
                      label: const Text(
                        'Scale Gallery',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_isExtractingWeight) ...[
                const SizedBox(height: 14),
                const Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primaryAccent,
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Reading weight from scale photo...',
                      style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ],

              if (_ocrMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceCardElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _ocrDetectedWeight != null
                          ? const Color(0x4410B981)
                          : AppTheme.borderSubtle,
                    ),
                  ),
                  child: Row(
                    children: [
                      if (_scalePhotoFile != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: PhotoStorageService.buildPhotoWidget(
                              _scalePhotoFile!.path,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          _ocrMessage!,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Optional Check-In Notes
        TextField(
          controller: _notesController,
          maxLines: 2,
          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            labelText: 'Weekly Notes (Optional)',
            labelStyle: const TextStyle(color: AppTheme.textMuted),
            hintText: 'Energy, strength PRs, soreness...',
            hintStyle: const TextStyle(color: AppTheme.textMuted),
            filled: true,
            fillColor: AppTheme.surfaceCard,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppTheme.borderSubtle),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppTheme.borderSubtle),
            ),
          ),
        ),

        const SizedBox(height: 24),

        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _submitCheckIn,
            icon: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_rounded),
            label: Text(
              _isSubmitting ? 'Saving Check-In...' : 'Complete Weekly Check-In',
            ),
          ),
        ),
      ],
    );
  }
}

class _StepPill extends StatelessWidget {
  final int currentStep;
  final int totalSteps;

  const _StepPill({required this.currentStep, required this.totalSteps});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Text(
        'Step $currentStep/$totalSteps',
        style: const TextStyle(
          color: AppTheme.primaryAccent,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _RequirementRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool completed;

  const _RequirementRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: completed
                ? const Color(0x2210B981)
                : AppTheme.accentSubtle,
            shape: BoxShape.circle,
          ),
          child: Icon(
            completed ? Icons.check_rounded : icon,
            color: completed ? const Color(0xFF10B981) : AppTheme.primaryAccent,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CameraCircleAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;

  const _CameraCircleAction({
    required this.icon,
    required this.onTap,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: Colors.black54,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.5),
      ),
    );
  }
}
