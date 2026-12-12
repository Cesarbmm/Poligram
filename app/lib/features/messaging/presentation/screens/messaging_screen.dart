import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/ui.dart';

class MessagingScreen extends StatelessWidget {
  const MessagingScreen({super.key});

  @override
  Widget build(BuildContext context) => const FeatureState(
    'Mensajes',
    'Las conversaciones en la app estarán disponibles en una próxima fase.',
    icon: Icons.chat_outlined,
  );
}
