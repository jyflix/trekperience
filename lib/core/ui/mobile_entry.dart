import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../util/format.dart';
import 'controls.dart';

/// The ten digits in whatever was typed, pasted or filled in by the phone.
String mobileDigits(String typed) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
  if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
  return digits.length > 10 ? digits.substring(0, 10) : digits;
}

/// "98765 43210", the way people read a number out.
String groupMobile(String digits) =>
    digits.length <= 5 ? digits : '${digits.substring(0, 5)} ${digits.substring(5)}';

/// What is wrong with [digits] as an Indian mobile number, or null when it is
/// one. While someone is still [typing], a number that is only too short is
/// not wrong yet.
String? mobileProblem(String digits, {bool typing = false}) {
  if (digits.isNotEmpty && !'6789'.contains(digits[0])) {
    return 'Indian mobile numbers start with 6, 7, 8 or 9.';
  }
  if (typing || digits.length == 10) return null;
  return digits.isEmpty
      ? 'Enter a 10-digit mobile number.'
      : 'That is ${Format.plural(digits.length, 'digit')}. A mobile number has 10.';
}

/// An [Entry] for an Indian mobile number. It groups the digits while they are
/// typed, and understands a number that is pasted with its country code.
class MobileEntry extends StatelessWidget {
  const MobileEntry({
    required this.label,
    required this.controller,
    this.onChanged,
    this.onSubmitted,
    this.error,
    this.help,
    this.focusNode,
    this.autofocus = false,
    this.isMine = false,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? error;
  final String? help;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Whether it asks for the number of this phone, which the phone can fill in.
  final bool isMine;

  @override
  Widget build(BuildContext context) => Entry(
    label: label,
    controller: controller,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    error: error,
    help: help,
    focusNode: focusNode,
    autofocus: autofocus,
    prefix: '+91',
    hint: '98765 43210',
    keyboard: TextInputType.phone,
    autofill: isMine ? const [AutofillHints.telephoneNumberNational] : null,
    action: TextInputAction.done,
    formatters: const [MobileFormatter()],
  );
}

/// Groups the number while it is typed and keeps the caret where it was.
class MobileFormatter extends TextInputFormatter {
  const MobileFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    final digits = mobileDigits(now.text);
    final text = groupMobile(digits);
    final caret = now.selection.extentOffset;
    final typed = now.text.replaceAll(RegExp(r'\D'), '');
    // A pasted number lost its country code, so count from the end instead.
    final before = caret < 0 || !typed.startsWith(digits)
        ? digits.length
        : mobileDigits(now.text.substring(0, caret)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: before > 5 ? before + 1 : before),
    );
  }
}
