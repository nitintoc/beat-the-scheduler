drop function if exists bts_level_board(int);
drop function if exists bts_overall_board();
-- Beat the Scheduler: leaderboard + anonymous analytics for Supabase
-- Create the project in an EU region (e.g. Frankfurt).
-- Run once in the Supabase SQL editor (Project > SQL Editor > New query > paste > Run).

create table if not exists bts_levels (
  id int primary key, ver text not null, jobs jsonb not null, down jsonb not null default '[]',
  rel jsonb not null default '{}', rush jsonb, opt int not null, rule int not null,
  su int not null default 0  -- setup hours added when a part moves to its next machine
);
alter table bts_levels add column if not exists su int not null default 0;

create table if not exists bts_scores (
  uid uuid not null, level int not null references bts_levels(id), ver text not null,
  nick text, role text, makespan int not null, stars int not null, seq int[] not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  primary key (uid, level)
);

create table if not exists bts_events (
  id bigserial primary key, sid uuid not null, name text not null check (length(name) <= 40),
  props jsonb not null default '{}' check (length(props::text) <= 2000),
  created_at timestamptz not null default now()
);

alter table bts_levels enable row level security;
alter table bts_scores enable row level security;
alter table bts_events enable row level security;

-- Anonymous visitors may only INSERT events. Nobody can read events through the public key.
drop policy if exists bts_events_insert on bts_events;
create policy bts_events_insert on bts_events for insert to anon with check (true);
revoke select, update, delete on bts_events from anon;
grant insert on bts_events to anon;
grant usage on sequence bts_events_id_seq to anon;
-- Scores and levels are only reachable through the functions below.
revoke all on bts_scores from anon;
revoke all on bts_levels from anon;

-- Replays a move sequence with the game's exact rules and returns makespan and rush finish.
create or replace function bts_simulate(p_level int, p_seq int[], out makespan int, out rush_end int, out valid boolean)
language plpgsql stable as $$
declare
  lv bts_levels; nj int; nx int[]; je int[]; me int[] := array_fill(0, array[10]);
  j int; k int; m int; p int; s int; moved boolean; w jsonb; total int := 0; i int;
begin
  select * into lv from bts_levels where id = p_level;
  if not found then valid := false; return; end if;
  nj := jsonb_array_length(lv.jobs);
  nx := array_fill(0, array[nj]); je := array_fill(0, array[nj]);
  for i in 1..nj loop
    je[i] := coalesce((lv.rel ->> (i-1)::text)::int, 0);
    total := total + jsonb_array_length(lv.jobs -> (i-1));
  end loop;
  if p_seq is null or array_length(p_seq,1) is distinct from total then valid := false; return; end if;
  foreach j in array p_seq loop
    if j < 0 or j >= nj then valid := false; return; end if;
    k := nx[j+1];
    if k >= jsonb_array_length(lv.jobs -> j) then valid := false; return; end if;
    m := (lv.jobs -> j -> k ->> 0)::int; p := (lv.jobs -> j -> k ->> 1)::int + case when k > 0 then lv.su else 0 end;
    s := greatest(je[j+1], me[m+1]);
    moved := true;
    while moved loop
      moved := false;
      for w in select * from jsonb_array_elements(lv.down) loop
        if (w->>0)::int = m and s < (w->>2)::int and s + p > (w->>1)::int then s := (w->>2)::int; moved := true; end if;
      end loop;
    end loop;
    je[j+1] := s + p; me[m+1] := s + p; nx[j+1] := k + 1;
  end loop;
  select max(x) into makespan from unnest(je) x;
  if lv.rush is not null then rush_end := je[(lv.rush->>'j')::int + 1]; end if;
  valid := true;
end $$;

