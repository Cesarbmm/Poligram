import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/ui.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => const FeatureState(
    'Notificaciones',
    'El historial de avisos estará disponible en una próxima fase.',
    icon: Icons.notifications_outlined,
  );
}
