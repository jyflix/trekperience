import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../common/account_switcher.dart';
import '../../common/attempt.dart';
import '../../core/motion/fade.dart';
import '../../core/motion/glide.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/space.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/type.dart';
import '../../core/ui/controls.dart';
import '../../core/ui/layout.dart';
import '../../core/ui/mobile_entry.dart';
import '../../data/store/guard.dart';
import '../../data/store/session.dart';
import '../../data/store/settings.dart';
import '../../data/store/users.dart';
import '../../domain/domain.dart';
import 'code_boxes.dart';
import 'my_stone.dart';
import 'people_road.dart';
import 'sign_in_header.dart';

/// Two honest ways in: as one of the sample people, or with your own number.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  /// There is no server to send a code, so the screen says what it is.
  static const demoCode = '2580';

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

enum _Stage { choose, number, code, name }

/// Lets the old words leave before the new ones come.
const _afterwards = Interval(.28, 1, curve: Motion.ascend);

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _scroll = ScrollController();
  final _questionKey = GlobalKey();
  final _number = TextEditingController();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _numberFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _nameFocus = FocusNode();
  final _cityFocus = FocusNode();
  _Stage _stage = _Stage.choose;
  String? _wrong;

  String get _digits => mobileDigits(_number.text);

  @override
  void dispose() {
    for (final controller in [_number, _name, _city]) {
      controller.dispose();
    }
    for (final focus in [_numberFocus, _codeFocus, _nameFocus, _cityFocus]) {
      focus.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _go(_Stage next) {
    if (next == _Stage.choose) FocusManager.instance.primaryFocus?.unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _stage = next;
      _wrong = null;
    });
    // Handed over by hand: while the last field fades out it still has the
    // focus, and a field that is only set to autofocus would not take it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (next) {
        case _Stage.number:
          _numberFocus.requestFocus();
        case _Stage.code:
          _codeFocus.requestFocus();
        case _Stage.name:
          _nameFocus.requestFocus();
        default:
      }
    });
  }

  void _back() => _go(_stage == _Stage.number ? _Stage.choose : _Stage.number);

  void _refuse(String reason) {
    Haptics.strike();
    setState(() => _wrong = reason);
    // With a keyboard open or large text the reason may be below the fold.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final question = _questionKey.currentContext;
      if (question == null) return;
      glideIntoView(
        question,
        duration: Motion.base,
        curve: Motion.ascend,
        policy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  AppUser? get _owner {
    for (final user in ref.read(usersProvider)) {
      if (normalisePhone(user.phone) == normalisePhone(_digits)) return user;
    }
    return null;
  }

  void _askForCode() {
    final problem = mobileProblem(_digits) ?? _closedDoor();
    if (problem != null) return _refuse(problem);
    _go(_Stage.code);
  }

  /// The store's own reason when it is not taking new people. Better to hear it
  /// now than after filling everything in.
  String? _closedDoor() {
    if (_owner != null || ref.read(flagsProvider).newSignups) return null;
    try {
      ref.read(sessionProvider.notifier).signInWithPhone(_digits);
    } on StoreRefusal catch (refusal) {
      return refusal.message;
    }
    return null;
  }

  Future<void> _codeWasRight() async {
    final owner = _owner;
    if (owner == null) return _go(_Stage.name);
    if (!await _mayEnter(owner)) return _go(_Stage.number);
    if (mounted) switchAccount(context, ref, owner.id);
  }

  void _start() {
    final name = _name.text.trim();
    if (name.isEmpty) return _refuse('We need something to call you.');
    final session = ref.read(sessionProvider.notifier);
    if (attempt(context, () => session.signInWithPhone(_digits, name, _city.text)) == null) return;
    Haptics.land();
    context.go(Routes.home);
  }

  /// A paused account still opens, because help must stay within reach, but its
  /// owner is told first.
  Future<bool> _mayEnter(AppUser user) async {
    if (!user.suspended) return true;
    var reason = '';
    try {
      Guard(user).requireActive();
    } on StoreRefusal catch (refusal) {
      reason = refusal.message;
    }
    final enter = await showTrailSheet<bool>(
      context,
      title: 'Hello, ${user.firstName}',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(reason, style: Type.body.soft(sheet)),
          const SizedBox(height: 22),
          SunButton(label: 'Continue', onPressed: () => Navigator.of(sheet).pop(true)),
        ],
      ),
    );
    return enter ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final people = [for (final id in demoAccounts) ?ref.watch(userByIdProvider(id))];
    final choosing = _stage == _Stage.choose;
    final head = (size.height * .345).clamp(210.0, 310.0);
    return AnnotatedRegion(
      value: TrailTheme.overScene,
      child: PopScope(
        canPop: choosing,
        onPopInvokedWithResult: (left, _) {
          if (!left) _back();
        },
        child: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    children: [
                      SignInHeader(
                        height: head,
                        open: choosing,
                        title: 'Who is walking?',
                        lede: 'Look around as a sample person. All five live on this phone only.',
                        onBack: choosing ? null : _back,
                      ),
                      AnimatedSwitcher(
                        duration: Motion.settle,
                        reverseDuration: Motion.quick,
                        switchInCurve: _afterwards,
                        layoutBuilder: (now, before) =>
                            Stack(alignment: Alignment.topCenter, children: [...before, ?now]),
                        transitionBuilder: _rise,
                        child: choosing
                            ? PeopleRoad(
                                key: const ValueKey('road'),
                                people: people,
                                height: size.height - head - 84 - pad.bottom,
                                allow: _mayEnter,
                                onPick: (user) => switchAccount(context, ref, user.id),
                              )
                            : _mine(),
                      ),
                    ],
                  ),
                ),
              ),
              BottomDock(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 54),
                  child: _action(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rise(Widget child, Animation<double> a) {
    final still = Motion.reduced(context);
    return FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) =>
            Transform.translate(offset: Offset(0, still ? 0 : 34 * (1 - a.value)), child: child),
        child: child,
      ),
    );
  }

  Widget _action() => switch (_stage) {
    _Stage.choose => SunButton(label: 'Use my mobile number', onPressed: () => _go(_Stage.number)),
    _Stage.number => SunButton(label: 'Get a code', onPressed: _askForCode),
    _Stage.code => QuietButton(
      label: 'Change the number',
      expand: true,
      onPressed: () => _go(_Stage.number),
    ),
    _Stage.name => SunButton(label: 'Start as an explorer', onPressed: _start),
  };

  /// Your stone beside what we ask, and the answer under it.
  Widget _mine() {
    final (title, text) = switch (_stage) {
      _Stage.code => (
        'Type the code',
        'No SMS is sent in this demo. Use ${SignInScreen.demoCode}.',
      ),
      _Stage.name => (
        'What should we call you?',
        'You start as an explorer. Four short steps later you can book.',
      ),
      _ => (
        'What is your number?',
        'It stays on this phone. This demo has no server and sends no SMS.',
      ),
    };
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(header: true, child: Text(title, style: Type.title.ink(context))),
        const SizedBox(height: 6),
        Text(text, style: Type.small.soft(context)),
      ],
    );
    final roomy = MediaQuery.textScalerOf(context).scale(10) < 13;
    final stone = ListenableBuilder(
      listenable: Listenable.merge([_number, _name]),
      builder: (_, _) => MyStone(
        digits: _digits,
        name: _stage == _Stage.name ? _name.text : null,
        width: roomy ? 104 : 84,
      ),
    );
    return Padding(
      key: const ValueKey('mine'),
      padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Transform.translate(
            offset: const Offset(0, -22),
            child: roomy
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      stone,
                      const SizedBox(width: 20),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: Motion.settle,
                          reverseDuration: Motion.quick,
                          switchInCurve: _afterwards,
                          transitionBuilder: plainFade,
                          layoutBuilder: (now, before) =>
                              Stack(alignment: Alignment.bottomLeft, children: [...before, ?now]),
                          child: KeyedSubtree(key: ValueKey(title), child: words),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [stone, const SizedBox(height: 14), words],
                  ),
          ),
          AnimatedSwitcher(
            key: _questionKey,
            duration: Motion.settle,
            reverseDuration: Motion.quick,
            switchInCurve: _afterwards,
            layoutBuilder: (now, before) =>
                Stack(alignment: Alignment.topLeft, children: [...before, ?now]),
            transitionBuilder: _rise,
            child: KeyedSubtree(key: ValueKey(_stage), child: _question()),
          ),
        ],
      ),
    );
  }

  Widget _question() => switch (_stage) {
    _Stage.code => CodeBoxes(
      code: SignInScreen.demoCode,
      focusNode: _codeFocus,
      onRight: _codeWasRight,
    ),
    _Stage.name => AutofillGroup(
      child: Column(
        children: [
          Entry(
            label: 'Name',
            controller: _name,
            error: _wrong,
            focusNode: _nameFocus,
            autofill: const [AutofillHints.name],
            action: TextInputAction.next,
            onChanged: (_) {
              if (_wrong != null) setState(() => _wrong = null);
            },
            onSubmitted: (_) => _cityFocus.requestFocus(),
          ),
          const SizedBox(height: 18),
          Entry(
            label: 'City',
            help: 'You can leave this for later.',
            controller: _city,
            focusNode: _cityFocus,
            autofill: const [AutofillHints.addressCity],
            action: TextInputAction.done,
            onSubmitted: (_) => _start(),
          ),
        ],
      ),
    ),
    _ => MobileEntry(
      label: 'Mobile number',
      controller: _number,
      error: _wrong,
      focusNode: _numberFocus,
      isMine: true,
      onChanged: (_) => setState(() => _wrong = mobileProblem(_digits, typing: true)),
      onSubmitted: (_) => _askForCode(),
    ),
  };
}
