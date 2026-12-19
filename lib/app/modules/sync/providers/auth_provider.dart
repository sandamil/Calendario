import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../config/supabase_config.dart';
import '../services/supabase_sync_service.dart';

/// Usuario de Supabase con sesión iniciada, o null si no la hay.
///
/// No se toca Supabase.instance si la inicialización falló al arrancar
/// ([supabaseInitialized] false): en ese caso siempre vale null.
final authUserProvider = StreamProvider<User?>((ref) {
  if (!supabaseInitialized) {
    return Stream<User?>.value(null);
  }
  return SupabaseSyncService.instance.authStateChanges;
});
