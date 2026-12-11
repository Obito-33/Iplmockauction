-- Final auction report: complete the room when every lot has been sold or marked unsold.
create or replace function public.complete_auction_room(p_room_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare r public.auction_rooms%rowtype; queued_count integer; live_count integer;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into r from public.auction_rooms where id=p_room_id for update;
 if not found or r.host_user_id<>auth.uid() then raise exception 'Only the host can complete the auction'; end if;
 select count(*) filter(where status='queued'),count(*) filter(where status='live')
 into queued_count,live_count from public.auction_players where room_id=p_room_id;
 if queued_count>0 then raise exception 'There are still players in the queue'; end if;
 if live_count>0 then raise exception 'Close the live player before completing the auction'; end if;
 update public.auction_rooms set status='completed' where id=p_room_id;
 return jsonb_build_object('status','completed');
end $$;
revoke all on function public.complete_auction_room(uuid) from public;
grant execute on function public.complete_auction_room(uuid) to authenticated;

-- Members can read the completed public squad report without exposing the live player queue.
create or replace function public.get_final_auction_results(p_room_id uuid)
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare result jsonb;
begin
 if not public.is_auction_room_member(p_room_id) then raise exception 'Room access required'; end if;
 if not exists(select 1 from public.auction_rooms where id=p_room_id and status='completed') then
  raise exception 'Final results are available after the auction is completed';
 end if;
 select jsonb_build_object(
  'teams',coalesce((
   select jsonb_agg(jsonb_build_object(
    'team_code',t.team_code,'team_name',t.team_name,'purse',t.purse,'spent',t.spent,
    'players_count',coalesce((select count(*) from public.auction_players p where p.room_id=p_room_id and p.status='sold' and p.sold_to=t.team_code),0),
    'players',coalesce((select jsonb_agg(jsonb_build_object('name',p.name,'role',p.role,'sold_price',p.current_bid) order by p.lot_number)
      from public.auction_players p where p.room_id=p_room_id and p.status='sold' and p.sold_to=t.team_code),'[]'::jsonb)
   ) order by t.team_code) from public.auction_teams t where t.room_id=p_room_id
  ),'[]'::jsonb),
  'unsold_count',(select count(*) from public.auction_players where room_id=p_room_id and status='unsold'),
  'sold_count',(select count(*) from public.auction_players where room_id=p_room_id and status='sold')
 ) into result;
 return result;
end $$;
revoke all on function public.get_final_auction_results(uuid) from public;
grant execute on function public.get_final_auction_results(uuid) to authenticated;
