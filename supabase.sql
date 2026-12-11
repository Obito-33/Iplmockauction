-- JESUSTYSON IPL Auction 2027
-- Safe to run again: policies/functions are replaced; tables are created if absent.
create extension if not exists pgcrypto;

create table if not exists public.auction_rooms(
 id uuid primary key default gen_random_uuid(), code text unique not null, name text not null,
 host_user_id uuid not null references auth.users(id), status text not null default 'lobby',
 current_player_id uuid, created_at timestamptz default now()
);
create table if not exists public.auction_teams(
 id uuid primary key default gen_random_uuid(), room_id uuid references public.auction_rooms(id) on delete cascade,
 team_code text not null, team_name text not null, purse numeric not null, spent numeric not null default 0,
 unique(room_id,team_code)
);
create table if not exists public.auction_participants(
 id uuid primary key default gen_random_uuid(), room_id uuid references public.auction_rooms(id) on delete cascade,
 user_id uuid references auth.users(id) on delete cascade, display_name text not null, team_code text, joined_at timestamptz not null default now(),
 unique(room_id,user_id), foreign key(room_id,team_code) references public.auction_teams(room_id,team_code)
);
create table if not exists public.auction_players(
 id uuid primary key default gen_random_uuid(), room_id uuid references public.auction_rooms(id) on delete cascade,
 lot_number int not null, name text not null, role text not null, nationality text not null,
 base_price numeric not null, current_bid numeric not null, highest_team text, status text not null default 'queued',
 sold_to text, unique(room_id,lot_number),
 foreign key(room_id,highest_team) references public.auction_teams(room_id,team_code),
 foreign key(room_id,sold_to) references public.auction_teams(room_id,team_code),
 check(base_price>0), check(current_bid>=base_price),
 check(status in ('queued','live','sold','unsold'))
);

alter table public.auction_players add column if not exists lot_deadline_at timestamptz;
alter table public.auction_participants add column if not exists joined_at timestamptz not null default now();
do $$ begin
 if not exists(select 1 from pg_constraint where conname='rooms_current_player_fk') then
  alter table public.auction_rooms add constraint rooms_current_player_fk
  foreign key(current_player_id) references public.auction_players(id) deferrable initially deferred;
 end if;
end $$;
create table if not exists public.auction_bids(
 id uuid primary key default gen_random_uuid(), room_id uuid references public.auction_rooms(id) on delete cascade,
 player_id uuid references public.auction_players(id), team_code text not null,
 bidder_user_id uuid references auth.users(id), amount numeric not null, created_at timestamptz default now()
);

alter table public.auction_rooms enable row level security;
alter table public.auction_teams enable row level security;
alter table public.auction_participants enable row level security;
alter table public.auction_players enable row level security;
alter table public.auction_bids enable row level security;

-- Only members can read a room and its auction data.
drop policy if exists room_read on public.auction_rooms;
drop policy if exists room_insert on public.auction_rooms;
drop policy if exists room_update on public.auction_rooms;
drop policy if exists teams_read on public.auction_teams;
drop policy if exists teams_host on public.auction_teams;
drop policy if exists participants_read on public.auction_participants;
drop policy if exists participants_join on public.auction_participants;
drop policy if exists participants_self_update on public.auction_participants;
drop policy if exists players_read on public.auction_players;
drop policy if exists players_host on public.auction_players;
drop policy if exists bids_read on public.auction_bids;

create policy room_read on public.auction_rooms for select to authenticated
 using(host_user_id=auth.uid() or exists(select 1 from public.auction_participants p where p.room_id=auction_rooms.id and p.user_id=auth.uid()));
create policy room_insert on public.auction_rooms for insert to authenticated with check(auth.uid()=host_user_id);
create policy room_update on public.auction_rooms for update to authenticated using(auth.uid()=host_user_id) with check(auth.uid()=host_user_id);

