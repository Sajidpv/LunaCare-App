/// Port of src/app/cup/page.tsx: the cup guide for adults, and the plain page about every
/// product for everyone else (SPEC-CUP §5 and §6). The warning about toxic shock syndrome is
/// never collapsed.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/context_actions.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/paths.dart';
import '../../ui/tokens.dart';
import '../kit/what_i_use.dart';
import '../shared/guide.dart';
import 'cup_view_model.dart';

const _sources = <(String, String?)>[
  ('FDA, Menstrual Cups', 'https://www.fda.gov/medical-devices/menstrual-product-options-facts-and-safe-use/menstrual-cups'),
  ('FDA, The Facts on Tampons', 'https://www.fda.gov/consumers/consumer-updates/facts-tampons-and-tampon-safety'),
  ('NHS, Toxic shock syndrome', 'https://www.nhs.uk/conditions/toxic-shock-syndrome/'),
  ('NHS, Tampons after giving birth', 'https://www.nhs.uk/common-health-questions/pregnancy/how-soon-can-i-use-tampons-after-giving-birth/'),
  ('NHS Inform Scotland, Choosing period products', 'https://www.nhsinform.scot/'),
  ('van Eijk and others, Lancet Public Health, 2019', 'https://pmc.ncbi.nlm.nih.gov/articles/PMC6669309/'),
  ('Bowman and Thwaites, cups and IUDs, 2023', 'https://pmc.ncbi.nlm.nih.gov/articles/PMC9863186/'),
  ('JAMA Patient Page, Menstrual cups', 'https://jamanetwork.com/journals/jama/fullarticle/2821547'),
  ('UNICEF, Guide to menstrual hygiene materials, 2019', null),
  ('WHO and UN statement on virginity testing, 2018', null),
  ("Center for Young Women's Health, Menstrual Cups", 'https://youngwomenshealth.org/guides/period-cups/'),
  ('Cleveland Clinic, Menstrual cup', 'https://health.clevelandclinic.org/menstrual-cup'),
  ('Deshabhimani, 18 January 2026', null),
  ('NewsBytes, 20 January 2026', null),
  ('Kerala Local Self Government Department, Kudumbashree, 2019', 'https://lsgkerala.gov.in/'),
];

/// Line drawings of a cup and, where one is used, a hand.
const _drawings = [
  // Folded into a C.
  ['M62 30c22 0 34 10 34 24 0 20-18 40-36 40S36 80 40 62c3-13 14-8 14-18 0-8-6-14 8-14zM60 94v16M22 58c10-2 16 2 20 8'],
  // The base pinched between two fingers.
  ['M30 24h60c0 34-10 62-22 70H52C40 86 30 58 30 24zM60 94v18M16 70c14 0 24 6 30 14M104 70c-14 0-24 6-30 14'],
  // Water over the cup.
  ['M30 44h60c0 26-10 46-22 54H52C40 90 30 70 30 44zM60 98v14M48 8c0 8-8 8-8 16M68 8c0 8-8 8-8 16M88 8c0 8-8 8-8 16'],
  // In a pan of boiling water.
  ['M20 52h80v46c0 8-6 12-12 12H32c-6 0-12-4-12-12zM100 62h14M44 64h32c0 16-5 26-10 30h-12c-5-4-10-14-10-30zM44 40c-6-8 6-10 0-20M66 40c-6-8 6-10 0-20'],
  // In a cotton bag.
  [
    'M34 36c-12 16-16 34-12 58 2 12 12 16 38 16s36-4 38-16c4-24 0-42-12-58zM34 36h52M46 36c-8-18 6-22 14-6 8-16 22-12 14 6M48 62h24c0 14-4 22-8 26h-8c-4-4-8-12-8-26z',
  ],
];

