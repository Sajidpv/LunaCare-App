/// The name of a list item for code that runs on a tap, where `itemName` of
/// shared/names.dart cannot be used (it listens to the session, which only a build may do).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';

String itemTitle(BuildContext context, RoutineItem? item) {
  if (item == null) return context.t('daily.custom');
  if (item.name case final name? when name.isNotEmpty) return name;
  final using = context.read<SessionCubit>().session!.profile.products?.using ?? const [];
  if (item.kind == RoutineKind.change && using.isNotEmpty) return context.t(using.length > 1 ? 'prod.changed' : 'prod.did.${using.first.name}');
  return context.t('daily.${item.kind.name}');
}
