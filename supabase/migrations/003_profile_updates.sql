alter table public.profiles add column if not exists year_level text;

-- Allow authenticated users to edit their own non-privileged profile fields.
-- Role, verification, driver availability and vehicle approval fields remain protected.

 drop policy if exists "Users update own basic profile" on public.profiles;
 create policy "Users update own basic profile" on public.profiles
 for update to authenticated
 using (id = auth.uid())
 with check (id = auth.uid());

 grant select on public.profiles to authenticated;
 grant update (full_name, contact_number, course, year_level, home_pickup_address,
               home_latitude, home_longitude) on public.profiles to authenticated;
