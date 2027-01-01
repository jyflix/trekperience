import 'dart:convert';

import '../json.dart';
import 'batch.dart';
import 'booking.dart';

/// What the QR on a trekker's phone says.
///
/// Trailheads have no signal, so the leader's phone must be able to read a
/// pass without asking a server. The checksum catches damaged codes and casual
/// edits; it is not a signature, and the roster stays the authority on who is
/// coming.
class BoardingPass {
  const BoardingPass({
    required this.code,
    required this.batchId,
    required this.trekId,
    required this.start,
    required this.heads,
    required this.leadName,
  });

  factory BoardingPass.of(Booking booking, Batch batch) => BoardingPass(
    code: booking.code,
    batchId: booking.batchId,
    trekId: booking.trekId,
    start: batch.start,
    heads: booking.heads,
    leadName: booking.leadName,
  );

  /// Reads a scanned payload. Null when it is not one of ours, is damaged or
  /// has been edited.
  static BoardingPass? tryParse(String raw) {
    final text = raw.trim();
    final cut = text.lastIndexOf('|');
    if (cut < 0) return null;
    final body = text.substring(0, cut);
    if (text.substring(cut + 1) != _checksum(body)) return null;

    final parts = body.split('|');
    if (parts.length != 7 || parts.first != _format) return null;
    final start = _parseDay(parts[4]);
    final heads = int.tryParse(parts[5]);
    if (start == null || heads == null || heads < 1) return null;
    return BoardingPass(
      code: parts[1],
      batchId: parts[2],
      trekId: parts[3],
      start: start,
      heads: heads,
      leadName: parts[6],
    );
  }

  static const _format = 'TREK1';
  static const _salt = 'trekperience.boarding';

  final String code;
  final String batchId;
  final String trekId;
  final DateTime start;
  final int heads;
  final String leadName;

  String encode() {
    final body = [
      _format,
      code,
      batchId,
      trekId,
      writeDate(start).replaceAll('-', ''),
      '$heads',
      leadName,
    ].map(_plain).join('|');
    return '$body|${_checksum(body)}';
  }

  /// The separator must not appear inside a field.
  static String _plain(String field) => field.replaceAll('|', ' ').trim();

  static DateTime? _parseDay(String text) {
    if (!RegExp(r'^\d{8}$').hasMatch(text)) return null;
    final year = int.parse(text.substring(0, 4));
    final month = int.parse(text.substring(4, 6));
    final day = int.parse(text.substring(6));
    final date = DateTime(year, month, day);
    // DateTime rolls 31 February over into March; a real pass never needs it.
    return date.month == month && date.day == day ? date : null;
  }

  /// 32-bit FNV-1a. The multiplication is split so that it stays exact where
  /// integers are doubles.
  static String _checksum(String body) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode('$body$_salt')) {
      hash ^= byte;
      hash = (hash * 0x193 + ((hash & 0xff) << 24)) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
