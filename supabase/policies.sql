-- Row level security on
alter table profiles enable row level security;
alter table parts enable row level security;
alter table part_versions enable row level security;

-- parts
create policy "members can read parts"
on parts for select to authenticated using (true);

create policy "members can add parts"
on parts for insert to authenticated with check (true);

create policy "members can edit parts"
on parts for update to authenticated using (true) with check (true);

-- profiles
create policy "members can read profiles"
on profiles for select to authenticated using (true);

create policy "edit profile"
on profiles for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());

-- part_versions
create policy "members add versions to parts they hold"
on part_versions for insert to authenticated
with check (
  author = auth.uid()
  and exists (
    select 1 from parts
    where parts.id = part_versions.part_id
      and parts.locked_by = auth.uid()
  )
);

create policy "members can view version details"
on part_versions for select to authenticated using (true);

-- table grants (lock columns left out on purpose)
revoke all on parts, part_versions, profiles from authenticated;

grant select on parts to authenticated;
grant select, insert on part_versions to authenticated;
grant select, update on profiles to authenticated;

-- lock functions
create or replace function checkout_part(p_id text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.parts
  set locked_by = auth.uid(), locked_at = now()
  where id = p_id and locked_by is null;
  return found;
end;
$$;

create or replace function checkin_part(p_id text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.parts
  set locked_by = null, locked_at = null
  where id = p_id and locked_by = auth.uid();
  return found;
end;
$$;

revoke execute on function checkout_part(text), checkin_part(text) from public, anon;
grant execute on function checkout_part(text), checkin_part(text) to authenticated;

alter table stage_log enable row level security;

create policy "members can read stage log"
on stage_log for select to authenticated using (true);

revoke all on stage_log from authenticated;
grant select on stage_log to authenticated;

create or replace function change_stage(p_id text, p_to text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  stages text[] := array['Draft', 'In review', 'Approved', 'Manufactured'];
  v_from text;
  i_from int;
  i_to   int;
begin
  if auth.uid() is null then
    raise exception 'You must be logged in';
  end if;

  select stage into v_from from public.parts where id = p_id for update;
  if not found then
    raise exception 'Part % does not exist', p_id;
  end if;

  i_from := array_position(stages, v_from);
  i_to   := array_position(stages, p_to);

  if i_to is null then
    raise exception '% is not a valid stage', p_to;
  end if;
  if abs(i_to - i_from) <> 1 then
    raise exception 'Cannot move % from % to %. Move one step at a time.', p_id, v_from, p_to;
  end if;

  update public.parts set stage = p_to where id = p_id;
  insert into public.stage_log (part_id, from_stage, to_stage, changed_by)
  values (p_id, v_from, p_to, auth.uid());

  return p_to;
end;
$$;

grant insert (id, name, subsystem, material, mass_g) on parts to authenticated;
grant update (name, subsystem, material, mass_g) on parts to authenticated;

revoke execute on function change_stage(text, text) from public, anon;
grant execute on function change_stage(text, text) to authenticated;

create or replace function break_stale_lock(p_id text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'You must be logged in';
  end if;

  update public.parts
  set locked_by = null, locked_at = null
  where id = p_id
    and locked_by is not null
    and locked_at < now() - interval '7 days';

  return found;
end;
$$;

revoke execute on function break_stale_lock(text) from public, anon;
grant execute on function break_stale_lock(text) to authenticated;