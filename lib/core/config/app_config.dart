class AppConfig {
  static const String appName = 'CountMarble';
  static const String appVersion = '1.0.5';
  static const int versionCode = 6;

  // Target Supabase Backend
  static const String supabaseUrl = 'https://tzhxoutkaaeluewrazri.supabase.co';
  // Inject via --dart-define=SUPABASE_ANON_KEY=your_key at build time
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'REPLACE_WITH_YOUR_SUPABASE_ANON_KEY',
  );

  // Paired Ed25519 PUBLIC key (Safe to embed — can ONLY verify, NEVER generate keys!)
  static const String ed25519PublicKeyHex = '3a2a996c01990c06bebe31da16f046e2144cdb2b712fd951ee07d727793e920c';

  static const int trialDays = 7;
  static const int maxLinkedDevices = 10;
  static const String githubRepoUrl = 'https://github.com/emontal303-rgb/CountMarble.git';
}
