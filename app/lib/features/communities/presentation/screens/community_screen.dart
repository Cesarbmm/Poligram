import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(Space.lg),
    children: [
      const FeatureState(
        'Comunidades y eventos',
        'El directorio de grupos y la agenda estarán disponibles en una próxima fase.',
        icon: Icons.groups_outlined,
      ),
      Card(
        child: ListTile(
          title: const Text('Marketplace'),
          leading: const Icon(Icons.storefront_outlined),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/marketplace'),
        ),
      ),
    ],
  );
}
