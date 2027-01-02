import 'package:material_ui/material_ui.dart';
import 'package:trekperience/features/leader/pass_camera.dart';

/// A camera that sees what it is told to, or one that the app may not use.
class TestCamera implements PassCamera {
  TestCamera([CameraTrouble? trouble])
    : state = ValueNotifier(CameraState(trouble: trouble, torch: trouble == null ? false : null));

  @override
  final ValueNotifier<CameraState> state;
  ValueChanged<String>? _onCode;

  void sees(String code) => _onCode!(code);

  @override
  Widget view({required Rect window, required ValueChanged<String> onCode}) {
    _onCode = onCode;
    return const SizedBox.expand();
  }

  @override
  Future<void> start() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> switchTorch() async {}
  @override
  void dispose() => state.dispose();
}
