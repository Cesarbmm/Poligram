import 'package:material_ui/material_ui.dart';

import '../../domain/repositories/account_repository.dart';
import '../../domain/repositories/progress_repository.dart';

class StudyFields extends StatelessWidget {
  const StudyFields({
    required this.choices,
    required this.draft,
    required this.profile,
    required this.busy,
    required this.onChange,
    super.key,
  });
  final List<Career> choices;
  final ProfileDraft draft;
  final AccountProfile profile;
  final bool busy;
  final ValueChanged<ProfileDraft> onChange;
  @override
  Widget build(BuildContext context) {
    final units = {for (final item in choices) item.unitId: item.unit};
    final ordered = units.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final career = draft.unit != null ? draft.career : profile.careerId;
    final plan = choices.where((c) => c.id == career).firstOrNull;
    final unit = draft.unit ?? plan?.unitId;
    final semester = draft.unit == null ? profile.semester : draft.semester;
    final filtered = {
      for (final item in choices.where((c) => c.unitId == unit))
        item.id: item.dual ? '${item.name} (dual)' : item.name,
    };
    return Column(
      children: [
        _Choice(
          label: 'Facultad o unidad académica',
          options: Map.fromEntries(ordered),
          value: unit,
          enabled: !busy,
          onSelect: (v) => onChange(
            draft.academics(
              v,
              v == unit ? career : null,
              v == unit ? semester : null,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _Choice(
          label: 'Carrera',
          value: career,
          options: filtered,
          enabled: unit != null && !busy,
          onSelect: (v) =>
              onChange(draft.academics(unit, v, v == career ? semester : null)),
        ),
        const SizedBox(height: 14),
        _Choice(
          label: 'Nivel referencial (opcional)',
          options: {
            '0': 'Nivelación',
            for (var i = 1; i <= (plan?.levelCount ?? 0); i++) '$i': '$i',
            if (plan?.previousLevelCount case final limit?)
              for (var i = plan!.levelCount + 1; i <= limit; i++)
                '$i': '$i · Plan anterior',
            if (semester != null &&
                plan != null &&
                !plan.accepts(semester) &&
                career == profile.careerId &&
                semester == profile.semester)
              '$semester': '$semester · Valor anterior',
            '': 'Sin especificar',
          },
          value: plan == null ? null : semester?.toString() ?? '',
          enabled: plan != null && !busy,
          onSelect: (v) =>
              onChange(draft.academics(unit, career, int.tryParse(v))),
        ),
        const SizedBox(height: 8),
        Text(
          plan != null &&
                  !plan.accepts(semester) &&
                  semester != profile.semester
              ? 'Revisa el nivel de tu carrera o elige Sin especificar.'
              : 'Elige el nivel más alto que cursas. Puedes omitirlo.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.enabled,
    required this.onSelect,
  });
  final String label;
  final String? value;
  final Map<String, String> options;
  final bool enabled;
  final ValueChanged<String> onSelect;
  Future<void> _pick(BuildContext context) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .68,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Semantics(
                  header: true,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              for (final item in options.entries)
                ListTile(
                  title: Text(item.value),
                  selected: item.key == value,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  trailing: item.key == value
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.of(context).pop(item.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (context.mounted && result != null) onSelect(result);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        clipBehavior: Clip.antiAlias,
        color: enabled ? c.surface : c.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: value == null || value!.isEmpty ? c.outline : c.primary,
          ),
        ),
        child: InkWell(
          onTap: enabled ? () => _pick(context) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(
                  switch (label) {
                    'Carrera' => Icons.menu_book_rounded,
                    'Facultad o unidad académica' =>
                      Icons.account_balance_rounded,
                    _ => Icons.layers_outlined,
                  },
                  size: 20,
                  color: enabled ? c.primary : c.outline,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: value == null ? 14 : 12,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                      if (options[value] case final text?)
                        Text(
                          text,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.expand_more_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
