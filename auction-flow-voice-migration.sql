-- JESUSTYSON IPL Auction 2027: preview-next-player / host-start bidding flow
-- Run this entire file once in Supabase SQL Editor.
-- After SOLD/UNSOLD, the next player is automatically selected as a preview.
-- The host must press START AUCTION to open bidding for that player.

create or replace function public.advance_auction_lot(p_room_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
 r public.auction_rooms%rowtype;
 p public.auction_players%rowtype;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;

 select * into r
 from public.auction_rooms
 where id=p_room_id
 for update;

 if not found or r.host_user_id<>auth.uid() then
  raise exception 'Only the host can advance the auction';
 end if;

 if r.current_player_id is not null then
  select * into p
  from public.auction_players
  where id=r.current_player_id and room_id=p_room_id;

  if found and p.status='live' then
   raise exception 'Close the current lot before moving on';
  end if;
 end if;

 select * into p
 from public.auction_players
 where room_id=p_room_id and status='queued'
 order by lot_number
 limit 1
 for update;

 if not found then raise exception 'Auction queue is empty'; end if;

 -- Select the next player without opening bidding yet.
 update public.auction_players
 set status='queued',
     current_bid=base_price,
     highest_team=null,
     sold_to=null,
     lot_deadline_at=null
 where id=p.id;

 update public.auction_rooms
 set current_player_id=p.id,
     status='ready'
 where id=p_room_id;

 return jsonb_build_object('player_id',p.id,'lot_number',p.lot_number,'status','queued');
end;
$$;

grant execute on function public.advance_auction_lot(uuid) to authenticated;

create or replace function public.start_auction_lot(p_room_id uuid,p_player_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
 r public.auction_rooms%rowtype;
 p public.auction_players%rowtype;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;

 select * into r
 from public.auction_rooms
 where id=p_room_id
 for update;

 if not found or r.host_user_id<>auth.uid() then
  raise exception 'Only the host can start bidding';
 end if;

 if r.current_player_id is distinct from p_player_id then
  raise exception 'This is not the selected player';
 end if;

 select * into p
 from public.auction_players
 where id=p_player_id and room_id=p_room_id
 for update;

 if not found or p.status<>'queued' then
  raise exception 'Player is not waiting to start';
 end if;

 update public.auction_players
 set status='live',
     current_bid=base_price,
     highest_team=null,
     sold_to=null,
     lot_deadline_at=now()+interval '8 seconds'
 where id=p_player_id;

 update public.auction_rooms
 set status='live'
 where id=p_room_id;

 return jsonb_build_object('success',true,'player_id',p_player_id,'deadline',now()+interval '8 seconds');
end;
$$;

revoke all on function public.start_auction_lot(uuid,uuid) from public;
grant execute on function public.start_auction_lot(uuid,uuid) to authenticated;
