/// `<input type="time">`, drawn like the date box of ui/controls.dart. [value] is '' or 'HH:MM'.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/paths.dart';
import '../../ui/tokens.dart';

class TimeField extends StatelessWidget {
  const TimeField({super.key, required this.label, required this.value, required this.onChanged, this.error});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? error;

  Future<void> _pick(BuildContext context) async {
    final start = value.isEmpty ? TimeOfDay.now() : TimeOfDay(hour: int.parse(value.substring(0, 2)), minute: int.parse(value.substring(3)));
    final time = await showTimePicker(context: context, initialTime: start);
    if (time != null) onChanged('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = value.isEmpty ? '--:--' : value;
    return FieldFrame(
      label: label,
      error: error,
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: () => _pick(context),
              radius: Radii.control,
              shrink: false,
              label: '$label, $shown',
              child: Container(
                constraints: const BoxConstraints(minHeight: Space.tap),
                padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2),
                decoration: BoxDecoration(
                  color: c.sunk,
                  border: Border.all(color: error == null ? c.control : c.period),
                  borderRadius: const BorderRadius.all(Radii.control),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(shown)),
                    const LcIcon(LcIcons.chevronDown, size: 18),
                  ],
                ),
              ),
            ),
          ),
          if (value.isNotEmpty) LcButton.icon(LcIcons.x, label: '${context.t('action.delete')}, $label', onTap: () => onChanged('')),
        ],
      ),
    );
  }
}