const _ask = ['iud', 'birth', 'tss', 'prolapse', 'allergy'];
const _fixes = ['leak', 'hard', 'stuck', 'hurt', 'urine', 'no'];
const _parts = [
  ('good', 'cup.good.title'),
  ('ask', 'cup.ask.title'),
  ('tss', 'cup.tss.title'),
  ('size', 'cup.size.title'),
  ('steps', 'cup.step.title'),
  ('fix', 'cup.fix.title'),
  ('get', 'cup.get.title'),
  ('sources', 'cup.src.title'),
];

class CupPage extends StatelessWidget {
  const CupPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => CupViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<CupViewModel, CupState>(
      // The steps redraw by themselves.
      buildWhen: (a, b) => a.plain != b.plain || a.offerUse != b.offerUse || a.askAge != b.askAge,
      builder: (context, state) => LcPage(
        title: context.t(state.plain ? 'cup.teen.title' : 'cup.title'),
        parent: Routes.settings,
        children: [state.plain ? _Plain(askAge: state.askAge) : _Full(offerUse: state.offerUse)],
      ),
    ),
  );
}

class _Full extends StatefulWidget {
  const _Full({required this.offerUse});
  final bool offerUse;
  @override
  State<_Full> createState() => _FullState();
}

class _FullState extends State<_Full> {
  /// Where the buttons at the top lead.
  final _at = {for (final (id, _) in _parts) id: GlobalKey()};

  void _jump(String id) => Scrollable.ensureVisible(_at[id]!.currentContext!);

  Future<void> _use() async {
    final used = context.t('cup.used');
    if (await context.save(context.read<CupViewModel>().use()) && mounted) context.toast(used);
  }

  List<String> _four(String key) => [for (var i = 1; i <= 4; i++) context.t('$key.$i')];

  /// A part of the guide, with its heading, that a button at the top can scroll to.
  Widget _part(String id, List<Widget> children, {int? index}) => KeyedSubtree(
    key: _at[id],
    child: Section(index: index, title: context.t(_parts.firstWhere((p) => p.$1 == id).$2), children: children),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Points([context.t('cup.intro')]),
      Semantics(
        container: true,
        explicitChildNodes: true,
        label: context.t('cup.title'),
        child: Section(
          index: 0,
          children: [
            Links(
              children: [for (final (id, title) in _parts) LcButton(context.t(title), kind: ButtonKind.plain, onTap: () => _jump(id))],
            ),
          ],
        ),
      ),
      _part('good', index: 1, [Points(_four('cup.good')), Heading(context.t('cup.less.title')), Points(_four('cup.less'))]),
      _part('ask', index: 2, [
        // 16 above and below a list; the section gives 12.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s1),
          child: Bullets([for (final k in _ask) Text(context.t('cup.ask.$k'))]),
        ),
        Text(context.t('cup.ask.stop'), style: context.type.strong),
      ]),
      KeyedSubtree(key: _at['tss'], child: const _Tss()),
      _part('size', [Text(context.t('cup.size.1')), Text(context.t('cup.size.2'))]),
      _part('steps', [const _StepPanel()]),
      _part('fix', [
        for (final k in _fixes)
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Heading(context.t('cup.fix.$k')), Text(context.t('cup.fix.$k.1'))]),
      ]),
      Section(title: context.t('cup.virgin.title'), children: [Text(context.t('cup.virgin'))]),
      _part('get', [Text(context.t('cup.get.1')), Text(context.t('cup.get.2'))]),
      if (widget.offerUse) LcButton(context.t('cup.use'), kind: ButtonKind.primary, wide: true, onTap: _use),
      KeyedSubtree(key: _at['sources'], child: const _Sources()),
    ],
  );
}

/// One step at a time, with its drawing.
class _StepPanel extends StatelessWidget {
  const _StepPanel();

