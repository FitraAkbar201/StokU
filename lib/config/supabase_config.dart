class SupabaseConfig {
  static const String projectUrl = String.fromEnvironment('SUPABASE_URL');

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static void validate() {
    if (projectUrl.isEmpty || publishableKey.isEmpty) {
      throw Exception(
        'Konfigurasi Supabase belum tersedia. '
        'Periksa SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY.',
      );
    }

    final uri = Uri.tryParse(projectUrl);

    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        !uri.host.endsWith('.supabase.co')) {
      throw Exception(
        'SUPABASE_URL tidak valid. '
        'Gunakan URL proyek Supabase yang benar.',
      );
    }

    if (!publishableKey.startsWith('sb_publishable_')) {
      throw Exception(
        'SUPABASE_PUBLISHABLE_KEY tidak valid. '
        'Gunakan publishable key dari pengaturan API Supabase.',
      );
    }
  }
}
