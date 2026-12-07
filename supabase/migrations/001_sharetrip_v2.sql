-- ShareTrip 2.0 database foundation
-- Run this in a NEW Supabase project's SQL Editor.
-- Tariff rows are intentionally not seeded: enter the rates approved by the study/panel.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'student' check (role in ('student', 'driver', 'admin')),
  full_name text not null default '',
  contact_number text,
  course text,
  home_pickup_address text,
  home_latitude double precision,
  home_longitude double precision,
  license_number text,
  vehicle_type text check (vehicle_type is null or vehicle_type in ('Motorcycle', 'Tricycle', 'Shuttle')),
  vehicle_capacity integer not null default 1 check (vehicle_capacity > 0),
  plate_number text,
  make_model text,
  vehicle_color text,
  is_verified boolean not null default false,
  is_online boolean not null default false,
  last_latitude double precision,
  last_longitude double precision,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tariff_rules (
  id uuid primary key default gen_random_uuid(),
  vehicle_type text not null unique check (vehicle_type in ('Motorcycle', 'Tricycle', 'Shuttle')),
  base_fare numeric(10,2) not null check (base_fare >= 0),
  included_km numeric(8,2) not null default 0 check (included_km >= 0),
  per_km_rate numeric(10,2) not null check (per_km_rate >= 0),
  extra_passenger_fee numeric(10,2) not null default 0 check (extra_passenger_fee >= 0),
  fuel_efficiency_km_per_liter numeric(8,2) not null default 0 check (fuel_efficiency_km_per_liter >= 0),
  fuel_price_per_liter numeric(10,2) not null default 0 check (fuel_price_per_liter >= 0),
  is_active boolean not null default false,
  updated_by uuid references public.profiles(id),
  updated_at timestamptz not null default now()
);

create table if not exists public.ride_requests (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id),
  assigned_driver_id uuid references public.profiles(id),
  pickup_address text not null,
  pickup_latitude double precision not null,
  pickup_longitude double precision not null,
  destination_address text not null,
  destination_latitude double precision not null,
  destination_longitude double precision not null,
  vehicle_type text not null check (vehicle_type in ('Motorcycle', 'Tricycle', 'Shuttle')),
  passenger_count integer not null check (passenger_count between 1 and 10),
  distance_km numeric(8,2) not null,
  fare_total numeric(10,2) not null,
  estimated_fuel_saved_liters numeric(10,3) not null default 0,
  estimated_fuel_saved_pesos numeric(10,2) not null default 0,
  status text not null default 'searching' check (status in (
    'searching', 'pending', 'accepted', 'driver_en_route', 'arrived',
    'boarding_confirmed', 'in_progress', 'completed', 'cancelled', 'no_driver'
  )),
  student_confirmed_boarding_at timestamptz,
  accepted_at timestamptz,
  started_at timestamptz,
  completed_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists ride_requests_student_status_idx
  on public.ride_requests(student_id, status, created_at desc);
create index if not exists ride_requests_driver_status_idx
  on public.ride_requests(assigned_driver_id, status, created_at desc);
create unique index if not exists one_active_booking_per_student
  on public.ride_requests(student_id)
  where status in ('searching','pending','accepted','driver_en_route','arrived','boarding_confirmed','in_progress');

create table if not exists public.driver_dispatches (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.ride_requests(id) on delete cascade,
  driver_id uuid not null references public.profiles(id),
  status text not null default 'offered' check (status in ('offered', 'accepted', 'rejected', 'expired', 'cancelled')),
  offered_at timestamptz not null default now(),
  expires_at timestamptz not null,
  responded_at timestamptz,
  unique(request_id, driver_id)
);
create index if not exists driver_dispatches_driver_status_idx
  on public.driver_dispatches(driver_id, status, expires_at);

create table if not exists public.ride_ratings (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.ride_requests(id) on delete cascade,
  reviewer_id uuid not null references public.profiles(id),
  reviewee_id uuid not null references public.profiles(id),
  stars integer not null check (stars between 1 and 5),
  comment text,
  created_at timestamptz not null default now(),
  unique(request_id, reviewer_id)
);

