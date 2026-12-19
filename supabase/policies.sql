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
grant insert (id, name, subsystem, material, mass_g, stage) on parts to authenticated;
grant update (name, subsystem, material, mass_g, stage) on parts to authenticated;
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