create or replace function public.is_auction_room_member(p_room_id uuid)
returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.auction_participants p where p.room_id=p_room_id and p.user_id=auth.uid())
 or exists(select 1 from public.auction_rooms r where r.id=p_room_id and r.host_user_id=auth.uid());
$$;
grant execute on function public.is_auction_room_member(uuid) to authenticated;
create policy participants_read on public.auction_participants for select to authenticated
 using(public.is_auction_room_member(room_id));
create policy participants_join on public.auction_participants for insert to authenticated with check(auth.uid()=user_id and exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));
create policy participants_self_update on public.auction_participants for update to authenticated
 using(auth.uid()=user_id) with check(auth.uid()=user_id);

create policy teams_read on public.auction_teams for select to authenticated
 using(exists(select 1 from public.auction_participants p where p.room_id=auction_teams.room_id and p.user_id=auth.uid()));
create policy teams_host on public.auction_teams for all to authenticated
 using(exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()))
 with check(exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));
drop policy if exists teams_host_read on public.auction_teams;
create policy teams_host_read on public.auction_teams for select to authenticated
 using(exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));

create policy players_read on public.auction_players for select to authenticated
 using(exists(select 1 from public.auction_participants p where p.room_id=auction_players.room_id and p.user_id=auth.uid()) and exists(select 1 from public.auction_rooms r where r.id=auction_players.room_id and r.current_player_id=auction_players.id));
create policy players_host on public.auction_players for all to authenticated
 using(exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()))
 with check(exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));
drop policy if exists players_host_read on public.auction_players;
create policy players_host_read on public.auction_players for select to authenticated
 using(exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));
create policy bids_read on public.auction_bids for select to authenticated
 using(exists(select 1 from public.auction_participants p where p.room_id=auction_bids.room_id and p.user_id=auth.uid()));
drop policy if exists bids_host_read on public.auction_bids;
create policy bids_host_read on public.auction_bids for select to authenticated
 using(exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));

-- Join by invite code without exposing every room to every signed-in user.
-- Fixed 12-person roster: each name is assigned to one franchise.
drop index if exists public.auction_participant_name_once;
create unique index auction_participant_name_once
 on public.auction_participants(room_id, lower(display_name)) where team_code is not null;

drop policy if exists participants_self_update on public.auction_participants;
create or replace function public.join_auction_room(p_code text,p_display_name text)
returns uuid language plpgsql security definer set search_path=public as $$
declare r public.auction_rooms%rowtype; chosen_team text; existing_user uuid; display_label text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into r from public.auction_rooms where code=upper(trim(p_code));
 if not found then raise exception 'Invalid room code'; end if;
 if lower(trim(p_display_name)) like 'spectator:%' then
  display_label:=left(trim(split_part(p_display_name,':',2)),30);
  if display_label='' then raise exception 'Enter your spectator name'; end if;
  insert into public.auction_participants(room_id,user_id,display_name,team_code)
  values(r.id,auth.uid(),'Spectator: '||display_label,null)
  on conflict(room_id,user_id) do update set display_name=excluded.display_name,team_code=null;
  return r.id;
 end if;
 chosen_team:=case lower(trim(p_display_name))
  when 'sundar' then 'MI'
  when 'nithish' then 'CSK'
  when 'anbu' then 'RCB'
  when 'sanjay' then 'KKR'
  when 'santhosh' then 'RR'
  when 'abinav' then 'SRH'
  when 'raghav' then 'SRH'
  when 'kritishwaran' then 'SRH'
  when 'sheeravarnesh r' then 'DC'
  when 'sudhir' then 'GT'
  when 'tyson' then 'LSG'
  when 'sankhadeep maji' then 'PBKS'
  else null end;
 if chosen_team is null then raise exception 'This name is not in the 12-person participant list'; end if;
 select user_id into existing_user from public.auction_participants
  where room_id=r.id and lower(display_name)=lower(trim(p_display_name));
 if existing_user is not null and existing_user<>auth.uid() then
  raise exception 'This participant name has already been claimed';
 end if;
 insert into public.auction_participants(room_id,user_id,display_name,team_code)
 values(r.id,auth.uid(),trim(p_display_name),chosen_team)
 on conflict(room_id,user_id) do update
 set display_name=excluded.display_name,team_code=excluded.team_code;
 return r.id;
