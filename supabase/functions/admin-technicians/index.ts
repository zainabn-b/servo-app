import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  const respond = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
    status, headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
  if (request.method !== 'POST') return respond({ error: 'Method not allowed' }, 405);

  const url = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !anonKey || !serviceKey) return respond({ error: 'Function secrets are not configured' }, 500);
  const authorization = request.headers.get('Authorization');
  if (!authorization) return respond({ error: 'Sign in as an admin first' }, 401);

  const caller = createClient(url, anonKey, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false } });
  const adminDb = createClient(url, serviceKey, { auth: { persistSession: false } });
  const { data: authData, error: authError } = await caller.auth.getUser();
  if (authError || !authData.user) return respond({ error: 'Invalid session' }, 401);
  const adminId = authData.user.id;
  const { data: profile } = await adminDb.from('profiles').select('role').eq('id', adminId).maybeSingle();
  const { data: controls } = await adminDb.from('account_controls').select('is_disabled').eq('profile_id', adminId).maybeSingle();
  if (profile?.role !== 'admin' || controls?.is_disabled) return respond({ error: 'Active admin access required' }, 403);

  try {
    const body = await request.json();
    const action = body.action;
    if (action === 'invite') {
      const name = String(body.name ?? '').trim();
      const email = String(body.email ?? '').trim().toLowerCase();
      const whatsapp = String(body.whatsapp ?? '').trim();
      const city = String(body.city ?? '').trim();
      const area = String(body.area ?? '').trim();
      if (!name || name.length > 120 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
          !whatsapp || whatsapp.length > 40 || !city || city.length > 100 || !area || area.length > 120) {
        return respond({ error: 'Enter a valid name, email, phone, city, and area.' }, 400);
      }
      const { data, error } = await adminDb.auth.admin.inviteUserByEmail(email, {
        data: { name, whatsapp, city, area, role: 'professional' },
        ...(Deno.env.get('SERVO_AUTH_REDIRECT_URL')
          ? { redirectTo: Deno.env.get('SERVO_AUTH_REDIRECT_URL') }
          : {}),
      });
      if (error) return respond({ error: error.message }, 400);
      return respond({ profile_id: data.user.id, invited: true });
    }
    const profileId = String(body.profile_id ?? '');
    if (!profileId || profileId === adminId) return respond({ error: 'A valid technician profile is required' }, 400);
    const { data: target } = await adminDb.from('profiles').select('role').eq('id', profileId).maybeSingle();
    if (target?.role !== 'professional') return respond({ error: 'Technician not found' }, 404);

    if (action === 'update') {
      const name = String(body.name ?? '').trim();
      if (!name) return respond({ error: 'Technician name is required' }, 400);
      const price = body.base_price === '' || body.base_price == null ? null : Number(body.base_price);
      if (price !== null && (!Number.isFinite(price) || price < 0)) return respond({ error: 'Starting price must be zero or greater' }, 400);
      const city = String(body.city ?? '').trim();
      const area = String(body.area ?? '').trim();
      if (city.length > 100 || area.length > 120) return respond({ error: 'City or area is too long.' }, 400);
      const { error } = await adminDb.from('profiles').update({ name, whatsapp: String(body.whatsapp ?? '').trim() || null, city: city || null, area: area || null }).eq('id', profileId);
      if (error) return respond({ error: error.message }, 400);
      const { error: priceError } = await adminDb.from('professionals').update({ base_price: price }).eq('profile_id', profileId);
      if (priceError) return respond({ error: priceError.message }, 400);
      return respond({ ok: true });
    }
    if (action === 'delete') {
      // Keep orders and service history intact; revoke sign-in and mark the account disabled.
      const { error: banError } = await adminDb.auth.admin.updateUserById(profileId, { ban_duration: '876000h' });
      if (banError) return respond({ error: banError.message }, 400);
      const { error } = await adminDb.from('account_controls').update({ is_disabled: true, disabled_at: new Date().toISOString(), disabled_by: adminId }).eq('profile_id', profileId);
      if (error) return respond({ error: error.message }, 400);
      return respond({ ok: true });
    }
    return respond({ error: 'Unknown action' }, 400);
  } catch (error) {
    return respond({ error: error instanceof Error ? error.message : 'Unexpected error' }, 400);
  }
});