  @override
  Widget build(BuildContext context) => BlocBuilder<CupViewModel, CupState>(
    builder: (context, state) {
      final model = context.read<CupViewModel>();
      final at = state.step;
      final (name, text) = cupSteps[at];
      return Panel(
        children: [
          Semantics(liveRegion: true, child: Muted(context.t('cup.step.of', {'n': at + 1, 'total': cupSteps.length}))),
          Heading(context.t(name)),
          Center(
            child: Semantics(
              image: true,
              label: context.t('cup.step.alt', {'n': at + 1, 'name': context.t(name)}),
              child: CustomPaint(
                size: const Size.square(160),
                painter: StrokePainter(_drawings[at], color: context.colors.ink, width: 3, box: 120),
              ),
            ),
          ),
          for (final key in text) Text(context.t(key), style: const TextStyle(fontSize: 18)),
          ActionRow(
            children: [
              LcButton(context.t('action.back'), leading: const LcIcon(LcIcons.arrowLeft, size: 18), onTap: at == 0 ? null : model.back),
              LcButton(
                context.t('action.next'),
                kind: ButtonKind.primary,
                trailing: LcIcon(LcIcons.arrowRight, size: 18, color: context.colors.onPrimary),
                onTap: at == cupSteps.length - 1 ? null : model.next,
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _Tss extends StatelessWidget {
  const _Tss();

  @override
  Widget build(BuildContext context) => Section(
    warn: true,
    children: [
      Row(
        spacing: Space.s2,
        children: [
          LcIcon(LcIcons.triangleAlert, size: 24, color: context.colors.warnInk),
          Flexible(child: Heading(context.t('cup.tss.title'))),
        ],
      ),
      Text(context.t('cup.tss.about')),
      Text(context.t('cup.tss.signs')),
      Text(context.t('cup.tss.act'), style: context.type.strong),
      Text(context.t('cup.tss.risk')),
      // A link, so it keeps its own ink on the yellow.
      Links(
        children: [
          LcButton(
            context.t('cup.call'),
            href: 'tel:112',
            leading: LcIcon(LcIcons.phone, size: 18, color: context.colors.ink),
            onTap: () => Device.instance.openLink(Uri(scheme: 'tel', path: '112')),
          ),
        ],
      ),
    ],
  );
}

class _Sources extends StatelessWidget {
  const _Sources();

  @override
  Widget build(BuildContext context) => Section(
    title: context.t('cup.src.title'),
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s1),
        child: Bullets(indent: Space.s4, gap: Space.s3, [
          for (final (name, url) in _sources)
            if (url == null) Text(name, locale: const Locale('en')) else _SourceLink(name, url),
        ]),
      ),
      Muted(context.t('cup.src.note')),
    ],
  );
}

class _SourceLink extends StatelessWidget {
  const _SourceLink(this.name, this.url);
  final String name;
  final String url;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Pressable(
      onTap: () => Device.instance.openLink(Uri.parse(url)),
      href: url,
      radius: Radii.cell,
      shrink: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.tap),
        child: Text(
          name,
          locale: const Locale('en'),
          style: TextStyle(color: context.colors.primary, decoration: TextDecoration.underline, decorationColor: context.colors.primary),
        ),
      ),
    ),
  );
}

/// Same order and weight for all five: what it is, how often to change, what to do after.
class _Plain extends StatelessWidget {
  const _Plain({required this.askAge});
  final bool askAge;

  @override
  Widget build(BuildContext context) {
    Widget small(String key) => Heading(
      context.t(key),
      style: context.type.heading.copyWith(fontSize: 18.72, height: context.type.body.height, fontWeight: FontWeight.w700),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t('cup.teen.adult')),
        for (final (i, p) in ProductId.values.indexed)
          Section(
            index: i,
            panel: true,
            title: context.t('prod.${p.name}'),
            children: [
              small('cup.teen.what'),
              Text(context.t('cup.teen.${p.name}.what')),
              small('cup.teen.change'),
              Text(context.t('prod.fact.${p.name}')),
              small('cup.teen.after'),
              Text(context.t('cup.teen.${p.name}.after')),
            ],
          ),
        const _Tss(),
        Section(children: [Text(context.t('cup.virgin'))]),
        Text(context.t('cup.teen.try'), style: context.type.strong),
        if (askAge) Section(children: [Muted(context.t('cup.teen.answer')), const WhatIUse()]),
        const _Sources(),
      ],
    );
  }
}
