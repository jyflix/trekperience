import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/domain/domain.dart';

void main() {
  final pass = BoardingPass(
    code: 'TRK-7KQ2M',
    batchId: 'ba-ridge-20260115',
    trekId: 'ridge',
    start: DateTime(2026, 1, 15),
    heads: 3,
    leadName: 'अनन्या Deshmukh',
  );

  test('reads back what it wrote', () {
    final text = pass.encode();
    expect(text, startsWith('TREK1|TRK-7KQ2M|ba-ridge-20260115|ridge|20260115|3|'));
    final back = BoardingPass.tryParse('  $text\n')!;
    expect(back.code, pass.code);
    expect(back.batchId, pass.batchId);
    expect(back.trekId, pass.trekId);
    expect(back.start, pass.start);
    expect(back.heads, 3);
    expect(back.leadName, 'अनन्या Deshmukh');
  });

  test('keeps a separator in a name from breaking the format', () {
    final odd = BoardingPass(
      code: 'TRK-7KQ2M',
      batchId: 'ba',
      trekId: 'ridge',
      start: DateTime(2026, 1, 15),
      heads: 1,
      leadName: 'A|B',
    );
    expect(BoardingPass.tryParse(odd.encode())!.leadName, 'A B');
  });

  test('refuses a pass with any single character changed', () {
    final text = pass.encode();
    for (var i = 0; i < text.length; i++) {
      final other = text[i] == '9' ? '8' : '9';
      final changed = text.replaceRange(i, i + 1, other);
      expect(BoardingPass.tryParse(changed), isNull, reason: 'changed at $i: $changed');
    }
  });

  test('refuses codes that are not ours', () {
    for (final text in [
      '',
      '|',
      'https://example.in',
      'upi://pay?pa=someone@bank',
      'TREK1|TRK-7KQ2M',
      pass.encode().replaceFirst('TREK1', 'TREK2'),
    ]) {
      expect(BoardingPass.tryParse(text), isNull, reason: text);
    }
  });
}
