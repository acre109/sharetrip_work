import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (request: Request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const authorization = request.headers.get('Authorization');
    if (!authorization) return json({ error: 'Sign in before requesting a ride.' }, 401);

    const authClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await authClient.auth.getUser();
    if (userError || !userData.user) return json({ error: 'Your session is invalid or expired.' }, 401);

    const body = await request.json();
    const requiredText = ['pickup_address', 'destination_address', 'vehicle_type'];
    for (const field of requiredText) {
      if (typeof body[field] !== 'string' || body[field].trim().length === 0) {
        return json({ error: `Missing ${field}.` }, 400);
      }
    }
    const numbers = [body.pickup_latitude, body.pickup_longitude, body.destination_latitude, body.destination_longitude];
    if (!numbers.every((value) => typeof value === 'number' && Number.isFinite(value))) {
      return json({ error: 'Both pickup and destination map pins are required.' }, 400);
    }
    if (!Number.isInteger(body.passenger_count) || body.passenger_count < 1 || body.passenger_count > 10) {
      return json({ error: 'Passenger count must be between 1 and 10.' }, 400);
    }

    // OSRM returns road-route distance, unlike straight-line GPS distance.
    // For production, replace the public demo endpoint with a managed routing provider.
    const routingBase = Deno.env.get('ROUTING_BASE_URL') ?? 'https://router.project-osrm.org';
    const coordinates = `${body.pickup_longitude},${body.pickup_latitude};${body.destination_longitude},${body.destination_latitude}`;
    const routeResponse = await fetch(`${routingBase}/route/v1/driving/${coordinates}?overview=false&alternatives=false&steps=false`);
    if (!routeResponse.ok) return json({ error: 'The route service is temporarily unavailable.' }, 502);
    const routeData = await routeResponse.json();
    const meters = routeData?.routes?.[0]?.distance;
    if (routeData?.code !== 'Ok' || typeof meters !== 'number' || meters <= 0) {
      return json({ error: 'No road route could be found between those map pins.' }, 422);
    }

    const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await serviceClient.rpc('create_ride_request', {
      p_student_id: userData.user.id,
      p_pickup_address: body.pickup_address.trim(),
      p_pickup_latitude: body.pickup_latitude,
      p_pickup_longitude: body.pickup_longitude,
      p_destination_address: body.destination_address.trim(),
      p_destination_latitude: body.destination_latitude,
      p_destination_longitude: body.destination_longitude,
      p_route_distance_km: meters / 1000,
      p_vehicle_type: body.vehicle_type,
      p_passenger_count: body.passenger_count,
    });
    if (error) return json({ error: error.message }, 400);
    return json(data, 200);
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : 'Unexpected server error.' }, 500);
  }
});

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}