-- Submit a finished level. The server replays the moves; the client's own score is never trusted.
create or replace function bts_submit(p_uid uuid, p_level int, p_ver text, p_seq int[], p_nick text default null, p_role text default null)
returns json language plpgsql security definer set search_path = public as $$
declare lv bts_levels; r record; st int; nick text; rnk int; tot int;
begin
  select * into lv from bts_levels where id = p_level;
  if not found or lv.ver <> p_ver then return json_build_object('ok', false, 'error', 'unknown level'); end if;
  select * into r from bts_simulate(p_level, p_seq);
  if not r.valid then return json_build_object('ok', false, 'error', 'invalid moves'); end if;
  if lv.rush is not null and r.rush_end > (lv.rush->>'due')::int then st := 0;
  elsif r.makespan <= lv.opt then st := 3;
  elsif r.makespan <= lv.rule then st := 2;
  else st := 1; end if;
  nick := nullif(left(regexp_replace(coalesce(p_nick,''), '[^[:alnum:] _.\-]', '', 'g'), 16), '');
  insert into bts_scores(uid, level, ver, nick, role, makespan, stars, seq)
  values (p_uid, p_level, p_ver, nick, left(p_role, 20), r.makespan, st, p_seq)
  on conflict (uid, level) do update set
    nick = coalesce(excluded.nick, bts_scores.nick), role = coalesce(excluded.role, bts_scores.role),
    makespan = least(bts_scores.makespan, excluded.makespan),
    stars = greatest(bts_scores.stars, excluded.stars),
    seq = case when excluded.makespan < bts_scores.makespan then excluded.seq else bts_scores.seq end,
    updated_at = case when excluded.makespan < bts_scores.makespan then now() else bts_scores.updated_at end;
  select count(*) + 1 into rnk from bts_scores s2 where s2.level = p_level and s2.makespan < r.makespan;
  select count(*) into tot from bts_scores s3 where s3.level = p_level;
  return json_build_object('ok', true, 'makespan', r.makespan, 'stars', st, 'rank', rnk, 'players', tot);
end $$;

-- Set or change a nickname for all of a player's rows.
create or replace function bts_set_nick(p_uid uuid, p_nick text, p_role text default null)
returns void language sql security definer set search_path = public as $$
  update bts_scores set nick = nullif(left(regexp_replace(coalesce(p_nick,''), '[^[:alnum:] _.\-]', '', 'g'), 16), ''),
         role = coalesce(left(p_role, 20), role) where uid = p_uid;
$$;

-- Leaderboard for one level (top 10 + share who matched the perfect plan).
create or replace function bts_level_board(p_level int, p_uid uuid default null)
returns json language sql stable security definer set search_path = public as $$
  with ranked as (
    select coalesce(nick, 'Planner #' || right(replace(uid::text,'-',''), 4)) as name, role, makespan, stars,
           uid = p_uid as me, rank() over (order by makespan asc) as rank, row_number() over (order by makespan asc, updated_at asc) as rn
    from bts_scores where level = p_level)
  select json_build_object(
    'top', coalesce((select json_agg(t order by rn) from (select name, role, makespan, stars, me, rank, rn from ranked where rn <= 10) t), '[]'),
    'mine', (select row_to_json(t) from (select name, role, makespan, stars, me, rank from ranked where me) t),
    'players', (select count(*) from ranked),
    'perfect', (select count(*) from ranked where stars = 3));
$$;

-- Overall board: total stars, then total hours.
create or replace function bts_overall_board(p_uid uuid default null)
returns json language sql stable security definer set search_path = public as $$
  with agg as (
    select coalesce(max(nick), 'Planner #' || right(replace(uid::text,'-',''), 4)) as name, max(role) as role,
           sum(stars)::int as stars, sum(makespan)::int as hours, count(*)::int as levels, uid = p_uid as me
    from bts_scores group by uid),
  ranked as (select *, row_number() over (order by stars desc, levels desc, hours asc) as rank from agg)
  select json_build_object(
    'top', coalesce((select json_agg(t order by rank) from (select name, role, stars, hours, levels, me, rank from ranked where rank <= 10) t), '[]'),
    'mine', (select row_to_json(t) from (select name, role, stars, hours, levels, me, rank from ranked where me) t),
    'players', (select count(*) from ranked));
$$;

grant execute on function bts_submit(uuid,int,text,int[],text,text) to anon;
grant execute on function bts_set_nick(uuid,text,text) to anon;
grant execute on function bts_level_board(int,uuid) to anon;
grant execute on function bts_overall_board(uuid) to anon;
revoke execute on function bts_simulate(int,int[]) from anon;

