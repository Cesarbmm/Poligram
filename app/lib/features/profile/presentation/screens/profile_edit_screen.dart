import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../domain/repositories/profile_repository.dart';
import '../providers/profile.dart';
import '../widgets/profile_image.dart';

class ProfileEditScreen extends ConsumerWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(account.select((user) => user.value?.profile?.id));
    if (id == null) return const Center(child: CircularProgressIndicator());
    final profile = profileDetails(id);
    return ref
        .watch(profile)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => FeatureState(
            'No pudimos cargar tu perfil',
            'Revisa tu conexión.',
            onRetry: () => ref.invalidate(profile),
          ),
          data: (details) => details == null
              ? const FeatureState(
                  'Perfil no disponible',
                  'Vuelve a Perfil para continuar.',
                )
              : _Form(details, key: ValueKey(id)),
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form(this.profile, {super.key});
  final ProfileDetails profile;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _key = GlobalKey<FormState>();
  late final _original = widget.profile;
  late final _name = TextEditingController(text: _original.displayName);
  late final _nickname = TextEditingController(text: _original.nickname);
  late final _bio = TextEditingController(text: _original.bio);
  late bool _discoverable = _original.discoverable ?? true;
  ImageEdit? _avatar;
  ImageEdit? _cover;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _nickname.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _choose(ProfileImage kind) async {
    try {
      final photo = await ref.read(profileEditor.notifier).chooseImage();
      if (!mounted || photo == null) return;
      _setImage(kind, ImageEdit.replace(photo));
    } on Exception {
      if (mounted) {
        setState(
          () => _error = 'Elige una imagen JPEG, PNG o WebP de hasta 5 MB.',
        );
      }
    }
  }

  void _setImage(ProfileImage kind, ImageEdit? edit) {
    setState(() {
      _error = null;
      if (kind == ProfileImage.avatar) {
        _avatar = edit;
      } else {
        _cover = edit;
      }
    });
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _error = null);
    FocusScope.of(context).unfocus();
    try {
      await ref.read(profileEditor.notifier).save(_original, (
        displayName: _name.text.trim(),
        nickname: _nickname.text.trim().toLowerCase(),
        bio: _bio.text.trim(),
        discoverable: _discoverable,
        avatar: _avatar,
        cover: _cover,
      ));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Perfil guardado')));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/perfil');
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(profileEditor);
    return Form(
      key: _key,
      child: ListView(
        padding: const EdgeInsets.all(Space.lg),
        children: [
          if (busy) const LinearProgressIndicator(),
          _imageField(
            kind: ProfileImage.avatar,
            label: 'Avatar',
            path: _original.avatarPath,
            edit: _avatar,
            busy: busy,
          ),
          const SizedBox(height: Space.md),
          _imageField(
            kind: ProfileImage.cover,
            label: 'Portada',
            path: _original.coverPath,
            edit: _cover,
            busy: busy,
          ),
          const SizedBox(height: Space.lg),
          TextFormField(
            controller: _name,
            enabled: !busy,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nombre visible'),
            maxLength: 80,
            validator: (value) => (value ?? '').trim().runes.length < 2
                ? 'Escribe al menos dos caracteres.'
                : null,
          ),
          const SizedBox(height: Space.sm),
          TextFormField(
            controller: _nickname,
            enabled: !busy,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Nickname',
              prefixText: '@',
            ),
            maxLength: 24,
            validator: (value) =>
                RegExp(r'^[a-z0-9_]{3,24}$')
                    .hasMatch((value ?? '').trim().toLowerCase())
                ? null
                : 'Usa de 3 a 24 letras, números o guiones bajos.',
          ),
          const SizedBox(height: Space.sm),
          TextFormField(
            controller: _bio,
            enabled: !busy,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Biografía',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: Space.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aparecer en Explorar'),
            subtitle: const Text(
              'Permite que te encuentren por búsqueda o sugerencias. Tus amistades y quienes tengan un enlace pueden seguir abriendo tu perfil.',
            ),
            value: _discoverable,
            onChanged: busy
                ? null
                : (value) => setState(() => _discoverable = value),
          ),
          const SizedBox(height: Space.md),
          if (_error case final message?) ...[
            InlineError(message),
            const SizedBox(height: Space.sm),
          ],
          FilledButton(
            onPressed: busy ? null : _save,
            child: const Text('Guardar cambios'),
          ),
        ],
      ),
    );
  }

  Widget _imageField({
    required ProfileImage kind,
    required String label,
    required String? path,
    required ImageEdit? edit,
    required bool busy,
  }) {
    final colors = Theme.of(context).colorScheme;
    final avatar = kind == ProfileImage.avatar;
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Icon(avatar ? Icons.person_outline : Icons.image_outlined),
    );
    final photo = edit?.image;
    final selected = edit == null ? path != null : photo != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: Space.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(avatar ? 36 : 16),
          child: SizedBox(
            width: avatar ? 72 : double.infinity,
            height: avatar ? 72 : 114,
            child: photo == null
                ? PrivateProfileImage(
                    kind: kind,
                    path: edit == null ? path : null,
                    label: label,
                    placeholder: placeholder,
                  )
                : Image.memory(
                    photo.bytes,
                    fit: BoxFit.cover,
                    semanticLabel: '$label seleccionada',
                  ),
          ),
        ),
        const SizedBox(height: Space.sm),
        Wrap(
          spacing: Space.sm,
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : () => _choose(kind),
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text('Elegir ${label.toLowerCase()}'),
            ),
            if (selected)
              TextButton(
                onPressed: busy
                    ? null
                    : () => _setImage(
                        kind,
                        path == null ? null : const ImageEdit.remove(),
                      ),
                child: Text('Quitar ${label.toLowerCase()}'),
              ),
          ],
        ),
      ],
    );
  }
}
