/// Our own little faces for pain and mood chips. The word is always beside them.
library;

import 'package:flutter/widgets.dart';

import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../ui/paths.dart';

const _eyes = 'M9 10v.5M15 10v.5';
const _shut = 'M7.5 10.5h3M13.5 10.5h3';
const _circle = 'M1.5 12a10.5 10.5 0 1 0 21 0a10.5 10.5 0 1 0 -21 0Z';
const _pain = ['${_eyes}M8 14.5q4 3.5 8 0', '${_eyes}M8.5 15.5h7', '${_eyes}M8 16.5q4-3.5 8 0', '${_shut}M8 17q4-5 8 0z'];
const _mood = {
  MoodId.calm: '${_shut}M9 15q3 2 6 0',
  MoodId.happy: '${_eyes}M7.5 14q4.5 6 9 0z',
  MoodId.low: '${_eyes}M9 16.5q3-2.5 6 0',
  MoodId.irritable: 'M7.5 8l3 1.5M16.5 8l-3 1.5M9 11v.5M15 11v.5M9 16h6',
  MoodId.anxious: '${_eyes}M8 16q1.3-2 2.7 0t2.6 0t2.7 0',
  MoodId.tired: '${_shut}M12 17a1.5 1.8 0 1 0 0-3.6a1.5 1.8 0 1 0 0 3.6z',
};

class _Face extends StatelessWidget {
  const _Face(this.path, this.text);
  final String path;
  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 56),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        CustomPaint(
          size: const Size.square(32),
          painter: StrokePainter([_circle, path], color: DefaultTextStyle.of(context).style.color!, width: 1.5),
        ),
        Text(text),
      ],
    ),
  );
}

/// Options for [Choice] and [Multi].
List<(int, Object)> painOptions(BuildContext context) => [for (final (i, d) in _pain.indexed) (i, _Face(d, context.t('pain.$i')))];
List<(MoodId, Object)> moodOptions(BuildContext context) => [for (final m in MoodId.values) (m, _Face(_mood[m]!, context.t('mood.${m.name}')))];
List<(int, Object)> energyOptions(BuildContext context) => [for (var e = 1; e <= 3; e++) (e, context.t('energy.$e'))];
