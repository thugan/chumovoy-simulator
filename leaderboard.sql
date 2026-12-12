create table if not exists public.leaderboard (
 user_id uuid primary key references auth.users(id) on delete cascade,
 nickname text not null check (char_length(nickname) between 1 and 24),
 rebirth integer not null check (rebirth between 0 and 100),
 clears integer not null check (clears >= 0),
 kills integer not null check (kills >= 0)
);
alter table public.leaderboard enable row level security;
revoke all on public.leaderboard from anon, authenticated;
grant select on public.leaderboard to authenticated;
drop policy if exists "authenticated scores" on public.leaderboard;
create policy "authenticated scores" on public.leaderboard for select to authenticated using (true);
create or replace function public.submit_score(p_rebirth integer,p_clears integer,p_kills integer)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); nick text;
begin
 if uid is null then raise exception 'Login required'; end if;
 if p_rebirth is null or p_clears is null or p_kills is null or p_rebirth not between 0 and 100 or p_clears < 0 or p_kills < 0 or (p_rebirth < 100 and (p_clears > 0 or p_kills > 0)) then raise exception 'Invalid score'; end if;
 select left(coalesce(nullif(trim(raw_user_meta_data->>'nickname'),''),'Player'),24) into nick from auth.users where id=uid;
 insert into public.leaderboard(user_id,nickname,rebirth,clears,kills) values(uid,nick,p_rebirth,p_clears,p_kills)
 on conflict(user_id) do update set nickname=excluded.nickname, rebirth=greatest(leaderboard.rebirth,excluded.rebirth),clears=greatest(leaderboard.clears,excluded.clears),kills=greatest(leaderboard.kills,excluded.kills);
end $$;
revoke all on function public.submit_score(integer,integer,integer) from public, anon;
grant execute on function public.submit_score(integer,integer,integer) to authenticated;
