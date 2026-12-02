import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import { corsHeaders, jsonResponse, requireAuth } from '../_shared/cors.ts';

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const auth = await requireAuth(req);
  if ('error' in auth) return auth.error;
  const { user, adminClient } = auth;

  // 1. Delete private body photos from storage bucket
  const { data: files } = await adminClient.storage
    .from('body-photos')
    .list(user.id, { limit: 100 });

  if (files && files.length > 0) {
    const paths = files.map((f) => `${user.id}/${f.name}`);
    await adminClient.storage.from('body-photos').remove(paths);
  }

  // 2. Delete auth user (ON DELETE CASCADE removes profile, measurements, photos, products, charts, recommendations, history)
  const { error: deleteErr } = await adminClient.auth.admin.deleteUser(user.id);
  if (deleteErr) {
    return jsonResponse({ error: `Failed to delete user account: ${deleteErr.message}` }, 500);
  }

  return jsonResponse({ deleted: true });
});
