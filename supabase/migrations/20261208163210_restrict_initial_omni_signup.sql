-- Until member invitations exist, only the first owner can register.
create or replace function public.omni_restrict_signup()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if lower(coalesce(new.email, '')) <> 'setless04@gmail.com' then
    raise exception 'Omni registration is currently invite-only' using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function public.omni_restrict_signup() from public, anon, authenticated;
drop trigger if exists omni_restrict_signup on auth.users;
create trigger omni_restrict_signup
before insert on auth.users
for each row execute function public.omni_restrict_signup();
