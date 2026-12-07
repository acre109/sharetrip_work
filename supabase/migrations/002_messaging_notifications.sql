-- ShareTrip: persistent messaging and notifications
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  ride_request_id uuid references public.ride_requests(id) on delete set null,
  student_id uuid not null references public.profiles(id) on delete cascade,
  driver_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (ride_request_id),
  check (student_id <> driver_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (length(trim(body)) between 1 and 4000),
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index if not exists messages_conversation_created_idx
  on public.messages(conversation_id, created_at desc);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null,
  type text not null default 'system',
  related_ride_id uuid references public.ride_requests(id) on delete set null,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists notifications_user_created_idx
  on public.notifications(user_id, created_at desc);

alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.notifications enable row level security;

-- Only a ride's two participants can see its conversation or messages.
drop policy if exists "Ride participants read conversations" on public.conversations;
create policy "Ride participants read conversations" on public.conversations
for select to authenticated using (auth.uid() in (student_id, driver_id));
drop policy if exists "Ride participants create conversations" on public.conversations;
create policy "Ride participants create conversations" on public.conversations
for insert to authenticated with check (
  auth.uid() in (student_id, driver_id)
  and (ride_request_id is null or exists (
    select 1 from public.ride_requests r where r.id = ride_request_id
      and r.student_id = student_id and r.assigned_driver_id = driver_id
  ))
);
drop policy if exists "Ride participants read messages" on public.messages;
create policy "Ride participants read messages" on public.messages
for select to authenticated using (exists (
  select 1 from public.conversations c where c.id = conversation_id and auth.uid() in (c.student_id,c.driver_id)
));
drop policy if exists "Participants send messages" on public.messages;
create policy "Participants send messages" on public.messages
for insert to authenticated with check (
  sender_id = auth.uid() and exists (
    select 1 from public.conversations c where c.id = conversation_id and auth.uid() in (c.student_id,c.driver_id)
  )
);
drop policy if exists "Users read own notifications" on public.notifications;
create policy "Users read own notifications" on public.notifications
for select to authenticated using (user_id = auth.uid());
drop policy if exists "Users update own notifications" on public.notifications;
create policy "Users update own notifications" on public.notifications
for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Only a conversation participant may mark their received messages read.
drop policy if exists "Recipients mark messages read" on public.messages;
create policy "Recipients mark messages read" on public.messages
for update to authenticated using (
  sender_id <> auth.uid() and exists (select 1 from public.conversations c
    where c.id = conversation_id and auth.uid() in (c.student_id,c.driver_id))
) with check (sender_id <> auth.uid());

-- Notify the other ride participant whenever a ride status changes.
create or replace function public.notify_ride_status_change()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_title text; v_body text; v_recipient uuid;
begin
  if new.status is not distinct from old.status then return new; end if;
  v_recipient := case when auth.uid() = new.student_id then new.assigned_driver_id else new.student_id end;
  if v_recipient is null then return new; end if;
  v_title := case new.status
    when 'accepted' then 'Ride request accepted'
    when 'driver_en_route' then 'Driver is on the way'
    when 'arrived' then 'Driver has arrived'
    when 'boarding_confirmed' then 'Pickup confirmed'
    when 'in_progress' then 'Ride started'
    when 'completed' then 'Ride completed'
    when 'cancelled' then 'Ride cancelled'
    when 'no_driver' then 'No driver available'
    else 'Ride updated' end;
  v_body := 'Your ride status changed to ' || replace(new.status, '_', ' ') || '.';
  insert into public.notifications(user_id,title,body,type,related_ride_id)
  values (v_recipient,v_title,v_body,'ride',new.id);
  return new;
end; $$;
drop trigger if exists ride_status_notification on public.ride_requests;
create trigger ride_status_notification after update of status on public.ride_requests
for each row execute procedure public.notify_ride_status_change();

create or replace function public.notify_new_message()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_recipient uuid;
begin
  select case when c.student_id = new.sender_id then c.driver_id else c.student_id end
    into v_recipient from public.conversations c where c.id = new.conversation_id;
  if v_recipient is not null then
    insert into public.notifications(user_id,title,body,type)
    values (v_recipient,'New message','You received a new ShareTrip message.','message');
  end if;
  return new;
end; $$;
drop trigger if exists message_notification on public.messages;
create trigger message_notification after insert on public.messages
for each row execute procedure public.notify_new_message();

-- Realtime feeds for inboxes and notification lists.
do $$ begin
  alter publication supabase_realtime add table public.conversations;
exception when duplicate_object then null; when others then
  if sqlerrm not like '%already member%' then raise; end if;
end $$;
do $$ begin
  alter publication supabase_realtime add table public.messages;
exception when duplicate_object then null; when others then
  if sqlerrm not like '%already member%' then raise; end if;
end $$;
do $$ begin
  alter publication supabase_realtime add table public.notifications;
exception when duplicate_object then null; when others then
  if sqlerrm not like '%already member%' then raise; end if;
end $$;
drop policy if exists "Users delete own notifications" on public.notifications;
create policy "Users delete own notifications" on public.notifications
for delete to authenticated using (user_id = auth.uid());

-- Automatically open a private conversation once a student driver is assigned.
create or replace function public.ensure_ride_conversation()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.assigned_driver_id is not null and (tg_op = 'INSERT' or old.assigned_driver_id is distinct from new.assigned_driver_id) then
    insert into public.conversations(ride_request_id,student_id,driver_id)
    values (new.id,new.student_id,new.assigned_driver_id)
    on conflict (ride_request_id) do nothing;
  end if;
  return new;
end; $$;
drop trigger if exists create_ride_conversation on public.ride_requests;
create trigger create_ride_conversation after insert or update of assigned_driver_id on public.ride_requests
for each row execute procedure public.ensure_ride_conversation();

-- Notify a driver when a ride is dispatched to them.
create or replace function public.notify_driver_dispatch()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications(user_id,title,body,type,related_ride_id)
  values (new.driver_id,'New ride request','A student has requested a ride matching your vehicle.','ride',new.request_id);
  return new;
end; $$;
drop trigger if exists driver_dispatch_notification on public.driver_dispatches;
create trigger driver_dispatch_notification after insert on public.driver_dispatches
for each row execute procedure public.notify_driver_dispatch();

grant select, insert on public.conversations to authenticated;
grant select, insert on public.messages to authenticated;
grant select, update, delete on public.notifications to authenticated;