-- Level definitions (must match the game's level data; 'ver' changes if a level changes).
insert into bts_levels(id, ver, jobs, down, rel, rush, opt, rule, su) values
(1,'7710362a','[[[0, 3], [1, 1]], [[1, 4], [0, 4]]]'::jsonb,'[]'::jsonb,'{}'::jsonb,null,9,9,1),
(2,'580464a5','[[[1, 2], [0, 2]], [[1, 1], [0, 3]], [[1, 2], [0, 1]]]'::jsonb,'[]'::jsonb,'{}'::jsonb,null,10,11,1),
(3,'417c7515','[[[2, 1], [0, 1], [1, 3]], [[2, 3], [0, 4], [1, 4]], [[1, 2], [2, 2], [0, 4]]]'::jsonb,'[]'::jsonb,'{}'::jsonb,null,14,17,1),
(4,'f755083c','[[[2, 1], [0, 1], [1, 3]], [[2, 3], [0, 4], [1, 4]], [[1, 2], [2, 2], [0, 4]]]'::jsonb,'[[0, 3, 7]]'::jsonb,'{}'::jsonb,null,17,21,1),
(5,'def9fc19','[[[0, 4], [2, 3], [1, 5]], [[1, 4], [0, 2], [2, 4]], [[2, 2], [0, 1], [1, 3]], [[0, 4], [2, 5], [1, 5]]]'::jsonb,'[]'::jsonb,'{"3": 6}'::jsonb,null,22,25,1),
(6,'6a734aab','[[[0, 6], [2, 6], [1, 4], [3, 2]], [[2, 4], [3, 3], [1, 5], [0, 5]], [[2, 6], [1, 5], [0, 6], [3, 5]], [[1, 2], [0, 5], [2, 2], [3, 4]]]'::jsonb,'[]'::jsonb,'{}'::jsonb,'{"j": 3, "due": 18}'::jsonb,32,33,1),
(7,'2bd9583f','[[[3, 3], [2, 5], [1, 5], [0, 4]], [[3, 6], [1, 5], [2, 6], [0, 4]], [[2, 3], [3, 4], [1, 6], [0, 2]], [[3, 6], [0, 6], [2, 2], [1, 4]], [[2, 3], [1, 4], [0, 6], [3, 2]]]'::jsonb,'[[2, 12, 18]]'::jsonb,'{"3": 5}'::jsonb,null,35,41,1),
(8,'c5a34c92','[[[2, 6], [0, 3], [4, 5], [3, 7], [1, 6]], [[3, 4], [2, 3], [1, 3], [4, 7], [0, 3]], [[0, 7], [2, 5], [3, 4], [1, 6], [4, 2]], [[0, 5], [3, 5], [4, 2], [1, 7], [2, 2]], [[4, 6], [2, 5], [1, 2], [3, 2], [0, 4]]]'::jsonb,'[[4, 0, 6]]'::jsonb,'{}'::jsonb,null,41,51,1),
(9,'b1b23d09','[[[2, 6], [0, 3], [4, 5], [3, 7], [1, 6]], [[3, 4], [2, 3], [1, 3], [4, 7], [0, 3]], [[0, 7], [2, 5], [3, 4], [1, 6], [4, 2]], [[0, 5], [3, 5], [4, 2], [1, 7], [2, 2]], [[4, 6], [2, 5], [1, 2], [3, 2], [0, 4]], [[1, 3], [0, 4], [4, 2]]]'::jsonb,'[]'::jsonb,'{"5": 12}'::jsonb,'{"j": 5, "due": 27}'::jsonb,42,55,1),
(10,'f122191b','[[[2, 1], [0, 3], [1, 6], [3, 7], [5, 3], [4, 6]], [[1, 8], [2, 5], [4, 10], [5, 10], [0, 10], [3, 4]], [[2, 5], [3, 4], [5, 8], [0, 9], [1, 1], [4, 7]], [[1, 5], [0, 5], [2, 5], [3, 3], [4, 8], [5, 9]], [[2, 9], [1, 3], [4, 5], [5, 4], [0, 3], [3, 1]], [[1, 3], [3, 3], [5, 9], [0, 10], [4, 4], [2, 1]]]'::jsonb,'[]'::jsonb,'{}'::jsonb,null,55,61,0)
on conflict (id) do update set ver = excluded.ver, jobs = excluded.jobs, down = excluded.down, rel = excluded.rel,
  rush = excluded.rush, opt = excluded.opt, rule = excluded.rule, su = excluded.su;

-- Share of plays that beat Otto / found the perfect plan, from anonymous completions.
create or replace function bts_level_stats(p_level int)
returns json language sql stable security definer set search_path = public as $$
  select json_build_object('plays', count(*), 'beat', count(*) filter (where (props->>'stars')::int >= 2),
                           'perfect', count(*) filter (where (props->>'stars')::int = 3))
  from bts_events where name = 'level_complete' and (props->>'level')::int = p_level;
$$;

-- Let a player remove their own leaderboard rows.
create or replace function bts_delete_me(p_uid uuid)
returns void language sql security definer set search_path = public as $$
  delete from bts_scores where uid = p_uid;
$$;
grant execute on function bts_level_stats(int) to anon;
grant execute on function bts_delete_me(uuid) to anon;

-- Handy owner views (run in the SQL editor; not exposed to visitors):
-- select name, count(*) from bts_events group by name order by 2 desc;
-- select props->>'level' as level, count(*) filter (where name='level_start') starts,
--        count(*) filter (where name='level_complete') completes from bts_events group by 1 order by 1::int;
-- select props->>'ref' as source, count(distinct sid) sessions from bts_events where name='game_open' group by 1;
