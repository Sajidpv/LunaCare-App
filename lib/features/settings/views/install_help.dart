/// Port of src/components/InstallHelp.tsx.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n.dart';
import '../../../platform/device.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/paths.dart';
import '../../../ui/sheet.dart';
import '../../../ui/tokens.dart';

/// Line drawings of what to tap (viewBox 48).
const _share = 'M16 18H12V42H36V18H32M24 6V30M16 14L24 6L32 14';
const _add = 'M9 9H39V39H9ZM24 16V32M16 24H32';
const _menu = 'M24 10v1M24 24v1M24 37v1';

class InstallState extends Equatable {
  const InstallState({required this.place, required this.canPrompt});
  final InstallPlace place;

  /// The browser offers its own install question.
  final bool canPrompt;

  @override
  List<Object?> get props => [place, canPrompt];
}

class InstallCubit extends Cubit<InstallState> {
  InstallCubit() : super(_read());

  static InstallState _read() => InstallState(place: Device.instance.place, canPrompt: Device.instance.canPromptInstall);

  Future<void> install() async {
    try {
      await Device.instance.promptInstall();
    } on Object {
      // The browser would not ask; the steps below still work.
    }
    if (!isClosed) emit(_read());
  }
}

class InstallHelp extends StatelessWidget {
  const InstallHelp({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => InstallCubit(),
    child: BlocBuilder<InstallCubit, InstallState>(
      builder: (context, s) {
        final ios = _steps(context, 'install.ios', [(_share, 'install.ios1'), (_add, 'install.ios2')]);
        // What can lose data comes first; the steps for the other kind of phone are folded away.
        return FormColumn(
          children: [
            ...switch (s.place) {
              InstallPlace.installed => [Text(context.t('install.installed'))],
              InstallPlace.inApp => [
                Panel(warn: true, children: [Text(context.t('install.inApp'))]),
              ],
              InstallPlace.ios || InstallPlace.other => [
                Panel(
                  warn: true,
                  children: [
                    Points([context.t('install.iosData')], icon: LcIcons.circleAlert),
                  ],
                ),
                if (s.canPrompt) LcButton(context.t('install.button'), kind: ButtonKind.primary, onTap: context.read<InstallCubit>().install),
                if (s.place == InstallPlace.ios)
                  ...ios
                else ...[
                  ..._steps(context, 'install.android', [(_menu, 'install.android1'), (_add, 'install.android2')]),
                  Details(summary: context.t('install.other'), children: ios),
                ],
              ],
            },
            Points([context.t('install.storage')], icon: LcIcons.info),
          ],
        );
      },
    ),
  );

  List<Widget> _steps(BuildContext context, String title, List<(String, String)> list) => [
    Heading(context.t(title)),
    FormColumn(
      children: [
        for (final (drawing, words) in list)
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.s3,
              children: [
                ExcludeSemantics(
                  child: CustomPaint(
                    size: const Size.square(72),
                    painter: StrokePainter([drawing], color: context.colors.ink, width: 3, box: 48),
                  ),
                ),
                Expanded(child: Text(context.t(words))),
              ],
            ),
          ),
      ],
    ),
  ];
}
