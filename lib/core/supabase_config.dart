/// Client-safe Supabase configuration. Never place the server secret key here.
class SupabaseConfig {
  const SupabaseConfig._();

  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xiytslnscinehqvczxux.supabase.co',
  );

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get isConfigured =>
      publishableKey.isNotEmpty &&
      !publishableKey.startsWith('sb_secret_') &&
      Uri.tryParse(url)?.scheme == 'https';
}
