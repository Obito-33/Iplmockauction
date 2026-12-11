-- JESUSTYSON IPL Auction 2027 — Supabase setup
-- Run this entire script in Supabase SQL Editor. Enable Anonymous Sign-ins in Authentication > Providers.
create extension if not exists pgcrypto;
create table if not exists public.auction_rooms (
 id uuid primary key default gen_random_uuid(),
 code text not null unique,
 name text not null,
 season int not null default 2027,
 host_user_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'lobby' check (status in ('lobby','live','completed')),
 current_player_id uuid,
 created_at timestamptz not null default now()
);
create table if not exists public.auction_teams (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.auction_rooms(id) on delete cascade,
 team_code text not null,
 team_name text not null,
 purse numeric(10,2) not null default 125 check(purse>=0),
 spent numeric(10,2) not null default 0 check(spent>=0 and spent<=purse),
 unique(room_id,team_code)
);
create table if not exists public.auction_participants (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.auction_rooms(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 display_name text not null default 'Player',
 team_code text,
 joined_at timestamptz not null default now(),
 unique(room_id,user_id),
 foreign key(room_id,team_code) references public.auction_teams(room_id,team_code)
);
create table if not exists public.auction_players (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.auction_rooms(id) on delete cascade,
 lot_number int not null,
 name text not null,
 role text not null,
 nationality text not null,
 base_price numeric(10,2) not null check(base_price>0),
 current_bid numeric(10,2) not null,
 highest_team text,
 status text not null default 'queued' check(status in ('queued','live','sold','unsold')),
 sold_to text,
 bid_count int not null default 0,
 unique(room_id,lot_number),
 foreign key(room_id,highest_team) references public.auction_teams(room_id,team_code),
 foreign key(room_id,sold_to) references public.auction_teams(room_id,team_code)
);
alter table public.auction_rooms add constraint auction_rooms_current_player_fk foreign key(current_player_id) references public.auction_players(id) deferrable initially deferred;
create table if not exists public.auction_bids (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.auction_rooms(id) on delete cascade,
 player_id uuid not null references public.auction_players(id) on delete cascade,
 team_code text not null,
 bidder_user_id uuid not null references auth.users(id),
 amount numeric(10,2) not null,
 created_at timestamptz not null default now(),
 foreign key(room_id,team_code) references public.auction_teams(room_id,team_code)
);
create index if not exists auction_players_room_status_idx on public.auction_players(room_id,status,lot_number);
create index if not exists auction_bids_room_created_idx on public.auction_bids(room_id,created_at desc);

-- SECURITY: all room data is readable to authenticated participants. Writes are mediated by RLS + host checks / RPC.
alter table public.auction_rooms enable row level security;
alter table public.auction_teams enable row level security;
alter table public.auction_participants enable row level security;
alter table public.auction_players enable row level security;
alter table public.auction_bids enable row level security;
create policy "authenticated can read rooms" on public.auction_rooms for select to authenticated using (true);
create policy "authenticated can create rooms as host" on public.auction_rooms for insert to authenticated with check (auth.uid()=host_user_id);
create policy "host can update room" on public.auction_rooms for update to authenticated using (auth.uid()=host_user_id) with check (auth.uid()=host_user_id);
create policy "authenticated read teams" on public.auction_teams for select to authenticated using (true);
create policy "room host manages teams" on public.auction_teams for all to authenticated using (exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid())) with check (exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));
create policy "read participants" on public.auction_participants for select to authenticated using (true);
create policy "join as self" on public.auction_participants for insert to authenticated with check (auth.uid()=user_id);
create policy "update own participant" on public.auction_participants for update to authenticated using (auth.uid()=user_id) with check (auth.uid()=user_id);
create policy "read players" on public.auction_players for select to authenticated using (true);
create policy "host manages players" on public.auction_players for all to authenticated using (exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid())) with check (exists(select 1 from public.auction_rooms r where r.id=room_id and r.host_user_id=auth.uid()));
create policy "read bids" on public.auction_bids for select to authenticated using (true);

-- Atomic bid validation prevents two participants from overwriting each other's bids.
create or replace function public.place_auction_bid(p_room_id uuid,p_player_id uuid,p_team_code text,p_amount numeric)
returns jsonb language plpgsql security definer set search_path=public as $$
declare p auction_players%rowtype; t auction_teams%rowtype; participant auction_participants%rowtype; expected numeric;
begin
 select * into p from auction_players where id=p_player_id and room_id=p_room_id for update;
 if not found or p.status<>'live' then raise exception 'This player is not live for bidding'; end if;
 select * into participant from auction_participants where room_id=p_room_id and user_id=auth.uid();
 if not found or participant.team_code is distinct from p_team_code then raise exception 'Select your franchise before bidding'; end if;
 if p.highest_team=p_team_code then raise exception 'Your team already holds the highest bid'; end if;
 select * into t from auction_teams where room_id=p_room_id and team_code=p_team_code for update;
 expected:=case when p.bid_count=0 then p.base_price else p.current_bid+0.25 end;
 if p_amount<>expected then raise exception 'Bid changed. Refresh and try again'; end if;
 if t.purse-t.spent<p_amount then raise exception 'Insufficient purse'; end if;
 update auction_players set current_bid=p_amount,highest_team=p_team_code,bid_count=bid_count+1 where id=p_player_id;
 insert into auction_bids(room_id,player_id,team_code,bidder_user_id,amount) values(p_room_id,p_player_id,p_team_code,auth.uid(),p_amount);
 return jsonb_build_object('success',true,'amount',p_amount,'team',p_team_code);
end $$;
grant execute on function public.place_auction_bid(uuid,uuid,text,numeric) to authenticated;

create or replace function public.close_auction_lot(p_room_id uuid,p_player_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare p auction_players%rowtype; r auction_rooms%rowtype;
begin
 select * into r from auction_rooms where id=p_room_id for update;
 if not found or r.host_user_id<>auth.uid() then raise exception 'Only the room host can close a lot'; end if;
 select * into p from auction_players where id=p_player_id and room_id=p_room_id for update;
 if not found or p.status<>'live' then raise exception 'This lot is not live'; end if;
 if p.highest_team is null then
  update auction_players set status='unsold' where id=p_player_id;
  return jsonb_build_object('status','unsold');
 end if;
 update auction_teams set spent=spent+p.current_bid where room_id=p_room_id and team_code=p.highest_team and purse-spent>=p.current_bid;
 if not found then raise exception 'Team purse is insufficient'; end if;
 update auction_players set status='sold',sold_to=highest_team where id=p_player_id;
 return jsonb_build_object('status','sold','team',p.highest_team,'amount',p.current_bid);
end $$;
grant execute on function public.close_auction_lot(uuid,uuid) to authenticated;

-- Realtime subscriptions used by the app.
do $$ begin
 alter publication supabase_realtime add table public.auction_rooms;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin
 alter publication supabase_realtime add table public.auction_teams;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin
 alter publication supabase_realtime add table public.auction_players;
exception when duplicate_object then null; when undefined_object then null; end $$;
