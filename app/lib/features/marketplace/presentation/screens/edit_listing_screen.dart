import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/media/gallery_image.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../providers/marketplace.dart';
import '../widgets/marketplace_widgets.dart';

class EditListingScreen extends ConsumerStatefulWidget {
  const EditListingScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<EditListingScreen> createState() => _EditListingScreenState();
}

class _EditListingScreenState extends ConsumerState<EditListingScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final List<String> _keptPaths = [];
  final List<String> _removedPaths = [];
  final List<GalleryImage> _addedPhotos = [];
  bool _initialized = false;
  int _originalCount = 0;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  void _initFrom(MarketplaceListingDetail item) {
    if (_initialized) return;
    _initialized = true;
    _title.text = item.title;
    _description.text = item.description;
    _price.text = (item.priceCents / 100).toStringAsFixed(2);
    _keptPaths.addAll(item.photoPaths);
    _originalCount = item.photoPaths.length;
  }

  int get _totalPhotos => _keptPaths.length + _addedPhotos.length;

  Future<void> _addPhoto() async {
    if (_totalPhotos >= 4) return;
    try {
      final photo = await ref.read(marketplaceActions.notifier).choosePhoto();
      if (!mounted || photo == null) return;
      setState(() {
        _addedPhotos.add(photo);
        _error = null;
      });
    } on FormatException {
      if (mounted) {
        setState(
          () => _error = 'Usa una imagen JPG, PNG o WebP de hasta 5 MB.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No pudimos abrir la imagen seleccionada.');
      }
    }
  }

  Future<void> _save(MarketplaceListingDetail item) async {
    final draft = MarketplaceUpdateDraft(
      listingId: item.id,
      title: _title.text,
      description: _description.text,
      priceCents: parsePriceToCents(_price.text),
      existingPhotoCount: _originalCount,
      addedPhotos: List.unmodifiable(_addedPhotos),
      removedPhotoPaths: List.unmodifiable(_removedPaths),
    );
    final validation = draft.error;
    setState(() => _error = validation);
    if (validation != null) return;

    try {
      await ref
          .read(marketplaceActions.notifier)
          .update(draft, communityId: item.communityId);
      if (!mounted) return;
      context.pop();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No pudimos guardar los cambios. Inténtalo de nuevo.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(marketplaceDetail(widget.id));
    final busy = ref.watch(marketplaceActions);

    return detailAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => FeatureState(
        'No pudimos cargar el artículo',
        'Revisa tu conexión e inténtalo de nuevo.',
        onRetry: () => ref.invalidate(marketplaceDetail(widget.id)),
      ),
      data: (item) {
        if (item == null || !item.canEdit) {
          return const FeatureState(
            'Edición no disponible',
            'Solo el vendedor puede editar artículos disponibles o reservados.',
          );
        }
        _initFrom(item);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              enabled: !busy,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _price,
              enabled: !busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Precio (USD)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              enabled: !busy,
              minLines: 4,
              maxLines: 8,
              maxLength: 5000,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Fotos ($_totalPhotos/4)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: busy || _totalPhotos >= 4 ? null : _addPhoto,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Agregar foto'),
                ),
              ],
            ),
            if (_totalPhotos > 0) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < _keptPaths.length; i++)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 84,
                            height: 84,
                            child: MarketplacePrivateImage(_keptPaths[i]),
                          ),
                        ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: IconButton.filled(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Quitar foto',
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    final removed = _keptPaths.removeAt(i);
                                    _removedPaths.add(removed);
                                  }),
                          ),
                        ),
                      ],
                    ),
                  for (var i = 0; i < _addedPhotos.length; i++)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            _addedPhotos[i].bytes,
                            width: 84,
                            height: 84,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: IconButton.filled(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Quitar foto',
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: busy
                                ? null
                                : () =>
                                      setState(() => _addedPhotos.removeAt(i)),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              InlineError(_error!),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : () => _save(item),
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Guardar cambios'),
            ),
          ],
        );
      },
    );
  }
}
