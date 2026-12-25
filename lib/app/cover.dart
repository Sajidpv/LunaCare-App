/// The Hide button: covers everything with an ordinary month calendar, with no health content.
library;

import 'dart:ui' show SemanticsRole;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/i18n.dart';
import '../platform/browser.dart';
import '../ui/controls.dart';
import '../ui/tokens.dart';

/// True while covered.
class CoverCubit extends Cubit<bool> {
  CoverCubit() : super(false);
  void cover() => emit(true);
  void uncover() => emit(false);
}

class HideCover extends StatefulWidget {
  const HideCover({super.key, required this.weekStart, required this.onReturn});

  /// 0 = Sunday.
  final int weekStart;
  final VoidCallback onReturn;
  @override
  State<HideCover> createState() => _HideCoverState();
}

class _HideCoverState extends State<HideCover> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Browser.instance.title = context.t('hide.coverTitle');
  }

  @override
  void dispose() {
    Browser.instance.title = 'LunaCare';
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lang = context.lang;
    final today = todayLocal();
    final first = '${today.substring(0, 7)}-01';
    final start = toDay(first) - ((weekday(first) - widget.weekStart + 7) % 7);
    Widget cell(ISODateCell x) => Expanded(
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: x.today
            ? BoxDecoration(
                border: Border.all(color: c.ink, width: 2),
                borderRadius: const BorderRadius.all(Radius.circular(4)),
              )
            : null,
        child: Text(x.text, style: context.type.figure),
      ),
    );
    return Semantics(
      // `<dialog aria-label="Calendar">`
      role: SemanticsRole.dialog,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: context.t('hide.coverTitle'),
      child: Material(
        color: c.bg,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.s8, horizontal: Space.gutter),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Space.content - 2 * Space.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.s4,
                  children: [
                    Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        formatDate(first, lang, DateStyle.monthYear),
                        textAlign: TextAlign.center,
                        style: context.type.headFigure(23).copyWith(fontWeight: FontWeight.w600, height: context.type.body.height),
                      ),
                    ),
                    Column(
                      children: [
                        Row(
                          children: [
                            for (var i = 0; i < 7; i++)
                              Expanded(
                                child: Text(
                                  formatDate(fromDay(start + i), lang, context.type.ml ? DateStyle.weekdayNarrow : DateStyle.weekdayShort),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: c.muted, fontSize: 13),
                                ),
                              ),
                          ],
                        ),
                        for (var w = 0; w < 6; w++)
                          Row(
                            children: [
                              for (var i = 0; i < 7; i++)
                                cell(() {
                                  final date = fromDay(start + w * 7 + i);
                                  return ISODateCell(
                                    date.substring(0, 7) == first.substring(0, 7) ? '${int.parse(date.substring(8))}' : '',
                                    today: date == today,
                                  );
                                }()),
                            ],
                          ),
                      ],
                    ),
                    LcButton(context.t('calendar.today'), wide: true, onTap: widget.onReturn),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ISODateCell {
  const ISODateCell(this.text, {required this.today});
  final String text;
  final bool today;
}
