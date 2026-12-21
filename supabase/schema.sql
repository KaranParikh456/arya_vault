CREATE TABLE profiles (
  id uuid PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
  name TEXT NOT NULL
);

CREATE TABLE parts (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  subsystem TEXT NOT NULL CHECK (subsystem IN ('Container', 'Payload', 'Miscellaneous')),
  material TEXT NOT NULL DEFAULT 'PETG',
  mass_g NUMERIC NOT NULL DEFAULT 0 CHECK (mass_g >= 0),
  stage TEXT NOT NULL DEFAULT 'Draft' CHECK (stage IN ('Draft', 'In review', 'Approved', 'Manufactured')),
  locked_by uuid REFERENCES profiles (id) ON DELETE SET NULL,
  locked_at TIMESTAMPTZ 
);

CREATE TABLE part_versions (
  part_id uuid REFERENCES parts.id ON DELETE CASCADE,
  version INTEGER NOT NULL CHECK (version >= 1),
  PRIMARY KEY (part_id, version),
  note TEXT NOT NULL,
  native_name TEXT,
  step_name TEXT,
  size_bytes BIGINT,
  author uuid REFERENCES profiles (id) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

create function handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, name)
  values (
    new.___,
    coalesce(new.raw_user_meta_data->>'name', split_part(new.email, '@', 1))
  );
  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

create table stage_log (
  id         bigint generated always as identity primary key,
  part_id    text not null references parts (id) on delete cascade,
  from_stage text not null,
  to_stage   text not null,
  changed_by uuid not null references profiles (id),
  changed_at timestamptz not null default now()
);

alter table stage_log enable row level security;

create policy "members can read stage log"
on stage_log for select to authenticated using (true);

revoke all on stage_log from authenticated;
grant select on stage_log to authenticated;