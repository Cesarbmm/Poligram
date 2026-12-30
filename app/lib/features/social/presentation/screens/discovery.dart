import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/page_controls.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../auth/domain/repositories/account_repository.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../domain/repositories/social_repository.dart';
import '../providers/discovery.dart';

class DiscoveryScreen extends ConsumerStatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  ConsumerState<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends ConsumerState<DiscoveryScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  ExploreFilter _filter = (query: '', unitId: null, careerId: null, offset: 0);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _submit(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (_filter.query == query) return;
    setState(
      () => _filter = (
        query: query,
        unitId: _filter.unitId,
        careerId: _filter.careerId,
        offset: 0,
      ),
    );
  }

  void _page(int offset) => setState(
    () => _filter = (
      query: _filter.query,
      unitId: _filter.unitId,
      careerId: _filter.careerId,
      offset: offset,
    ),
  );

  Future<void> _chooseFilters() async {
    final result = await showDialog<(String?, String?)>(
      context: context,
      builder: (context) => _Filters(_filter.unitId, _filter.careerId),
    );
    if (!mounted || result == null) return;
    _debounce?.cancel();
    setState(
      () => _filter = (
        query: _search.text.trim(),
        unitId: result.$1,
        careerId: result.$2,
        offset: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = explorePeople(_filter);
    final results = ref.watch(provider);
    final hasFilter = _filter.unitId != null || _filter.careerId != null;
    final searching = _filter.query.isNotEmpty;
    final items = results.asData?.value ?? const <DiscoveryPerson>[];
    return RefreshIndicator(
      onRefresh: () => ref.refresh(provider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(Space.lg),
        children: [
          TextField(
            controller: _search,
            maxLength: 80,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Nombre o nickname',
              prefixIcon: const Icon(Icons.search),
              counterText: '',
              suffixIcon: ListenableBuilder(
                listenable: _search,
                builder: (context, _) => _search.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        onPressed: () {
                          _search.clear();
                          _submit('');
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
            onChanged: (value) {
              _debounce?.cancel();
              _debounce = Timer(
                const Duration(milliseconds: 300),
                () => _submit(value),
              );
            },
            onSubmitted: _submit,
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.tune),
                label: Text(
                  hasFilter ? 'Filtros activos' : 'Filtrar por estudios',
                ),
                onPressed: _chooseFilters,
              ),
              TextButton.icon(
                icon: const Icon(Icons.people_outline),
                label: const Text('Amistades y solicitudes'),
                onPressed: () => context.push('/amistades'),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
          Text(
            searching ? 'Resultados de búsqueda' : 'Personas sugeridas',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: Space.sm),
          if (results.isLoading)
            const LinearProgressIndicator()
          else if (results.hasError)
            FeatureState(
              'No pudimos cargar las personas',
              'Revisa tu conexión.',
              onRetry: () => ref.invalidate(provider),
            )
          else if (items.isEmpty)
            FeatureState(
              searching || hasFilter
                  ? 'Sin coincidencias'
                  : 'Aún no hay sugerencias',
              searching || hasFilter
                  ? 'Prueba un nombre, nickname o filtro diferente.'
                  : 'Las sugerencias aparecerán a medida que encuentres personas en Poligram.',
              icon: Icons.people_outline,
            )
          else
            for (final student in items.take(socialPageSize))
              Card(
                margin: const EdgeInsets.only(bottom: Space.sm),
                child: ListTile(
                  leading: StudentAvatar(student.displayName),
                  titleTextStyle: Theme.of(context).textTheme.titleMedium,
                  title: Text(student.displayName),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('@${student.nickname}'),
                      if (student.careerName case final career?) Text(career),
                      if (student.reasons.isNotEmpty)
                        Text(student.reasons.join(' · ')),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    FocusScope.of(context).unfocus();
                    await context.push('/personas/${student.id}');
                    if (mounted) ref.invalidate(provider);
                  },
                ),
              ),
          if (!results.isLoading && !results.hasError)
            PageControls(
              previous: _filter.offset == 0
                  ? null
                  : () => _page(_filter.offset - socialPageSize),
              next: items.length <= socialPageSize
                  ? null
                  : () => _page(_filter.offset + socialPageSize),
            ),
        ],
      ),
    );
  }
}

class _Filters extends ConsumerStatefulWidget {
  const _Filters(this.unit, this.career);
  final String? unit;
  final String? career;

  @override
  ConsumerState<_Filters> createState() => _FiltersState();
}

class _FiltersState extends ConsumerState<_Filters> {
  late String? _unit = widget.unit;
  late String? _career = widget.career;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(careers);
    return AlertDialog(
      scrollable: true,
      title: const Text('Filtrar por estudios'),
      content: catalog.when(
        loading: () => const LinearProgressIndicator(),
        error: (_, _) => Column(
          children: [
            const InlineError('No pudimos cargar el catálogo.'),
            TextButton(
              onPressed: () => ref.invalidate(careers),
              child: const Text('Reintentar'),
            ),
          ],
        ),
        data: _fields,
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context, (null, null) as (String?, String?)),
          child: const Text('Limpiar filtros'),
        ),
        FilledButton(
          onPressed: catalog.hasValue
              ? () => Navigator.pop(context, (_unit, _career))
              : null,
          child: const Text('Aplicar filtros'),
        ),
      ],
    );
  }

  Widget _fields(List<Career> options) {
    final units = {for (final career in options) career.unitId: career.unit};
    final matching = options.where(
      (option) => _unit == null || option.unitId == _unit,
    );
    return Column(
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: units.containsKey(_unit) ? _unit : null,
          decoration: const InputDecoration(labelText: 'Unidad académica'),
          items: [
            const DropdownMenuItem(
              value: null,
              child: Text('Todas las unidades'),
            ),
            for (final unit in units.entries)
              DropdownMenuItem(
                value: unit.key,
                child: Text(unit.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (choice) => setState(() {
            _unit = choice;
            _career = null;
          }),
        ),
        const SizedBox(height: Space.md),
        DropdownButtonFormField<String>(
          key: ValueKey(_unit),
          isExpanded: true,
          initialValue: matching.any((option) => option.id == _career)
              ? _career
              : null,
          decoration: const InputDecoration(labelText: 'Carrera'),
          items: [
            const DropdownMenuItem(
              value: null,
              child: Text('Todas las carreras'),
            ),
            for (final career in matching)
              DropdownMenuItem(
                value: career.id,
                child: Text(career.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (choice) => setState(() => _career = choice),
        ),
      ],
    );
  }
}
