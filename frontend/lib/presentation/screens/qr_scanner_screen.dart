import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../widgets/app_widgets.dart';

/// QR scanner screen for scanning the borrower's handover code.
///
/// Displays the camera viewfinder, detects QR codes, and returns the
/// scanned [String] code to the caller via [Navigator.pop].
///
/// Camera access is asked for on the way in, and every failure mode has a
/// readable state on screen rather than a black rectangle:
///   * permission permanently denied  -> "Open settings" button
///   * no camera on the device         -> explanation, no dead end
///   * scanner start failure           -> "Try again" retry
class QrScannerScreen extends StatefulWidget {
  /// Creates a [QrScannerScreen] with an optional [key].
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  /// Fixed colours for anything drawn over the live camera feed.
  ///
  /// The preview and the scrim above it are dark in BOTH app themes, so the
  /// framing box and its hint text must stay light in both as well — following
  /// `colorScheme.onSurface` here would put dark text on a dimmed camera.
  /// These are the same values the theme uses for its own "on scrim" layers.
  static const _onCamera = Colors.white;

  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
    autoStart: false,
  );

  bool _isScanning = true;
  bool _torchOn = false;
  bool _permissionDenied = false;
  String? _startError;

  @override
  void initState() {
    super.initState();
    _requestPermissionAndStart();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Asks for the camera, then starts the scanner.
  ///
  /// `permanentlyDenied` (Android "Don't allow again" / iOS "Don't Allow")
  /// has no route back to the app, so the screen offers the settings shortcut.
  Future<void> _requestPermissionAndStart() async {
    setState(() {
      _permissionDenied = false;
      _startError = null;
    });

    var status = await Permission.camera.status;
    if (!status.isGranted) {
      status = await Permission.camera.request();
    }
    if (!mounted) return;

    if (status.isPermanentlyDenied) {
      setState(() => _permissionDenied = true);
      return;
    }
    if (!status.isGranted) {
      setState(() => _permissionDenied = true);
      return;
    }

    await _startScanner();
  }

  Future<void> _startScanner() async {
    setState(() {
      _isScanning = true;
      _startError = null;
    });
    try {
      await _controller.start();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _startError = 'Could not start the camera: $e';
      });
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_isScanning || !mounted) return;
    final code = capture.barcodes.firstOrNull?.rawValue?.trim();
    if (code == null || code.isEmpty) return;

    // Stop before popping so the caller cannot be handed the same code twice.
    setState(() => _isScanning = false);
    _controller.stop();
    Navigator.pop(context, code);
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
        // the bar is brand teal, so the status bar icons must be light
        systemOverlayStyle: SystemUiOverlayStyle.light,
        actions: [
          IconButton(
            icon: Icon(
              _torchOn ? Icons.flash_on : Icons.flash_off,
              color: scheme.onPrimary,
            ),
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _torchOn = !_torchOn);
            },
            tooltip: 'Toggle flash',
          ),
        ],
      ),
      body: _permissionDenied
          ? _permissionDeniedBody()
          : (_startError != null)
          ? _errorBody()
          : MobileScanner(
              controller: _controller,
              // A scan overlay makes it obvious where to point the camera and
              // keeps the preview from filling the whole screen.
              overlayBuilder: (context, constraints) => _scanOverlay(),
              placeholderBuilder: (context, constraints) => bodyBody(),
              errorBuilder: (context, error, stackTrace) =>
                  _errorBody('The camera could not be opened.'),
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
    return ColoredBox(
      // scrim is the "dim everything behind" slot of the scheme
      color: scheme.scrim.withValues(alpha: 0.45),
      child: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: _onCamera, width: 3),
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            const SizedBox(height: 24),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Point the camera at the borrower\u2019s QR code.\n'
                'It fills the code in for you automatically.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _onCamera,
                  fontSize: 15,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _permissionDeniedBody() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: EmptyState(
        icon: Icons.no_photography_outlined,
        title: 'Camera access needed',
        message:
            'BorrowCircle uses the camera only to read the borrower\u2019s '
            'handover QR code. Turn the camera on in Settings and come back.',
        action: Column(
          children: [
            SizedBox(
              width: 220,
              child: PrimaryButton(
                text: 'Open settings',
                icon: Icons.settings,
                onPressed: () => openAppSettings(),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 220,
              child: OutlinedButton(
                onPressed: _requestPermissionAndStart,
                child: const Text('Try again'),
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
              width: 220,
              child: PrimaryButton(
                text: 'Try again',
                icon: Icons.refresh,
                onPressed: _startScanner,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
