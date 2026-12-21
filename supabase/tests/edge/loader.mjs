// Node module hook: maps the Deno-style `npm:@supabase/supabase-js@2` import
// used by the Edge Functions to the local fake client in this folder.
const fakeUrl = new URL('./fake-supabase-js.mjs', import.meta.url).href;

export async function resolve(specifier, context, nextResolve) {
  if (specifier.startsWith('npm:@supabase/supabase-js')) {
    return { url: fakeUrl, shortCircuit: true };
  }
  return nextResolve(specifier, context);
}
