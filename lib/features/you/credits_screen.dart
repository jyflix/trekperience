import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/outside.dart';
import '../../core/motion/ascend.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/trail_mark.dart';
import '../../core/util/format.dart';
import '../../data/catalog/helplines_data.dart';
import '../../data/catalog/rules_data.dart';
import '../../data/catalog/treks_data.dart';
import 'credits_mark.dart';
import 'credits_sources.dart';
import 'licence_texts.dart';

/// What in this app is true, what is made up, and whose work it stands on.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) => TrailPage(
    title: 'About and credits',
    children: Ascend.all(const [CreditsMark(), _Facts(), _MadeUp(), _MadeWith(), _Licences()]),
  );
}

/// A paragraph under a heading.
class _Say extends StatelessWidget {
  const _Say(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: Type.body.soft(context)),
  );
}

class _Facts extends ConsumerWidget {
  const _Facts();

  static final int _pages = {for (final trek in catalogTreks) ...trek.sources}.length;

  /// The oldest check of them all.
  static final DateTime _checked = [
    for (final trek in catalogTreks) DateTime.parse(trek.checkedOn),
    DateTime.parse(helplinesCheckedOn),
    DateTime.parse(rulesCheckedOn),
  ].reduce((a, b) => a.isBefore(b) ? a : b);

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionTitle('What is real'),
      Wrap(
        spacing: 34,
        runSpacing: 16,
        children: [
          Figure(value: '${catalogTreks.length}', label: 'treks', size: 38),
          Figure(value: Format.count(_pages), label: 'pages behind them', size: 38),
          Figure(value: Format.date(_checked), label: 'last checked', size: 38),
        ],
      ),
      const SizedBox(height: 18),
      const _Say(
        'Heights, routes, permits, rules and helplines come from public pages. '
        'Where they disagree, one was chosen.',
      ),
      Text(
        'They can still be wrong, or out of date by now. Ask the forest office and your leader '
        'before you go. The routes drawn here are sketches, never something to navigate by.',
        style: Type.bodyStrong.ink(context),
      ),
      const SizedBox(height: 16),
      QuietButton(
        label: 'See the pages',
        icon: Icons.link_rounded,
        onPressed: () => showSources(context),
      ),
    ],
  );
}

class _MadeUp extends StatelessWidget {
  const _MadeUp();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionTitle('What is made up'),
      _Say(
        'This is a demo without a server. The people and trekking companies in it are samples, '
        'and so are their trips, posts and emergencies. Their phone numbers do not ring.',
      ),
      _Say(
        'The first trail reports, reviews, star ratings and notices are samples too, and marked '
        'as such. None of them says what a trail is like today.',
      ),
      _Say(
        'Sign-in codes and payments are pretend. No money moves. An SOS reaches nobody outside '
        'this phone, so in a real emergency call 112.',
      ),
    ],
  );
}

class _MadeWith extends StatelessWidget {
  const _MadeWith();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle('Made with'),
      RowGroup(
        children: [
          _Thanks(
            'Anek',
            'The letters, Latin and Devanagari, by Ek Type in Mumbai. SIL Open Font License 1.1.',
            url: 'https://github.com/EkType/Anek',
          ),
          _Thanks('Open-Meteo.com', 'The forecasts. CC BY 4.0.', url: 'https://open-meteo.com'),
          _Thanks(
            'Map of India',
            '© Victor Cazanave, from @svg-maps/india, simplified here. CC BY 4.0.',
          ),
          _Thanks(
            'd3-celestial',
            'The stars and the Milky Way. © 2015 Olaf Frohn. BSD 3-Clause.',
            url: 'https://github.com/ofrohn/d3-celestial',
          ),
          _Thanks(
            'OpenStreetMap',
            'Some positions and distances were checked against it. © OpenStreetMap contributors.',
            url: 'https://www.openstreetmap.org',
          ),
          _Thanks(
            'Earth Gravitational Model 1996',
            'Turns what satellites measure into a height above the sea. By NASA and NIMA, '
                'public domain.',
          ),
          _Thanks('Material Icons', 'The small signs, by Google. Apache License 2.0.'),
        ],
      ),
    ],
  );
}

class _Thanks extends StatelessWidget {
  const _Thanks(this.name, this.what, {this.url});

  final String name;
  final String what;
  final String? url;

  @override
  Widget build(BuildContext context) => TrailRow(
    title: name,
    detail: what,
    trailing: url == null
        ? null
        : Icon(Icons.open_in_new_rounded, size: 20, color: context.palette.inkFaint),
    onTap: url == null ? null : () => Outside.web(context, url!),
  );
}

class _Licences extends StatelessWidget {
  const _Licences();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Say('Built with Flutter and the work of many others.'),
        QuietButton(
          label: 'Read all licences',
          icon: Icons.article_outlined,
          onPressed: () {
            BorrowedLicences.add();
            showLicensePage(
              context: context,
              applicationName: 'Trekperience',
              applicationIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: TrailMark(height: 84),
              ),
            );
          },
        ),
      ],
    ),
  );
}
