import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../widgets/app_widgets.dart';

/// QR scanner screen for scanning the owner's handover code.
///
/// Displays the camera viewfinder, detects QR codes, and returns the
/// scanned [String] code to the caller via [Navigator.pop].
///
/// Camera access is asked for on the way in, and every failure mode has a
/// readable state on screen rather than a black rectangle:
///   * permission permanently denied  -> "Open settings" button
///   * camera start failure           -> "Try again" + "Scan from gallery"
///   * manual fallback                -> return to 6-digit PIN entry
class QrScannerScreen extends StatefulWidget {
  /// Creates a [QrScannerScreen] with an optional [key].
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with WidgetsBindingObserver {
  /// Fixed colours for anything drawn over the live camera feed.
  static const _onCamera = Colors.white;

  MobileScannerController? _controller;
  int _scannerKey = 0;

  bool _isScanning = true;
  bool _torchOn = false;
  bool _checkingPermission = true;
  bool _hasPermission = false;
  bool _permissionDenied = false;
  bool _permanentlyDenied = false;
  bool _analyzingImage = false;
  String? _startError;

  MobileScannerController _createController() => MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
    autoStart: true,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestPermissionAndStart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed && _permissionDenied) {
      unawaited(_recheckPermissionOnResume());
      return;
    }
    final controller = _controller;
    if (controller == null || !_hasPermission) return;
    if (!controller.value.isInitialized) return;