-- Create a profile automatically from the metadata collected during registration.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (
    id, role, full_name, contact_number, course,
    home_pickup_address, home_latitude, home_longitude,
    license_number, vehicle_type, vehicle_capacity,
    plate_number, make_model, vehicle_color
  ) values (
    new.id,
    case when new.raw_user_meta_data->>'role' in ('student', 'driver')
      then new.raw_user_meta_data->>'role' else 'student' end,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    new.raw_user_meta_data->>'contact_number',
    new.raw_user_meta_data->>'course',
    new.raw_user_meta_data->>'home_pickup_address',
    nullif(new.raw_user_meta_data->>'home_latitude', '')::double precision,
    nullif(new.raw_user_meta_data->>'home_longitude', '')::double precision,
    new.raw_user_meta_data->>'license_number',
    nullif(new.raw_user_meta_data->>'vehicle_type', ''),
    coalesce(nullif(new.raw_user_meta_data->>'vehicle_capacity', '')::integer, 1),
    new.raw_user_meta_data->>'plate_number',
    new.raw_user_meta_data->>'make_model',
    new.raw_user_meta_data->>'vehicle_color'
  ) on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_sharetrip on auth.users;
create trigger on_auth_user_created_sharetrip
after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.sharetrip_distance_km(
  lat1 double precision, lon1 double precision,
  lat2 double precision, lon2 double precision
) returns double precision
language sql immutable as $$
  select 6371 * 2 * asin(sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2) +
    cos(radians(lat1)) * cos(radians(lat2)) *
    power(sin(radians(lon2 - lon1) / 2), 2)
  ));
$$;

