create type public.app_role as enum ('admin');

create table public.user_roles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.app_role not null,
  unique (user_id, role)
);
grant select on public.user_roles to authenticated;
grant all on public.user_roles to service_role;
alter table public.user_roles enable row level security;

create or replace function public.has_role(_user_id uuid, _role public.app_role)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.user_roles where user_id = _user_id and role = _role); $$;
revoke execute on function public.has_role(uuid, public.app_role) from public, anon;
grant execute on function public.has_role(uuid, public.app_role) to authenticated, service_role;

create policy "user_roles_admin_select" on public.user_roles for select to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')));

create table public.site_content (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);
grant select on public.site_content to anon;
grant select, insert, update, delete on public.site_content to authenticated;
grant all on public.site_content to service_role;
alter table public.site_content enable row level security;
create policy "site_content_read" on public.site_content for select to anon, authenticated using (true);
create policy "site_content_admin_insert" on public.site_content for insert to authenticated
  with check ((select public.has_role((select auth.uid()), 'admin')));
create policy "site_content_admin_update" on public.site_content for update to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')))
  with check ((select public.has_role((select auth.uid()), 'admin')));
create policy "site_content_admin_delete" on public.site_content for delete to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')));

create table public.quote_requests (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text not null,
  email text,
  company text,
  location text not null,
  service text not null,
  property_type text,
  details text not null,
  status text not null default 'new',
  notes text,
  follow_up_date date,
  created_at timestamptz not null default now()
);
create index quote_requests_created_at_idx on public.quote_requests (created_at desc);
grant insert on public.quote_requests to anon;
grant select, insert, update, delete on public.quote_requests to authenticated;
grant all on public.quote_requests to service_role;
alter table public.quote_requests enable row level security;
create policy "quote_requests_insert" on public.quote_requests for insert to anon, authenticated
  with check (
    status = 'new' and notes is null and follow_up_date is null
    and char_length(name) between 1 and 200 and char_length(phone) between 1 and 60
    and char_length(location) between 1 and 300 and char_length(service) between 1 and 200
    and char_length(details) between 1 and 5000
    and (email is null or char_length(email) <= 320)
    and (company is null or char_length(company) <= 300)
    and (property_type is null or char_length(property_type) <= 200)
  );
create policy "quote_requests_admin_select" on public.quote_requests for select to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')));
create policy "quote_requests_admin_update" on public.quote_requests for update to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')))
  with check ((select public.has_role((select auth.uid()), 'admin')));
create policy "quote_requests_admin_delete" on public.quote_requests for delete to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')));

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null, company text, phone text, email text, address text, notes text,
  created_at timestamptz not null default now()
);
grant select, insert, update, delete on public.customers to authenticated;
grant all on public.customers to service_role;
alter table public.customers enable row level security;
create policy "customers_admin" on public.customers for all to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')))
  with check ((select public.has_role((select auth.uid()), 'admin')));

create table public.amc_contracts (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null, property text, plan text,
  status text not null default 'active',
  start_date date, end_date date, visits_per_year integer, next_visit date, amount numeric, notes text,
  created_at timestamptz not null default now()
);
grant select, insert, update, delete on public.amc_contracts to authenticated;
grant all on public.amc_contracts to service_role;
alter table public.amc_contracts enable row level security;
create policy "amc_admin" on public.amc_contracts for all to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')))
  with check ((select public.has_role((select auth.uid()), 'admin')));

create table public.jobs (
  id uuid primary key default gen_random_uuid(),
  title text not null, customer_name text, location text, service text, technician text,
  status text not null default 'scheduled',
  priority text not null default 'normal',
  scheduled_date date, scheduled_time text, notes text,
  created_at timestamptz not null default now()
);
grant select, insert, update, delete on public.jobs to authenticated;
grant all on public.jobs to service_role;
alter table public.jobs enable row level security;
create policy "jobs_admin" on public.jobs for all to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')))
  with check ((select public.has_role((select auth.uid()), 'admin')));

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  invoice_no text not null, customer_name text not null,
  amount numeric not null default 0,
  vat_percent numeric not null default 5,
  status text not null default 'unpaid',
  issue_date date not null, due_date date, paid_date date, description text, notes text,
  created_at timestamptz not null default now()
);
grant select, insert, update, delete on public.invoices to authenticated;
grant all on public.invoices to service_role;
alter table public.invoices enable row level security;
create policy "invoices_admin" on public.invoices for all to authenticated
  using ((select public.has_role((select auth.uid()), 'admin')))
  with check ((select public.has_role((select auth.uid()), 'admin')));

create policy "site_images_admin_insert" on storage.objects for insert to authenticated
  with check (bucket_id = 'site-images' and (select public.has_role((select auth.uid()), 'admin')));
create policy "site_images_admin_update" on storage.objects for update to authenticated
  using (bucket_id = 'site-images' and (select public.has_role((select auth.uid()), 'admin')))
  with check (bucket_id = 'site-images' and (select public.has_role((select auth.uid()), 'admin')));
create policy "site_images_admin_select" on storage.objects for select to authenticated
  using (bucket_id = 'site-images' and (select public.has_role((select auth.uid()), 'admin')));