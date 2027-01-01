import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Why there is no picture.
enum CameraTrouble {
  /// The person said no to the camera.
  refused,

  /// This device has none that can read codes.
  missing,

  /// It is there and does not start. Another app may be holding it.
  failed,
}

/// How the camera is doing.
@immutable
class CameraState {
  const CameraState({this.trouble, this.torch});

  final CameraTrouble? trouble;

  /// Whether the torch is on. Null when there is none to switch.
  final bool? torch;
}

/// A camera that reads QR codes. The phone's own, or a pretend one in tests.
abstract interface class PassCamera {
  ValueListenable<CameraState> get state;

  /// The live picture. It calls [onCode] with every code it sees inside [window],
  /// and goes on calling while the code stays in view.
  Widget view({required Rect window, required ValueChanged<String> onCode});

  Future<void> start();

  /// Goes on after [stop]. Whoever said no is not asked again: it only looks
  /// whether they have allowed it in the settings since.
  Future<void> resume();
  Future<void> stop();
  Future<void> switchTorch();
  void dispose();
}

/// Makes the camera for a scan screen, which has to dispose of it.
final passCameraProvider = Provider<PassCamera Function()>((ref) => PhoneCamera.new);

class PhoneCamera implements PassCamera {
  PhoneCamera() {
    _scanner.addListener(_follow);
  }

  final _scanner = MobileScannerController(autoStart: false, formats: const [BarcodeFormat.qrCode]);

  @override
  final ValueNotifier<CameraState> state = ValueNotifier(const CameraState());

  /// People leave while it is still starting.
  bool _isClosed = false;

  void _report(CameraTrouble trouble) {
    if (!_isClosed) state.value = CameraState(trouble: trouble);
  }

  void _follow() {
    final now = _scanner.value;
    state.value = CameraState(
      trouble: switch (now.error?.errorCode) {
        null => null,
        MobileScannerErrorCode.permissionDenied => CameraTrouble.refused,
        MobileScannerErrorCode.unsupported => CameraTrouble.missing,
        _ => CameraTrouble.failed,
      },
      torch: switch (now.torchState) {
        TorchState.on => true,
        TorchState.off || TorchState.auto => now.isRunning ? false : null,
        TorchState.unavailable => null,
      },
    );
  }

  @override
  Widget view({required Rect window, required ValueChanged<String> onCode}) => MobileScanner(
    controller: _scanner,
    scanWindow: window,
    // A redraw by a pixel is no reason to set the camera up again.
    scanWindowUpdateThreshold: 8,
    onDetect: (capture) {
      for (final code in capture.barcodes) {
        if (code.rawValue case final raw?) return onCode(raw);
      }
    },
    onDetectError: (_, _) {},
    errorBuilder: (_, _) => const ColoredBox(color: Color(0xFF0B151B)),
  );

  @override
  Future<void> start() async {
    if (!await _hasPlugin()) return _report(CameraTrouble.missing);
    try {
      await _scanner.start();
    } on MobileScannerException catch (error) {
      // Closed or opened again while it was still starting: nothing is wrong.
      if (error.errorCode
          case MobileScannerErrorCode.controllerDisposed ||
              MobileScannerErrorCode.controllerInitializing) {
        return;
      }
      _report(CameraTrouble.failed);
    } on PlatformException {
      _report(CameraTrouble.failed);
    }
  }

  @override
  Future<void> resume() async {
    if (state.value.trouble == CameraTrouble.refused && !await _isAllowed()) return;
    return start();
  }

  @override
  Future<void> stop() => _scanner.stop();

  @override
  Future<void> switchTorch() => _scanner.toggleTorch();

  @override
  void dispose() {
    _isClosed = true;
    _scanner
      ..removeListener(_follow)
      ..dispose();
    state.dispose();
  }

  static const _channel = MethodChannel('dev.steenbakker.mobile_scanner/scanner/method');

  /// Whether the camera may be used. Only looks, and never asks.
  static Future<bool> _isAllowed() async {
    // A browser asks by itself, and remembers what was said.
    if (kIsWeb) return true;
    try {
      return await _channel.invokeMethod<int>('state') ==
          MobileScannerAuthorizationState.authorized.rawValue;
    } on PlatformException {
      return false;
    }
  }

  /// Whether there is a scanner behind the plugin at all. Starting it on a
  /// device without one raises an error nobody can act on.
  static Future<bool> _hasPlugin() async {
    if (kIsWeb) return true;
    try {
      await _channel.invokeMethod<int>('state');
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return true;
    }
  }
}
