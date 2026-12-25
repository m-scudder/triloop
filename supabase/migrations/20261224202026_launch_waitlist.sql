-- Launch waitlist for the Athevia website.
-- Visitors can add an email through join_waitlist() and nothing else:
-- the table itself has no grants or policies for the public API roles.

create table public.launch_waitlist (
  id bigint generated always as identity primary key,
  email text not null unique,
  created_at timestamptz not null default now(),
  constraint launch_waitlist_email_valid check (
    char_length(email) <= 254
    and email = lower(btrim(email))
    and email ~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$'
  )
);

alter table public.launch_waitlist enable row level security;
revoke all on table public.launch_waitlist from public, anon, authenticated;

-- Repeat signups succeed silently, so the form never reveals who is on the list.
create function public.join_waitlist(p_email text)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.launch_waitlist (email)
  values (lower(btrim(p_email)))
  on conflict (email) do nothing;
$$;

revoke all on function public.join_waitlist(text) from public, authenticated;
grant execute on function public.join_waitlist(text) to anon;