end $$;
grant execute on function public.join_auction_room(text,text) to authenticated;



create or replace function public.advance_auction_lot(p_room_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare r public.auction_rooms%rowtype; p public.auction_players%rowtype;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into r from public.auction_rooms where id=p_room_id for update;
 if not found or r.host_user_id<>auth.uid() then raise exception 'Only the host can advance the auction'; end if;
 if r.current_player_id is not null then
  select * into p from public.auction_players where id=r.current_player_id and room_id=p_room_id;
  if found and p.status='live' then raise exception 'Close the current lot before moving on'; end if;
 end if;
 select * into p from public.auction_players where room_id=p_room_id and status='queued' order by lot_number limit 1 for update;
 if not found then raise exception 'Auction queue is empty'; end if;
 update public.auction_players set status='live',current_bid=base_price,highest_team=null,sold_to=null,lot_deadline_at=now()+interval '8 seconds' where id=p.id;
 update public.auction_rooms set current_player_id=p.id,status='live' where id=p_room_id;
 return jsonb_build_object('player_id',p.id,'lot_number',p.lot_number);
end $$;
grant execute on function public.advance_auction_lot(uuid) to authenticated;

create or replace function public.place_auction_bid(p_room_id uuid,p_player_id uuid,p_team_code text,p_amount numeric)
returns jsonb language plpgsql security definer set search_path=public as $$
declare p public.auction_players%rowtype; t public.auction_teams%rowtype;
 part public.auction_participants%rowtype; r public.auction_rooms%rowtype; expected numeric; increment_amount numeric;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into r from public.auction_rooms where id=p_room_id for update;
 if not found or r.status<>'live' or r.current_player_id<>p_player_id then raise exception 'This player is not the active lot'; end if;
 select * into p from public.auction_players where id=p_player_id and room_id=p_room_id for update;
 if not found or p.status<>'live' then raise exception 'Player is not live'; end if;
 select * into part from public.auction_participants where room_id=p_room_id and user_id=auth.uid();
 if not found or part.team_code is distinct from p_team_code then raise exception 'Select your franchise first'; end if;
 if p.highest_team=p_team_code then raise exception 'Your team already leads'; end if;
 select * into t from public.auction_teams where room_id=p_room_id and team_code=p_team_code for update;
 if not found then raise exception 'Invalid franchise'; end if;
 increment_amount:=case when p.current_bid<1 then 0.10 else 0.50 end;
 expected:=case when p.highest_team is null then p.base_price else p.current_bid+increment_amount end;
 if p.lot_deadline_at is not null and p.lot_deadline_at<=now() then raise exception 'Bidding time has ended'; end if;
 if p_amount<>expected then raise exception 'Bid changed; refresh and try again'; end if;
 if t.purse-t.spent<p_amount then raise exception 'Insufficient purse'; end if;
 update public.auction_players set current_bid=p_amount,highest_team=p_team_code,lot_deadline_at=now()+interval '3 seconds' where id=p_player_id;
 insert into public.auction_bids(room_id,player_id,team_code,bidder_user_id,amount)
 values(p_room_id,p_player_id,p_team_code,auth.uid(),p_amount);
 return jsonb_build_object('success',true,'amount',p_amount,'increment',increment_amount);
end $$;
grant execute on function public.place_auction_bid(uuid,uuid,text,numeric) to authenticated;

create or replace function public.close_auction_lot(p_room_id uuid,p_player_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare p public.auction_players%rowtype; r public.auction_rooms%rowtype;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into r from public.auction_rooms where id=p_room_id for update;
 if not found or r.host_user_id<>auth.uid() then raise exception 'Only the host can close a lot'; end if;
 if r.current_player_id<>p_player_id then raise exception 'This is not the active lot'; end if;
 select * into p from public.auction_players where id=p_player_id and room_id=p_room_id for update;
 if not found or p.status<>'live' then raise exception 'Lot is not live'; end if;
 if p.highest_team is null then
  update public.auction_players set status='unsold',lot_deadline_at=null where id=p_player_id;
  return jsonb_build_object('status','unsold');
 end if;
 update public.auction_teams set spent=spent+p.current_bid
 where room_id=p_room_id and team_code=p.highest_team and purse-spent>=p.current_bid;
 if not found then raise exception 'Insufficient purse'; end if;
 update public.auction_players set status='sold',sold_to=highest_team,lot_deadline_at=null where id=p_player_id;
 return jsonb_build_object('status','sold','team',p.highest_team,'amount',p.current_bid);
end $$;
grant execute on function public.close_auction_lot(uuid,uuid) to authenticated;

do $$ begin alter publication supabase_realtime add table public.auction_rooms; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.auction_teams; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.auction_players; exception when duplicate_object then null; end $$;


-- Official IPL auction register metadata (safe to run on an existing room database)
alter table public.auction_players add column if not exists list_serial integer;
alter table public.auction_players add column if not exists auction_set_number integer;
alter table public.auction_players add column if not exists auction_set_code text;
alter table public.auction_players add column if not exists player_classification text;
alter table public.auction_players add column if not exists player_country text;
alter table public.auction_players add column if not exists reserve_price_lakh integer;

-- Keep the complete player register host-only. Participants can read only the active lot.
 drop policy if exists players_read on public.auction_players;
 create policy players_read on public.auction_players for select to authenticated
 using(exists(select 1 from public.auction_participants p where p.room_id=auction_players.room_id and p.user_id=auth.uid()) and exists(select 1 from public.auction_rooms r where r.id=auction_players.room_id and r.current_player_id=auction_players.id));
 do $$ begin alter publication supabase_realtime add table public.auction_participants; exception when duplicate_object then null; end $$;


-- Privacy, PIN identity verification, and safe public stats/host monitor RPCs.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.auction_participant_pins(
 room_id uuid not null references public.auction_rooms(id) on delete cascade,
 display_name text not null,
 pin_hash text not null,
 created_at timestamptz not null default now(),
 primary key(room_id, display_name)
);
alter table public.auction_participant_pins enable row level security;
revoke all on public.auction_participant_pins from anon, authenticated;

-- Avoid recursive RLS evaluation between auction_rooms and auction_participants.
-- SECURITY DEFINER helpers read membership/ownership without re-entering table policies.
create or replace function public.is_auction_room_host(p_room_id uuid)
returns boolean language sql stable security definer set search_path=public as $$
 select exists(
  select 1 from public.auction_rooms r
  where r.id=p_room_id and r.host_user_id=auth.uid()
 );
$$;
revoke all on function public.is_auction_room_host(uuid) from public;
grant execute on function public.is_auction_room_host(uuid) to authenticated;

drop policy if exists participants_read on public.auction_participants;
create policy participants_read on public.auction_participants for select to authenticated
 using(public.is_auction_room_member(room_id));

drop policy if exists participants_join on public.auction_participants;
create policy participants_join on public.auction_participants for insert to authenticated
 with check(auth.uid()=user_id and public.is_auction_room_host(room_id));

create or replace function public.set_auction_participant_pin(p_room_id uuid,p_display_name text,p_pin text)
returns void language plpgsql security definer set search_path=public,extensions as $$
begin
 if not exists(select 1 from public.auction_rooms r where r.id=p_room_id and r.host_user_id=auth.uid()) then raise exception 'Only the host can create participant PINs'; end if;
 if p_pin !~ '^[0-9]{6}$' then raise exception 'PIN must contain exactly 6 digits'; end if;
 if lower(trim(p_display_name)) not in ('sundar','nithish','anbu','sanjay','santhosh','abinav','raghav','kritishwaran','sheeravarnesh r','sudhir','tyson','sankhadeep maji') then raise exception 'Unknown participant name'; end if;
 insert into public.auction_participant_pins(room_id,display_name,pin_hash)
 values(p_room_id,trim(p_display_name),crypt(p_pin,gen_salt('bf')))
 on conflict(room_id,display_name) do update set pin_hash=excluded.pin_hash,created_at=now();
end $$;
grant execute on function public.set_auction_participant_pin(uuid,text,text) to authenticated;

create or replace function public.get_host_participant_monitor(p_room_id uuid)
returns table(display_name text,team_code text,joined_at timestamptz,user_id uuid)
language plpgsql stable security definer set search_path=public as $$
begin
 if not exists(select 1 from public.auction_rooms r where r.id=p_room_id and r.host_user_id=auth.uid()) then raise exception 'Host access required'; end if;
 return query select p.display_name,p.team_code,p.joined_at,p.user_id from public.auction_participants p where p.room_id=p_room_id order by p.joined_at;
end $$;
grant execute on function public.get_host_participant_monitor(uuid) to authenticated;

create or replace function public.get_public_auction_stats(p_room_id uuid)
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare result jsonb;
begin
 if not public.is_auction_room_member(p_room_id) then raise exception 'Room access required'; end if;
 select jsonb_build_object(
  'sold_count',(select count(*) from public.auction_players where room_id=p_room_id and status='sold'),
  'owned_counts',coalesce((select jsonb_object_agg(team_code,cnt) from (select sold_to as team_code,count(*) as cnt from public.auction_players where room_id=p_room_id and status='sold' and sold_to is not null group by sold_to) x),'{}'::jsonb)
 ) into result;
 return result;
end $$;
grant execute on function public.get_public_auction_stats(uuid) to authenticated;

drop function if exists public.join_auction_room(text,text);
create or replace function public.join_auction_room(p_code text,p_display_name text,p_pin text default null)
returns uuid language plpgsql security definer set search_path=public,extensions as $$
declare r public.auction_rooms%rowtype; chosen_team text; existing_user uuid; display_label text; saved_hash text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into r from public.auction_rooms where code=upper(trim(p_code));
 if not found then raise exception 'Invalid room code'; end if;
 if lower(trim(p_display_name)) like 'spectator:%' then
  display_label:=left(trim(split_part(p_display_name,':',2)),30);
  if display_label='' then raise exception 'Enter your spectator name'; end if;
  insert into public.auction_participants(room_id,user_id,display_name,team_code) values(r.id,auth.uid(),'Spectator: '||display_label,null)
  on conflict(room_id,user_id) do update set display_name=excluded.display_name,team_code=null;
  return r.id;
 end if;
 chosen_team:=case lower(trim(p_display_name))
  when 'sundar' then 'MI' when 'nithish' then 'CSK' when 'anbu' then 'RCB' when 'sanjay' then 'KKR'
  when 'santhosh' then 'RR' when 'abinav' then 'SRH' when 'raghav' then 'SRH' when 'kritishwaran' then 'SRH'
  when 'sheeravarnesh r' then 'DC' when 'sudhir' then 'GT' when 'tyson' then 'LSG' when 'sankhadeep maji' then 'PBKS' else null end;
 if chosen_team is null then raise exception 'This name is not in the 12-person participant list'; end if;
 if coalesce(p_pin,'') !~ '^[0-9]{6}$' then raise exception 'Enter your 6-digit participant PIN'; end if;
 select pin_hash into saved_hash from public.auction_participant_pins where room_id=r.id and lower(display_name)=lower(trim(p_display_name));
 if saved_hash is null or crypt(p_pin,saved_hash)<>saved_hash then raise exception 'Incorrect PIN or PIN not configured by host'; end if;
 select user_id into existing_user from public.auction_participants where room_id=r.id and lower(display_name)=lower(trim(p_display_name));
 if existing_user is not null and existing_user<>auth.uid() then raise exception 'This participant name has already been claimed'; end if;
 insert into public.auction_participants(room_id,user_id,display_name,team_code) values(r.id,auth.uid(),trim(p_display_name),chosen_team)
 on conflict(room_id,user_id) do update set display_name=excluded.display_name,team_code=excluded.team_code;
 return r.id;
end $$;
grant execute on function public.join_auction_room(text,text,text) to authenticated;


-- Restrict room broadcast topics to authenticated members of that auction room.
drop policy if exists auction_room_broadcast_read on realtime.messages;
drop policy if exists auction_room_broadcast_send on realtime.messages;
create policy auction_room_broadcast_read on realtime.messages
 for select to authenticated
 using (
  realtime.topic() ~ '^auction-[0-9a-fA-F-]{36}$'
  and public.is_auction_room_member(substring(realtime.topic() from 9)::uuid)
 );
create policy auction_room_broadcast_send on realtime.messages
 for insert to authenticated
 with check (
  realtime.topic() ~ '^auction-[0-9a-fA-F-]{36}$'
  and public.is_auction_room_member(substring(realtime.topic() from 9)::uuid)
 );


-- HOST-ONLY AUCTION CREATION (PIN is configured privately in Supabase SQL Editor)
create table if not exists public.auction_host_credentials(
 credential_key text primary key check (credential_key='primary'),
 pin_hash text not null,
 updated_at timestamptz not null default now()
);
alter table public.auction_host_credentials enable row level security;
revoke all on public.auction_host_credentials from anon, authenticated;

drop policy if exists room_insert on public.auction_rooms;
revoke insert on public.auction_rooms from anon, authenticated;

create or replace function public.verify_auction_host_pin(p_pin text)
returns boolean
language plpgsql security definer set search_path=public,extensions as $$
declare saved_hash text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 if coalesce(p_pin,'') !~ '^[0-9]{6}$' then return false; end if;
 select pin_hash into saved_hash from public.auction_host_credentials where credential_key='primary';
 if saved_hash is null then raise exception 'Host PIN is not configured yet. Ask the owner to configure it in Supabase.'; end if;
 return crypt(p_pin,saved_hash)=saved_hash;
end $$;
revoke all on function public.verify_auction_host_pin(text) from public;
grant execute on function public.verify_auction_host_pin(text) to authenticated;

create or replace function public.create_auction_room(p_code text,p_name text,p_pin text)
returns uuid
language plpgsql security definer set search_path=public,extensions as $$
declare saved_hash text; new_room_id uuid;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 if coalesce(p_pin,'') !~ '^[0-9]{6}$' then raise exception 'Enter the 6-digit host PIN'; end if;
 select pin_hash into saved_hash from public.auction_host_credentials where credential_key='primary';
 if saved_hash is null or crypt(p_pin,saved_hash)<>saved_hash then raise exception 'Incorrect host PIN'; end if;
 if coalesce(trim(p_code),'') !~ '^[A-Z0-9]{6}$' then raise exception 'Invalid room code'; end if;
 if coalesce(trim(p_name),'')='' then raise exception 'Enter an auction name'; end if;
 insert into public.auction_rooms(code,name,host_user_id,status)
 values(upper(trim(p_code)),left(trim(p_name),100),auth.uid(),'lobby')
 returning id into new_room_id;
 return new_room_id;
end $$;
revoke all on function public.create_auction_room(text,text,text) from public;
grant execute on function public.create_auction_room(text,text,text) to authenticated;

-- Configure your private 6-digit PIN separately in Supabase SQL Editor.
-- Replace 123456 with your own PIN, run this statement there, and NEVER commit the real PIN:
-- insert into public.auction_host_credentials(credential_key,pin_hash)
-- values('primary',crypt('123456',gen_salt('bf')))
-- on conflict(credential_key) do update set pin_hash=excluded.pin_hash,updated_at=now();
