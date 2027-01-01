import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/community_repository.dart';

String communityKindLabel(CommunityKind kind) => switch (kind) {
  CommunityKind.academic => 'Académica',
  CommunityKind.sports => 'Deportes',
  CommunityKind.reading => 'Lectura',
  CommunityKind.culture => 'Cultura',
  CommunityKind.marketplace => 'Marketplace',
};

IconData communityKindIcon(CommunityKind kind) => switch (kind) {
  CommunityKind.academic => Icons.school_outlined,
  CommunityKind.sports => Icons.sports_soccer_outlined,
  CommunityKind.reading => Icons.menu_book_outlined,
  CommunityKind.culture => Icons.palette_outlined,
  CommunityKind.marketplace => Icons.storefront_outlined,
};

String communityVisibilityLabel(CommunityVisibility visibility) =>
    switch (visibility) {
      CommunityVisibility.institution => 'Comunidad EPN',
      CommunityVisibility.members => 'Privada',
    };

String membershipRoleLabel(MembershipRole role) => switch (role) {
  MembershipRole.owner => 'Administración',
  MembershipRole.moderator => 'Moderación',
  MembershipRole.member => 'Miembro',
};

String communityErrorMessage(Object error) {
  if (error is ArgumentError && error.message != null) {
    return error.message.toString();
  }
  if (error is PostgrestException) {
    final msg = error.message.toLowerCase();
    if (error.code == '22023') {
      if (msg.contains('administración')) {
        return 'Transfiere la administración antes de realizar esta acción.';
      }
      if (msg.contains('letras o números')) {
        return 'El nombre debe incluir al menos dos letras o números.';
      }
      return 'Revisa los datos ingresados.';
    }
    if (error.code == '42501') {
      if (msg.contains('privada')) {
        return 'Esta comunidad es privada y requiere invitación.';
      }
      if (msg.contains('administra')) {
        return 'Solo quien administra la comunidad puede realizar este cambio.';
      }
      return 'No tienes acceso para realizar esta acción.';
    }
    if (error.code == 'P0002') {
      return 'Ese miembro ya no está disponible.';
    }
  }
  return 'No pudimos completar la acción. Revisa tu conexión e inténtalo de nuevo.';
}
