import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase Configuration
/// Update these values with your actual Supabase project credentials
class SupabaseConfig {
  // Supabase project URL
  static const String supabaseUrl = 'https://nrfulbczjmhzccudkpmi.supabase.co';
  
  // Supabase anon key
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5yZnVsYmN6am1oemNjdWRrcG1pIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjU2ODc3NzIsImV4cCI6MjA4MTI2Mzc3Mn0.o5cW5RWLprQyIjJcUOAHjW5DEQK8OUklleH2t8bDjso';
  
  /// Initialize Supabase
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
  }
  
  /// Get Supabase client instance
  static SupabaseClient get client => Supabase.instance.client;
  
  /// Check if credentials are configured
  static bool get isConfigured => 
    supabaseUrl != 'YOUR_SUPABASE_URL' && 
    supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY';
}
