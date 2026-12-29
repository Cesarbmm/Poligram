import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/feed_repository.dart';
import '../providers/feed.dart';

class PostEditor extends ConsumerStatefulWidget {
  const PostEditor(this.post, {super.key});
  final FeedPost post;
  @override
  ConsumerState<PostEditor> createState() => _PostEditorState();
}

class _PostEditorState extends ConsumerState<PostEditor> {
  late final controller = TextEditingController(text: widget.post.body);
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final body = controller.text.trim();
    if (body.isEmpty || body.runes.length > 5000) {
      setState(() => error = 'Escribe entre 1 y 5000 caracteres.');
      return;
    }
    if (body == widget.post.body) {
      Navigator.of(context).pop();
      return;
    }
    try {
      if (await ref.read(interaction(widget.post.id).notifier).edit(body) &&
          mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'No se pudo guardar. Verifica tu conexión y tus permisos.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(interaction(widget.post.id));
    return Theme(
      data: poligramFeedTheme(Theme.of(context)),
      child: AlertDialog(
        scrollable: true,
        title: const Text('Editar publicación'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Los adjuntos, la audiencia y las interacciones se conservarán.',
              ),
              const SizedBox(height: Space.md),
              TextField(
                controller: controller,
                minLines: 3,
                maxLines: 8,
                maxLength: 5000,
                readOnly: busy,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Texto de la publicación',
                  alignLabelWithHint: true,
                ),
              ),
              if (error != null) InlineError(error!),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Guardando…' : 'Guardar cambios'),
          ),
        ],
      ),
    );
  }
}
