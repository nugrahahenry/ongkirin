// Stand-in for @supabase/supabase-js inside Edge Functions under test.
// The runtime (runtime.mjs) installs the real implementation on globalThis.
export function createClient(url, key, options) {
  const factory = globalThis.__ONGKIRIN_TEST__?.createClient;
  if (!factory) throw new Error('test runtime not installed');
  return factory(url, key, options);
}
