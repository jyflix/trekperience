import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/controls.dart';
import '../../core/util/format.dart';

/// The ten digits of an Indian mobile number in whatever was typed or pasted.
String tenDigits(String typed) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
  if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
  return digits.length > 10 ? digits.substring(0, 10) : digits;
}

/// "98765 43210", the way people read a number out.
String inFives(String typed) {
  final digits = tenDigits(typed);
  return digits.length <= 5 ? digits : '${digits.substring(0, 5)} ${digits.substring(5)}';
}

/// What is wrong with [typed] as a mobile number, or null when nothing is.
String? mobileFault(String typed) {
  final digits = tenDigits(typed);
  if (digits.isEmpty) return 'Enter a 10-digit mobile number.';
  if (!'6789'.contains(digits[0])) return 'Indian mobile numbers start with 6, 7, 8 or 9.';
  if (digits.length < 10) {
    return 'That is ${Format.plural(digits.length, 'digit')}. A mobile number has 10.';
  }
  return null;
}

/// An [Entry] that groups a mobile number while it is typed.
class MobileEntry extends StatelessWidget {
  const MobileEntry({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.error,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) => Entry(
    label: label,
    controller: controller,
    onChanged: onChanged,
    error: error,
    prefix: '+91',
    hint: '98765 43210',
    keyboard: TextInputType.phone,
    action: TextInputAction.done,
    formatters: const [_InFives()],
  );
}

class _InFives extends TextInputFormatter {
  const _InFives();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    final text = inFives(now.text);
    final caret = now.selection.extentOffset;
    // Count digits rather than characters, so that the caret survives the gap.
    final after = caret < 0 ? 0 : now.text.substring(caret).replaceAll(RegExp(r'\D'), '').length;
    final before = (tenDigits(now.text).length - after).clamp(0, 10);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: before > 5 ? before + 1 : before),
    );
  }
}
