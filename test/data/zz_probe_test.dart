import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:trekperience/data/seed/people.dart';
import 'package:trekperience/data/seed/seeder.dart';
import 'package:trekperience/domain/domain.dart';

List<Trek> realCatalog() {
  final dir = Directory('/tmp/claude-0/s/861002413771/scratchpad/research');
  final treks = <Trek>[];
  for (final file in dir.listSync().whereType<File>()) {
    final name = file.uri.pathSegments.last;
    if (!name.endsWith('.json') || name.startsWith('_')) continue;
    final j = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    String camel(Object? s) =>
        (s! as String).replaceAllMapped(RegExp('-(.)'), (m) => m[1]!.toUpperCase());
    j['region'] = camel(j['region']);
    j['access'] = camel(j['access']);
    if (const {'kashmir-great-lakes', 'tarsar-marsar', 'chadar'}.contains(j['id']))
      j['access'] = 'closed';
    j['status'] = 'live';
    treks.add(Trek.fromJson(j));
  }
  return treks..sort((a, b) => a.id.compareTo(b.id));
}

void main() {
  for (final now in [DateTime(2027, 1, 1, 10, 30), DateTime(2027, 7, 15, 14, 20)]) {
    test('text ${now.month}', () {
      final watch = Stopwatch()..start();
      final w = seedWorld(now, catalog: realCatalog());
      print('--- $now, built in ${watch.elapsedMilliseconds} ms');
      final who = {for (final u in w.users) u.id: u.name};
      for (final p in w.posts)
        print(
          'POST ${p.at.toString().substring(5, 16)} ${p.kind.name} ${who[p.authorId]} [${p.trekId}] hidden=${p.hidden} rep=${p.reports.length} sh=${p.shabashCount} ${p.text} ${p.buddy?.toJson() ?? ''} || ${p.comments.map((c) => '${c.at.toString().substring(5, 16)} ${who[c.authorId]}: ${c.text}').join(' / ')}',
        );
      for (final n in w.notices)
        print(
          'NOTE ${n.at.toString().substring(0, 16)} to=${n.userId ?? n.roles?.map((r) => r.name).join(',')} ${n.kind.name} | ${n.title} | ${n.body} | ${n.route} | read=${n.readBy.length}',
        );
      for (final r in w.trailReports)
        print(
          'REPORT ${r.at.toString().substring(5, 16)} ${who[r.authorId]} [${r.trekId}] ${r.condition.name} v=${r.verified} +${r.confirmedBy.length} ${r.text}',
        );
      for (final i in w.incidents)
        print(
          'INC ${i.createdAt} ${i.kind.name} ${i.severity.name} ${i.status.name} ${i.reporterName} [${i.trekId}] b=${i.batchId} ${i.altitudeM}m :: ${i.events.map((e) => '${e.at.toString().substring(11, 16)} ${e.byName}(${e.byRole.name}) ${e.text} <${e.status?.name}>').join(' / ')}',
        );
      for (final m in w.messages)
        print(
          'ROOM ${m.at.toString().substring(5, 16)} [${m.batchId}] ${who[m.authorId]}${m.pinned ? ' (pinned)' : ''}: ${m.text}',
        );
      for (final a in w.audit)
        print('AUDIT ${a.at.toString().substring(5, 16)} ${a.actorName}: ${a.text}');
      for (final a in w.approvals)
        print(
          'APPR ${a.submittedAt.toString().substring(5, 16)} ${a.kind.name} ${who[a.userId]} ${a.decision.name} ${a.company} ${a.trekId} ${a.note} ${a.documents} ${a.reason}',
        );
      for (final h in w.health)
        print(
          'HEALTH ${h.at.toString().substring(5, 16)} ${h.participantName} spo2=${h.spo2} p=${h.pulse} ll=${h.score?.total} ${h.altitudeM}m attention=${h.needsAttention} ${h.note}',
        );
      for (final l in w.logs)
        print(
          'LOG ${l.startedAt.toString().substring(0, 16)} ${who[l.userId]} [${l.trekId}] ${l.distanceKm}km +${l.ascentM} max=${l.maxAltitudeM} ${l.duration.inMinutes}min live=${l.viaLive} fin=${l.finished} trace=${l.trace.length} ${l.spotted} ${l.notes}',
        );
      for (final e in w.expenses)
        print(
          'EXP ${e.at.toString().substring(5, 16)} ${e.groupId} ${e.title} ${e.amountInr} by ${e.paidBy} among ${e.among}',
        );
      print(
        'SAVED ${w.saved} PACK ${w.packing.map((k, v) => MapEntry(k, v.toJson()))} TRAIN ${w.training} LESSONS ${w.lessons}',
      );
      print('ANN ${w.announcements.map((a) => a.toJson())}');
      for (final r in w.reviews.take(14))
        print(
          'REVIEW ${r.at.toString().substring(0, 16)} ${who[r.authorId]} [${r.trekId}] ${r.rating} ${r.text}',
        );
    });
  }
}
