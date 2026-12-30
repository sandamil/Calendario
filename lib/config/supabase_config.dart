/// Public client configuration for the Calendario Supabase project.
/// The publishable key is intended for mobile/web clients; access is enforced by RLS.
bool supabaseInitialized = false;

abstract final class SupabaseConfig {
  static const url = 'https://pwxvpehlzqfoeitwpidr.supabase.co';
  static const publishableKey =
      'sb_publishable_6d10fwFAJJ-mRI3k0IeF8A_byo2LjH1';
}

const plannerCloud = bool.fromEnvironment('PLANNER_CLOUD', defaultValue: true);
const plannerEndpoint = '${SupabaseConfig.url}/rest/v1/rpc/planner_device';
const plannerPublicKey =
    'BHGux3GBYhNTvKYX-4JK5kjD-oVgxI_zsXoAEfbalq_RPzvRTFNy0o2WpBM5mYiaTarYqh8ToGHIKDb0BpFCgPE';
