import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/media/gallery_image.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../feed/domain/repositories/feed_repository.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../providers/marketplace.dart';

class PublishListingScreen extends ConsumerStatefulWidget {
  const PublishListingScreen({this.initialCommunityId, super.key});
  final String? initialCommunityId;

  @override
  ConsumerState<PublishListingScreen> createState() =>
      _PublishListingScreenState();
}

class _PublishListingScreenState extends ConsumerState<PublishListingScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController(text: '0');
  final List<GalleryImage> _photos = [];
  String? _communityId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _communityId = widget.initialCommunityId;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    if (_photos.length >= 4) return;
    try {
      final photo = await ref.read(marketplaceActions.notifier).choosePhoto();
      if (!mounted || photo == null) return;
      setState(() {
        _photos.add(photo);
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

  Future<void> _submit() async {
    final cents = parsePriceToCents(_price.text);
    final draft = MarketplaceDraft(
      communityId: _communityId,
      title: _title.text,
      description: _description.text,
      priceCents: cents,
      photos: List.unmodifiable(_photos),
    );
    final validation = draft.error;
    setState(() => _error = validation);
    if (validation != null) return;

    try {
      final id = await ref.read(marketplaceActions.notifier).publish(draft);
      if (!mounted) return;
      context.pushReplacement('/marketplace/$id');
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No pudimos publicar el artículo. Inténtalo de nuevo.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(marketplaceActions);
    final communitiesAsync = ref.watch(marketplaceCommunities);

    return communitiesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => FeatureState(
        'No pudimos cargar tus comunidades',
        'Revisa tu conexión e inténtalo de nuevo.',
        onRetry: () => ref.invalidate(marketplaceCommunities),
      ),
      data: (communities) {
        if (communities.isEmpty) {
          return FeatureState(
            'Únete a una comunidad primero',
            'Necesitas pertenecer al menos a una comunidad para publicar un artículo.',
            onRetry: () => context.go('/comunidad'),
          );
        }
        final validSelected = communities.any((c) => c.id == _communityId)
            ? _communityId
            : null;
        return _buildForm(context, communities, validSelected, busy);
      },
    );
  }

  Widget _buildForm(
    BuildContext context,
    List<CommunityChoice> communities,
    String? selectedId,
    bool busy,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(selectedId),
          initialValue: selectedId,
          decoration: const InputDecoration(labelText: 'Comunidad'),
          items: [
            for (final c in communities)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: busy
              ? null
              : (value) => setState(() => _communityId = value),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _title,
          enabled: !busy,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Título del artículo'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _price,
          enabled: !busy,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Precio (USD)',
            helperText: 'Usa 0 si es gratis o intercambio sin costo.',
          ),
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
                'Fotos (${_photos.length}/4)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            OutlinedButton.icon(
              onPressed: busy || _photos.length >= 4 ? null : _addPhoto,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Agregar foto'),
            ),
          ],
        ),
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _photos.length; i++)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        _photos[i].bytes,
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
                            : () => setState(() => _photos.removeAt(i)),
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
          onPressed: busy ? null : _submit,
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Publicar artículo'),
        ),
      ],
    );
  }
}