-- Offers the request to the nearest eligible driver who has not already received it.
create or replace function public.dispatch_next_driver(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_request public.ride_requests%rowtype;
  v_driver public.profiles%rowtype;
  v_dispatch_id uuid;
begin
  select * into v_request from public.ride_requests
  where id = p_request_id for update;
  if not found or v_request.status in ('accepted','driver_en_route','arrived','boarding_confirmed','in_progress','completed','cancelled') then
    return jsonb_build_object('dispatched', false, 'reason', 'request_not_searchable');
  end if;

  select p.* into v_driver
  from public.profiles p
  where p.role = 'driver'
    and p.is_online = true
    and p.is_verified = true
    and p.updated_at > now() - interval '1 minute'
    and p.vehicle_type = v_request.vehicle_type
    and p.vehicle_capacity >= v_request.passenger_count
    and p.last_latitude is not null and p.last_longitude is not null
    and not exists (select 1 from public.ride_requests active_request
      where active_request.assigned_driver_id = p.id
        and active_request.status in ('accepted','driver_en_route','arrived','boarding_confirmed','in_progress'))
    and not exists (select 1 from public.driver_dispatches open_dispatch
      where open_dispatch.driver_id = p.id and open_dispatch.status = 'offered' and open_dispatch.expires_at > now())
    and not exists (
      select 1 from public.driver_dispatches d
      where d.request_id = p_request_id and d.driver_id = p.id
    )
  order by public.sharetrip_distance_km(
    p.last_latitude, p.last_longitude,
    v_request.pickup_latitude, v_request.pickup_longitude
  ) asc
  limit 1
  for update of p skip locked;

  if not found then
    update public.ride_requests set status = 'no_driver', updated_at = now()
    where id = p_request_id;
    return jsonb_build_object('dispatched', false, 'reason', 'no_eligible_driver');
  end if;

  insert into public.driver_dispatches(request_id, driver_id, expires_at)
  values (p_request_id, v_driver.id, now() + interval '20 seconds')
  returning id into v_dispatch_id;

  update public.ride_requests set status = 'searching', updated_at = now()
  where id = p_request_id;

  return jsonb_build_object('dispatched', true, 'dispatch_id', v_dispatch_id, 'driver_id', v_driver.id);
end;
$$;

create or replace function public.create_ride_request(
  p_student_id uuid,
  p_pickup_address text,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_destination_address text,
  p_destination_latitude double precision,
  p_destination_longitude double precision,
  p_route_distance_km double precision,
  p_vehicle_type text,
  p_passenger_count integer
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := p_student_id;
  v_tariff public.tariff_rules%rowtype;
  v_distance double precision;
  v_fare numeric(10,2);
  v_fuel_liters numeric(10,3);
  v_fuel_pesos numeric(10,2);
  v_request_id uuid;
  v_dispatch jsonb;
begin
  if auth.role() <> 'service_role' then raise exception 'Ride requests must be created through the authenticated routing function.'; end if;
  if v_user is null then raise exception 'You must be logged in.'; end if;
  if p_route_distance_km is null or p_route_distance_km <= 0 then raise exception 'A valid road route distance is required.'; end if;
  if not exists (select 1 from public.profiles where id = v_user and role = 'student') then raise exception 'Student account required.'; end if;
  if p_passenger_count < 1 or p_passenger_count > 10 then raise exception 'Invalid passenger count.'; end if;
  if p_vehicle_type not in ('Motorcycle','Tricycle','Shuttle') then raise exception 'Unsupported vehicle type.'; end if;
  if exists (select 1 from public.ride_requests r where r.student_id = v_user
    and r.status in ('searching','pending','accepted','driver_en_route','arrived','boarding_confirmed','in_progress')) then
    raise exception 'You already have a pending or active booking.';
  end if;

  select * into v_tariff from public.tariff_rules
  where vehicle_type = p_vehicle_type and is_active = true;
  if not found then raise exception 'No active approved tariff is configured for this vehicle.'; end if;

  v_distance := p_route_distance_km;
  v_fare := round((v_tariff.base_fare +
    greatest(v_distance - v_tariff.included_km::double precision, 0) * v_tariff.per_km_rate +
    greatest(p_passenger_count - 1, 0) * v_tariff.extra_passenger_fee)::numeric, 2);
  if v_tariff.fuel_efficiency_km_per_liter > 0 then
    v_fuel_liters := round((v_distance * greatest(p_passenger_count - 1, 0) / v_tariff.fuel_efficiency_km_per_liter)::numeric, 3);
    v_fuel_pesos := round((v_fuel_liters * v_tariff.fuel_price_per_liter)::numeric, 2);
  else
    v_fuel_liters := 0;
    v_fuel_pesos := 0;
  end if;

  insert into public.ride_requests (
    student_id, pickup_address, pickup_latitude, pickup_longitude,
    destination_address, destination_latitude, destination_longitude,
    vehicle_type, passenger_count, distance_km, fare_total,
    estimated_fuel_saved_liters, estimated_fuel_saved_pesos, status
  ) values (
    v_user, p_pickup_address, p_pickup_latitude, p_pickup_longitude,
    p_destination_address, p_destination_latitude, p_destination_longitude,
    p_vehicle_type, p_passenger_count, round(v_distance::numeric, 2), v_fare,
    v_fuel_liters, v_fuel_pesos, 'searching'
  ) returning id into v_request_id;

  v_dispatch := public.dispatch_next_driver(v_request_id);
  return jsonb_build_object(
    'request_id', v_request_id,
    'distance_km', round(v_distance::numeric, 2),
    'fare_total', v_fare,
    'estimated_fuel_saved_liters', v_fuel_liters,
    'estimated_fuel_saved_pesos', v_fuel_pesos,
    'dispatch', v_dispatch
  );
end;
$$;

create or replace function public.respond_to_dispatch(p_dispatch_id uuid, p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_dispatch public.driver_dispatches%rowtype;
  v_request public.ride_requests%rowtype;
begin
  if not exists (select 1 from public.profiles where id = auth.uid() and role = 'driver' and is_verified = true) then
    raise exception 'Verified driver account required.';
  end if;
  select * into v_dispatch from public.driver_dispatches
  where id = p_dispatch_id and driver_id = auth.uid() for update;
  if not found then raise exception 'Request not found.'; end if;
  if v_dispatch.status <> 'offered' or v_dispatch.expires_at <= now() then
    raise exception 'This request has expired.';
  end if;
  select * into v_request from public.ride_requests where id = v_dispatch.request_id for update;
  if v_request.status not in ('searching','pending') then raise exception 'This ride is no longer available.'; end if;

  if p_accept then
    if exists (select 1 from public.ride_requests active_request where active_request.assigned_driver_id = auth.uid()
      and active_request.status in ('accepted','driver_en_route','arrived','boarding_confirmed','in_progress')) then
      raise exception 'You already have an active ride.';
    end if;
    update public.driver_dispatches set status = 'accepted', responded_at = now() where id = p_dispatch_id;
    update public.driver_dispatches set status = 'cancelled', responded_at = now()
      where request_id = v_request.id and id <> p_dispatch_id and status = 'offered';
    update public.ride_requests set assigned_driver_id = auth.uid(), status = 'accepted', accepted_at = now(), updated_at = now()
      where id = v_request.id;
    return jsonb_build_object('accepted', true, 'request_id', v_request.id);
  end if;

  update public.driver_dispatches set status = 'rejected', responded_at = now() where id = p_dispatch_id;
  return public.dispatch_next_driver(v_request.id);
end;
$$;

-- Call this function on a server-side schedule every few seconds to move past timed-out drivers.
create or replace function public.expire_driver_dispatches()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row record;
  v_count integer := 0;
begin
  for v_row in
    select d.id, d.request_id from public.driver_dispatches d
    join public.ride_requests r on r.id = d.request_id
    where d.status = 'offered' and d.expires_at <= now() and r.status in ('searching','pending')
    for update of d skip locked
  loop
    update public.driver_dispatches set status = 'expired' where id = v_row.id;
    perform public.dispatch_next_driver(v_row.request_id);
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

create or replace function public.advance_expired_dispatch(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_request public.ride_requests%rowtype; v_expired integer;
begin
  select * into v_request from public.ride_requests
  where id = p_request_id and student_id = auth.uid();
  if not found then raise exception 'Booking not found.'; end if;
  if v_request.status not in ('searching','pending') then
    return jsonb_build_object('advanced', false, 'reason', 'request_not_searching');
  end if;
  update public.driver_dispatches set status = 'expired'
  where request_id = p_request_id and status = 'offered' and expires_at <= now();
  get diagnostics v_expired = row_count;
  if v_expired > 0 then
    return public.dispatch_next_driver(p_request_id);
  end if;
  return jsonb_build_object('advanced', false, 'reason', 'no_expired_offer');
end;
$$;

create or replace function public.set_driver_presence(
  p_is_online boolean,
  p_latitude double precision default null,
  p_longitude double precision default null
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_is_online and not exists (select 1 from public.profiles where id = auth.uid() and role = 'driver' and is_verified = true) then
    raise exception 'Your driver account must be verified before going online.';
  end if;
  update public.profiles set is_online = p_is_online,
    last_latitude = coalesce(p_latitude, last_latitude),
    last_longitude = coalesce(p_longitude, last_longitude),
    updated_at = now()
  where id = auth.uid() and role = 'driver';
  if not found then raise exception 'Driver profile not found.'; end if;
end;
$$;

create or replace function public.student_confirm_boarding(p_request_id uuid)
returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.ride_requests set status = 'boarding_confirmed',
    student_confirmed_boarding_at = now(), updated_at = now()
  where id = p_request_id and student_id = auth.uid() and status = 'arrived';
  if not found then raise exception 'The driver has not marked arrival or this booking is not yours.'; end if;
end;
$$;

create or replace function public.driver_update_ride_status(p_request_id uuid, p_new_status text)
returns void
language plpgsql security definer set search_path = public as $$
declare v_request public.ride_requests%rowtype;
begin
  select * into v_request from public.ride_requests
  where id = p_request_id and assigned_driver_id = auth.uid() for update;
  if not found then raise exception 'Ride not found.'; end if;

  if p_new_status = 'driver_en_route' and v_request.status = 'accepted' then
    update public.ride_requests set status = p_new_status, updated_at = now() where id = p_request_id;
  elsif p_new_status = 'arrived' and v_request.status = 'driver_en_route' then
    update public.ride_requests set status = p_new_status, updated_at = now() where id = p_request_id;
  elsif p_new_status = 'in_progress' and v_request.status = 'boarding_confirmed'
    and v_request.student_confirmed_boarding_at is not null then
    update public.ride_requests set status = p_new_status, started_at = now(), updated_at = now() where id = p_request_id;
  elsif p_new_status = 'completed' and v_request.status = 'in_progress' then
    update public.ride_requests set status = p_new_status, completed_at = now(), updated_at = now() where id = p_request_id;
  else
    raise exception 'That ride status transition is not allowed.';
  end if;
end;
$$;

create or replace function public.driver_cancel_ride_request(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_request public.ride_requests%rowtype;
begin
  select * into v_request from public.ride_requests
  where id = p_request_id and assigned_driver_id = auth.uid();
  if not found then raise exception 'Ride not found.'; end if;
  if v_request.status not in ('accepted','driver_en_route','arrived') then
    raise exception 'This ride can no longer be cancelled by the driver.';
  end if;
  update public.driver_dispatches set status = 'cancelled', responded_at = now()
  where request_id = p_request_id and driver_id = auth.uid() and status = 'accepted';
  update public.ride_requests set assigned_driver_id = null, status = 'searching', updated_at = now()
  where id = p_request_id and assigned_driver_id = auth.uid()
    and status in ('accepted','driver_en_route','arrived');
  if not found then raise exception 'This ride is no longer assigned to you.'; end if;
  return public.dispatch_next_driver(p_request_id);
end;
$$;

create or replace function public.cancel_ride_request(p_request_id uuid)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.ride_requests where id = p_request_id and student_id = auth.uid()
    and status in ('searching','pending','accepted','driver_en_route','arrived','no_driver')) then
    raise exception 'This booking cannot be cancelled.';
  end if;
  update public.driver_dispatches set status = 'cancelled'
  where request_id = p_request_id and status in ('offered','accepted');
  update public.ride_requests set status = 'cancelled', cancelled_at = now(), updated_at = now()
  where id = p_request_id and student_id = auth.uid()
    and status in ('searching','pending','accepted','driver_en_route','arrived','no_driver');
  if not found then raise exception 'This booking can no longer be cancelled.'; end if;
end;
$$;

create or replace function public.submit_ride_rating(
  p_request_id uuid, p_stars integer, p_comment text default null
) returns void
language plpgsql security definer set search_path = public as $$
declare v_request public.ride_requests%rowtype; v_reviewee uuid;
begin
  select * into v_request from public.ride_requests
  where id = p_request_id and status = 'completed';
  if not found then raise exception 'Only completed rides can be rated.'; end if;
  if auth.uid() = v_request.student_id then v_reviewee := v_request.assigned_driver_id;
  elsif auth.uid() = v_request.assigned_driver_id then v_reviewee := v_request.student_id;
  else raise exception 'You were not part of this ride.';
  end if;
  insert into public.ride_ratings(request_id, reviewer_id, reviewee_id, stars, comment)
  values (p_request_id, auth.uid(), v_reviewee, p_stars, p_comment);
end;
$$;

create or replace function public.get_course_analytics(p_start_date date default null, p_end_date date default null)
returns table(course text, total_bookings bigint, completed_rides bigint, cancelled_rides bigint, active_students bigint)
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid() and role = 'admin') then
    raise exception 'Admin access required.';
  end if;
  return query
  select coalesce(p.course, 'Unspecified') as course,
    count(r.id) as total_bookings,
    count(r.id) filter (where r.status = 'completed') as completed_rides,
    count(r.id) filter (where r.status = 'cancelled') as cancelled_rides,
    count(distinct r.student_id) as active_students
  from public.profiles p
  left join public.ride_requests r on r.student_id = p.id
    and (p_start_date is null or r.created_at >= p_start_date::timestamptz)
    and (p_end_date is null or r.created_at < (p_end_date + 1)::timestamptz)
  where p.role = 'student'
  group by p.course
  order by total_bookings desc;
end;
$$;

create or replace function public.update_driver_vehicle(
  p_vehicle_type text,
  p_vehicle_capacity integer,
  p_plate_number text,
  p_make_model text,
  p_vehicle_color text
) returns void language plpgsql security definer set search_path = public as $$
begin
  if p_vehicle_type not in ('Motorcycle','Tricycle','Shuttle') or p_vehicle_capacity < 1 or p_vehicle_capacity > 10 then
    raise exception 'Invalid vehicle details.';
  end if;
  update public.profiles set vehicle_type = p_vehicle_type,
    vehicle_capacity = p_vehicle_capacity, plate_number = p_plate_number,
    make_model = p_make_model, vehicle_color = p_vehicle_color,
    is_verified = false, is_online = false, updated_at = now()
  where id = auth.uid() and role = 'driver';
  if not found then raise exception 'Driver account required.'; end if;
end;
$$;

create or replace function public.admin_set_driver_verified(p_driver_id uuid, p_verified boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid() and role = 'admin') then
    raise exception 'Admin access required.';
  end if;
  update public.profiles set is_verified = p_verified,
    is_online = case when p_verified then is_online else false end, updated_at = now()
  where id = p_driver_id and role = 'driver';
end;
$$;

create or replace function public.admin_list_drivers()
returns table(id uuid, full_name text, contact_number text, vehicle_type text, vehicle_capacity integer, plate_number text, make_model text, is_verified boolean)
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid() and role = 'admin') then
    raise exception 'Admin access required.';
  end if;
  return query select p.id, p.full_name, p.contact_number, p.vehicle_type,
    p.vehicle_capacity, p.plate_number, p.make_model, p.is_verified
  from public.profiles p where p.role = 'driver' order by p.created_at desc;
end;
$$;


create or replace function public.prevent_self_role_change()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() = old.id and new.role is distinct from old.role then
    raise exception 'Account roles can only be changed by an administrator.';
  end if;
  return new;
end;
$$;
drop trigger if exists protect_profile_role on public.profiles;
create trigger protect_profile_role before update on public.profiles
for each row execute procedure public.prevent_self_role_change();

-- RLS
alter table public.profiles enable row level security;
alter table public.tariff_rules enable row level security;
alter table public.ride_requests enable row level security;
alter table public.driver_dispatches enable row level security;
alter table public.ride_ratings enable row level security;

create or replace function public.can_view_sharetrip_profile(p_profile_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select p_profile_id = auth.uid()
    or exists (select 1 from public.profiles me where me.id = auth.uid() and me.role = 'admin')
    or exists (select 1 from public.ride_requests r where
      (r.student_id = auth.uid() and r.assigned_driver_id = p_profile_id)
      or (r.assigned_driver_id = auth.uid() and r.student_id = p_profile_id))
    or exists (select 1 from public.driver_dispatches d join public.ride_requests r on r.id = d.request_id
      where d.driver_id = auth.uid() and d.status = 'offered' and r.student_id = p_profile_id);
$$;

drop policy if exists "Profiles visible to authenticated users" on public.profiles;
drop policy if exists "Profiles visible to related users" on public.profiles;
create policy "Profiles visible to related users" on public.profiles
for select to authenticated using (public.can_view_sharetrip_profile(id));
drop policy if exists "Users update own basic profile" on public.profiles;

drop policy if exists "Active tariffs readable by users" on public.tariff_rules;
create policy "Active tariffs readable by users" on public.tariff_rules
for select to authenticated using (is_active = true or exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'
));
drop policy if exists "Admins manage tariffs" on public.tariff_rules;
create policy "Admins manage tariffs" on public.tariff_rules
for all to authenticated using (exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'
)) with check (exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'
));

drop policy if exists "Students and assigned drivers read requests" on public.ride_requests;
create policy "Students and assigned drivers read requests" on public.ride_requests
for select to authenticated using (student_id = auth.uid() or assigned_driver_id = auth.uid()
  or exists (select 1 from public.driver_dispatches d where d.request_id = ride_requests.id
    and d.driver_id = auth.uid() and d.status = 'offered')
  or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'));

drop policy if exists "Drivers read own dispatches" on public.driver_dispatches;
create policy "Drivers read own dispatches" on public.driver_dispatches
for select to authenticated using (driver_id = auth.uid());

drop policy if exists "Ride participants read ratings" on public.ride_ratings;
create policy "Ride participants read ratings" on public.ride_ratings
for select to authenticated using (reviewer_id = auth.uid() or reviewee_id = auth.uid());

-- Allow Realtime subscriptions to observe dispatch and request status changes.
alter publication supabase_realtime add table public.driver_dispatches;
alter publication supabase_realtime add table public.ride_requests;

-- IMPORTANT: After creating your first admin account, promote it manually:
-- update public.profiles set role = 'admin' where id = '<AUTH USER UUID>';
-- Configure approved values in tariff_rules before allowing bookings.
-- Schedule public.expire_driver_dispatches() every 5 seconds with Supabase Cron/Edge Function.


-- Restrict security-definer functions to the intended application roles.
revoke all on function public.dispatch_next_driver(uuid) from public, anon, authenticated;
revoke all on function public.expire_driver_dispatches() from public, anon, authenticated;
revoke all on function public.create_ride_request(uuid,text,double precision,double precision,text,double precision,double precision,double precision,text,integer) from public, anon, authenticated;
revoke all on function public.respond_to_dispatch(uuid,boolean) from public, anon;
revoke all on function public.advance_expired_dispatch(uuid) from public, anon;
revoke all on function public.set_driver_presence(boolean,double precision,double precision) from public, anon;
revoke all on function public.student_confirm_boarding(uuid) from public, anon;
revoke all on function public.driver_update_ride_status(uuid,text) from public, anon;
revoke all on function public.cancel_ride_request(uuid) from public, anon;
revoke all on function public.driver_cancel_ride_request(uuid) from public, anon;
revoke all on function public.submit_ride_rating(uuid,integer,text) from public, anon;
revoke all on function public.get_course_analytics(date,date) from public, anon;
revoke all on function public.update_driver_vehicle(text,integer,text,text,text) from public, anon;
revoke all on function public.admin_set_driver_verified(uuid,boolean) from public, anon;
revoke all on function public.admin_list_drivers() from public, anon;
revoke all on function public.can_view_sharetrip_profile(uuid) from public, anon;

grant execute on function public.create_ride_request(uuid,text,double precision,double precision,text,double precision,double precision,double precision,text,integer) to service_role;
grant execute on function public.respond_to_dispatch(uuid,boolean) to authenticated;
grant execute on function public.advance_expired_dispatch(uuid) to authenticated;
grant execute on function public.set_driver_presence(boolean,double precision,double precision) to authenticated;
grant execute on function public.student_confirm_boarding(uuid) to authenticated;
grant execute on function public.driver_update_ride_status(uuid,text) to authenticated;
grant execute on function public.cancel_ride_request(uuid) to authenticated;
grant execute on function public.driver_cancel_ride_request(uuid) to authenticated;
grant execute on function public.submit_ride_rating(uuid,integer,text) to authenticated;
grant execute on function public.get_course_analytics(date,date) to authenticated;
grant execute on function public.update_driver_vehicle(text,integer,text,text,text) to authenticated;
grant execute on function public.admin_set_driver_verified(uuid,boolean) to authenticated;
grant execute on function public.admin_list_drivers() to authenticated;
grant execute on function public.can_view_sharetrip_profile(uuid) to authenticated;
grant execute on function public.expire_driver_dispatches() to service_role;
