-- Pin each pub on the route map. Pubs typed in by name have no location (both columns null).
alter table public.holes
  add column latitude double precision check (latitude between -90 and 90),
  add column longitude double precision check (longitude between -180 and 180),
  add constraint holes_location_pair check ((latitude is null) = (longitude is null));

-- create_game now also stores each hole's location when it has one.
-- holes: [{"pub_name", "address", "drink", "par", "latitude"?, "longitude"?}], penalties: [{"name", "strokes"}]
create or replace function public.create_game(
  game_name text,
  holes jsonb,
  penalties jsonb default '[]',
  organiser_player_name text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  new_code text;
  new_game uuid;
  uid uuid := (select auth.uid());
begin
  if uid is null then
    raise exception 'sign in first';
  end if;
  if jsonb_typeof(holes) <> 'array' or jsonb_array_length(holes) = 0 then
    raise exception 'add at least one hole';
  end if;

  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::integer, 1), '')
      into new_code
      from generate_series(1, 6);
    exit when not exists (select 1 from public.games g where g.code = new_code);
  end loop;

  insert into public.games (code, name, organiser_id)
  values (new_code, btrim(game_name), uid)
  returning id into new_game;

  insert into public.holes (game_id, position, pub_name, address, drink, par, latitude, longitude)
  select new_game,
         (h.ordinality - 1)::integer,
         btrim(h.value ->> 'pub_name'),
         coalesce(btrim(h.value ->> 'address'), ''),
         coalesce(btrim(h.value ->> 'drink'), ''),
         (h.value ->> 'par')::integer,
         case when h.value ? 'latitude' and h.value ? 'longitude'
              then (h.value ->> 'latitude')::double precision end,
         case when h.value ? 'latitude' and h.value ? 'longitude'
              then (h.value ->> 'longitude')::double precision end
  from jsonb_array_elements(holes) with ordinality as h (value, ordinality);

  insert into public.penalty_rules (game_id, name, strokes)
  select new_game, btrim(p.value ->> 'name'), (p.value ->> 'strokes')::integer
  from jsonb_array_elements(coalesce(penalties, '[]'::jsonb)) as p (value)
  where coalesce(btrim(p.value ->> 'name'), '') <> '';

  if coalesce(btrim(organiser_player_name), '') <> '' then
    insert into public.players (game_id, name) values (new_game, btrim(organiser_player_name));
  end if;

  return new_game;
end;
$$;
