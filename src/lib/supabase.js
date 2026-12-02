// ═══════════════════════════════════════════════════════════════
// SUPABASE CLIENT CONFIGURATION
// ═══════════════════════════════════════════════════════════════
//
// Setup:
// 1. Create a Supabase project at https://supabase.com
// 2. Run the SQL migration in supabase/migrations/001_schema.sql
// 3. Copy your project URL and anon key from Settings > API
// 4. Set environment variables or update the values below
//
// ═══════════════════════════════════════════════════════════════

import { createClient } from '@supabase/supabase-js';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;
const configured = !!supabaseUrl && /^https?:\/\//.test(supabaseUrl) && !!supabaseAnonKey;
// A missing deployment setting must never silently sign visitors into fake accounts.
export const isDemo = !configured && import.meta.env.DEV;
export const configurationMissing = !configured && !isDemo;

export const supabase = createClient(configured ? supabaseUrl : 'http://127.0.0.1:54321', configured ? supabaseAnonKey : 'local-demo-only', {
  auth: { autoRefreshToken: configured, persistSession: configured, detectSessionInUrl: configured },
  realtime: { params: { eventsPerSecond: 10 } },
});

// Helper to get public URL for storage
export function getStorageUrl(bucket, path) {
  const { data } = supabase.storage.from(bucket).getPublicUrl(path);
  return data?.publicUrl;
}

export default supabase;