    switch (state) {
      case AppLifecycleState.detached:
        return;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        unawaited(controller.stop());
      case AppLifecycleState.resumed:
        if (_isScanning && _startError == null) {
          unawaited(controller.start());
        }
    }
  }

  Future<void> _recheckPermissionOnResume() async {
    final status = await Permission.camera.status;
    if (!mounted) return;
    if (status.isGranted || status.isLimited) {
      await _requestPermissionAndStart();
    }
  }

  /// Asks for foreground camera access ("While using the app" / "Only this
  /// time") first, then mounts [MobileScanner] with `autoStart: true` so the
  /// platform camera view initializes without racing a manual start call.
  Future<void> _requestPermissionAndStart() async {
    setState(() {
      _checkingPermission = true;
      _hasPermission = false;
      _permissionDenied = false;
      _permanentlyDenied = false;
      _startError = null;
      _torchOn = false;
      _isScanning = true;
    });

    var status = await Permission.camera.status;
    if (!status.isGranted && !status.isLimited) {
      status = await Permission.camera.request();
    }
    if (!mounted) return;

    if (!status.isGranted && !status.isLimited) {
      await _controller?.dispose();
      _controller = null;
      setState(() {
        _checkingPermission = false;
        _hasPermission = false;
        _permissionDenied = true;
        _permanentlyDenied = status.isPermanentlyDenied;
      });
      return;
    }

    await _controller?.dispose();
    _controller = _createController();
    if (!mounted) return;

    setState(() {
      _checkingPermission = false;
      _hasPermission = true;
      _permanentlyDenied = false;
      _scannerKey++;
    });
  }

  String? _extractCode(BarcodeCapture? capture) {
    if (capture == null) return null;
    String? candidate;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw == null || raw.isEmpty) continue;
      final compact = raw.replaceAll(RegExp(r'\s+'), '');
      if (RegExp(r'^\d{6}$').hasMatch(compact)) {
        return compact;
      }
      final match = RegExp(r'\b(\d{6})\b').firstMatch(raw);
      if (match != null) {
        return match.group(1);
      }
      candidate ??= compact;
    }
    return (candidate == null || candidate.isEmpty) ? null : candidate;
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_isScanning || !mounted) return;
    final candidate = _extractCode(capture);
    if (candidate == null) return;

    // Stop before popping so the caller cannot be handed the same code twice.
    setState(() => _isScanning = false);
    _controller?.stop();
    Navigator.pop(context, candidate);
  }

  Future<void> _scanFromGallery() async {
    if (_analyzingImage) return;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    setState(() => _analyzingImage = true);
    final tempController = _controller == null ? _createController() : null;
    try {
      final controller = _controller ?? tempController!;
      final capture = await controller.analyzeImage(picked.path);
      if (!mounted) return;
      final code = _extractCode(capture);
      if (code != null) {
        setState(() => _isScanning = false);
        await _controller?.stop();
        if (mounted) Navigator.pop(context, code);
        return;
      }
      showSnack(
        context,
        'No handover QR code found in that image.',
        isError: true,
      );
    } catch (e) {
      if (mounted) {
        showSnack(context, 'Could not read QR from image: $e', isError: true);
      }
    } finally {
      await tempController?.dispose();
      if (mounted) setState(() => _analyzingImage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        centerTitle: true,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        actions: [
          IconButton(
            icon: Icon(
              Icons.photo_library_outlined,
              color: scheme.onPrimary,
            ),
            onPressed: _analyzingImage ? null : _scanFromGallery,
            tooltip: 'Scan QR from gallery',
          ),
          if (_hasPermission && _controller != null)
            IconButton(
              icon: Icon(
                _torchOn ? Icons.flash_on : Icons.flash_off,
                color: scheme.onPrimary,
              ),
              onPressed: () async {
                try {
                  await _controller!.toggleTorch();
                  if (mounted) setState(() => _torchOn = !_torchOn);
                } catch (_) {
                  // Ignore torch errors on devices without flash.
                }
              },
              tooltip: 'Toggle flash',
            ),
        ],
      ),
      body: _checkingPermission
          ? bodyBody()
          : _permissionDenied
          ? _permissionDeniedBody()
          : (_startError != null || _controller == null)
          ? _errorBody()
          : MobileScanner(
              key: ValueKey(_scannerKey),
              controller: _controller!,
              overlayBuilder: (context, constraints) => _scanOverlay(),
              placeholderBuilder: (context, constraints) => bodyBody(),
              errorBuilder: (context, error, stackTrace) {
                final details = error.errorDetails?.message;
                final msg = error.errorCode ==
                        MobileScannerErrorCode.permissionDenied
                    ? 'Camera permission is required to scan the QR code.'
                    : (details != null && details.trim().isNotEmpty
                          ? 'The camera could not be opened ($details).'
                          : 'The camera could not be opened on this device.');
                return _errorBody(msg);
              },
              onDetect: _onDetect,
            ),
    );
  }

  /// Dark body shown until the first frame of the camera arrives.
  Widget bodyBody() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.scrim,
      child: Center(
        child: SizedBox(
          height: 36,
          width: 36,
          child: CircularProgressIndicator(strokeWidth: 3, color: _onCamera),
        ),
      ),
    );
  }

  /// The framing box + hint text drawn over the camera preview.
  Widget _scanOverlay() {
    final scheme = Theme.of(context).colorScheme;
    const boxSize = 240.0;
    const radius = 22.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _ScannerCutoutPainter(
            scrimColor: scheme.scrim.withValues(alpha: 0.52),
            boxSize: boxSize,
            borderRadius: radius,
          ),
        ),
        Center(
          child: Container(
            width: boxSize,
            height: boxSize,
            decoration: BoxDecoration(
              border: Border.all(color: _onCamera, width: 3),
              borderRadius: BorderRadius.circular(radius),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 40),
              child: Text(
                'Point the camera at the owner\u2019s QR code.\n'
                'It fills the code in for you automatically.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _onCamera,
                  fontSize: 15,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _permissionDeniedBody() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: EmptyState(
        icon: Icons.no_photography_outlined,
        title: 'Camera access needed',
        message:
            'BorrowCircle only needs camera access while scanning the '
            'owner\u2019s handover QR code (choose "While using the app" or '
            '"Only this time").',
        action: Column(
          children: [
            SizedBox(
              width: 240,
              child: PrimaryButton(
                text: _permanentlyDenied
                    ? 'Open settings'
                    : 'Allow camera access',
                icon: _permanentlyDenied
                    ? Icons.settings
                    : Icons.camera_alt_outlined,
                onPressed: _permanentlyDenied
                    ? () => openAppSettings()
                    : _requestPermissionAndStart,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 240,
              child: OutlinedButton(
                onPressed: _permanentlyDenied
                    ? _requestPermissionAndStart
                    : () => openAppSettings(),
                child: Text(
                  _permanentlyDenied ? 'Try again' : 'Open settings',
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 240,
              child: OutlinedButton.icon(
                onPressed: _analyzingImage ? null : _scanFromGallery,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Scan QR from gallery'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Enter the code by hand instead'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorBody([String? message]) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: EmptyState(
        icon: Icons.videocam_off_outlined,
        title: 'Scanner unavailable',
        message:
            message ??
            _startError ??
            'The camera could not be opened on this device.',
        action: Column(
          children: [
            SizedBox(
              width: 240,
              child: PrimaryButton(
                text: 'Try again',
                icon: Icons.refresh,
                onPressed: _requestPermissionAndStart,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 240,
              child: OutlinedButton.icon(
                onPressed: _analyzingImage ? null : _scanFromGallery,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  _analyzingImage ? 'Reading image...' : 'Scan QR from gallery',
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Enter 6-digit code instead'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerCutoutPainter extends CustomPainter {
  const _ScannerCutoutPainter({
    required this.scrimColor,
    required this.boxSize,
    required this.borderRadius,
  });

  final Color scrimColor;
  final double boxSize;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final holeRect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: boxSize,
      height: boxSize,
    );
    final hole = Path()
      ..addRRect(RRect.fromRectAndRadius(holeRect, Radius.circular(borderRadius)));
    final overlay = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(overlay, Paint()..color = scrimColor);
  }

  @override
  bool shouldRepaint(covariant _ScannerCutoutPainter oldDelegate) =>
      oldDelegate.scrimColor != scrimColor ||
      oldDelegate.boxSize != boxSize ||
      oldDelegate.borderRadius != borderRadius;
}
