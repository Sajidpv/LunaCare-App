/// Doctor visits: her own records. The app does not interpret tests or advice.
/// Port of src/app/visits/page.tsx.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/page.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../shared/ask_list.dart';
import 'care_widgets.dart';
import 'visit_sheet.dart';
import 'visits_view_model.dart';

class VisitsPage extends StatefulWidget {
  const VisitsPage({super.key, required this.add});

  /// Opened at `?add=1`: starts with a new visit.
  final bool add;

  @override
  State<VisitsPage> createState() => _VisitsPageState();
}

class _VisitsPageState extends LocalState<VisitsPage> {
  @override
  void initState() {
    super.initState();
    if (widget.add) _addSoon();
  }

  @override
  void didUpdateWidget(VisitsPage old) {
    super.didUpdateWidget(old);
    if (widget.add && !old.add) _addSoon();
  }

  /// A sheet can be shown only once the page is there.
  void _addSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) showVisitSheet(context);
  });

  @override
  Widget view(BuildContext context) => BlocProvider(
    create: (context) => VisitsViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<VisitsViewModel, VisitsState>(
      builder: (context, state) {
        final vm = context.read<VisitsViewModel>();
        final lang = context.lang;
        return LcPage(
          title: context.t('care.visits'),
          children: [
            LcButton(context.t('care.addVisit'), kind: ButtonKind.primary, wide: true, onTap: () => showVisitSheet(context)),
            Section(
              index: 0,
              children: [
                LcField(label: context.t('care.search'), value: state.query, onChanged: vm.search),
                LcSwitch(label: context.t('care.openOnly'), value: state.openOnly, onChanged: vm.showOpenOnly),
                if (!state.any) Muted(context.t('care.noVisits')),
                if (state.any && state.rows.isEmpty) Semantics(liveRegion: true, child: Muted(context.t('care.noMatch'))),
                if (state.rows.isNotEmpty)
                  LcList(
                    children: [
                      for (final row in state.rows)
                        RowButton(
                          key: ValueKey(row.visit.id),
                          title: formatDate(row.visit.date, lang, DateStyle.dayMonthYear),
                          subs: [
                            [row.visit.doctor, row.visit.place, row.visit.reason].whereType<String>().where((s) => s.isNotEmpty).join(', '),
                            if (row.open > 0) context.t('care.openCount', {'n': row.open}),
                            if (row.next case final next?) context.t('care.nextValue', {'date': formatDate(next, lang)}),
                          ],
                          onTap: () => showVisitSheet(context, visit: row.visit),
                        ),
                    ],
                  ),
              ],
            ),
            Section(
              index: 1,
              children: [
                Heading(context.t('care.asks')),
                AskListView(list: AskList.doctor, label: context.t('care.newAsk')),
              ],
            ),
          ],
        );
      },
    ),
  );
}
