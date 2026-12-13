-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 6b: finance depth + payroll + donations
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
--
-- RUN ORDER (fresh database):
--   1. phase1_missing_tables.sql
--   2. phase1_rls_policies.sql
--   3. phase3_parent_links.sql
--   4. fix_table_grants.sql          (harmless if already applied)
--   5. phase5_trust_foundation.sql
--   6. phase6a_structure.sql
--   7. phase6b_finance.sql           (this file)
--
-- WHAT THIS FILE DOES
--   1. Fee structures per class (monthly amount + optional fee heads),
--      student concessions (sibling / scholarship / staff / other,
--      percent or fixed), and a fee_payments ledger: every collection
--      now records amount + method (cash/bank/online) + who received
--      it, and a payment can be reversed (admin only in the app) with
--      a reason instead of being deleted.
--   2. fee_vouchers gains discount_amount / discount_reason /
--      late_fine_amount / late_fine_reason / class_id. Money meaning:
--      payable = total_amount - discount_amount + late_fine_amount;
--      balance = payable - paid_amount. Old vouchers keep working
--      (new columns default to 0 / null).
--   3. institution_settings gains the late-fine settings
--      (late_fine_enabled default OFF, late_fine_amount,
--      late_fine_grace_days). Nothing is fined until an admin turns
--      it on in the app and applies a fine to a voucher.
--   4. Payroll: salary_profiles (basic + allowance/deduction rows),
--      payroll_runs (one per month), payslips (one per teacher per
--      run; absent_days + allowance/deduction breakdown are stored
--      for the printed payslip), salary_advances (recovered
--      oldest-first when a run is finalized).
--   5. Donations: funds (zakat / sadaqah / general / building /
--      other; four default funds are seeded) and donations.
--      Donations are deliberately NOT financial_transactions rows:
--      fund balances are reported separately and never inflate fee
--      income / net balance. Paid payslips are likewise shown as a
--      derived payroll expense line, not copied into the ledger.
--
-- ACCESS RULES (RLS, roles from public.profiles via has_role()):
--   * admin / principal / accountant : manage fee structures,
--     concessions, payments, funds and donations.
--   * parent / student : read only their own linked concessions and
--     payments (students.user_id link, or parent_links via
--     is_parent_of_student from Phase 3); read fee structures.
--   * teacher : no finance access at all (unchanged from Phase 1).
--   * payroll (salary profiles / runs / payslips / advances):
--     admin + principal manage; accountant READ-ONLY (so accounts can
--     reconcile salary cost without changing anyone's pay); teacher /
--     parent / student: no access. Payslip DELETE is allowed for
--     admin/principal only so a DRAFT run can be regenerated; the app
--     never deletes a finalized/paid payslip.
--   * Nobody logged out (anon) gets anything.
--
-- ROBUSTNESS
--   * If phase6a_structure.sql has not run yet, public.classes does
--     not exist: class_id columns are still created, just without the
--     foreign key (run 6a first if you can; re-running this file after
--     6a adds the missing FKs). Fee structures then key off the
--     class_name text fallback, exactly like the app does.
--   * If Phase 1 / Phase 3 helpers are missing, minimal versions are
--     created so this file does not fail halfway (is_parent_of_student
--     then returns false until phase3_parent_links.sql runs).
--
-- APP COMPATIBILITY
--   The app works before this file runs: existing vouchers, fee
--   collection (voucher-only update + Urdu notice), receipts, CSV and
--   WhatsApp reminders keep working; each new screen (fee structures,
--   concessions, dues, payments, donations, payroll) shows an Urdu
--   setup message naming this file instead of crashing.
--
-- Safe to re-run: tables/columns/indexes use IF NOT EXISTS, policies
-- are dropped and recreated, grants are idempotent, seed funds are
-- only added when missing. No data is deleted.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 0: helper functions (only created when missing)
--   Phase 1 created has_role()/is_linked_student(); Phase 3 created
--   is_parent_of_student(). Recreate the Phase 1 pair unconditionally
--   (identical definitions, CREATE OR REPLACE is safe); create the
--   Phase 3 pair only when absent, because the real version reads
--   parent_links, which may not exist yet.
-- ----------------------------------------------------------------------------
create or replace function public.current_user_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select lower(trim(role)) from public.profiles where id = auth.uid();
$$;

create or replace function public.has_role(variadic roles text[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.current_user_role() = any (roles), false);
$$;

create or replace function public.is_linked_student(p_student_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.students s
    where s.id::text = p_student_id
      and s.user_id = auth.uid()
  );
$$;

do $$
begin
  if to_regclass('public.parent_links') is not null
     and not exists (
       select 1 from pg_proc p
       join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'public' and p.proname = 'is_parent_of_student'
     ) then
    -- parent_links exists but the Phase 3 helper is missing (partial
    -- earlier run): create the real helper, same as Phase 3.
    execute $fn$
      create function public.is_parent_of_student(p_student_id uuid)
      returns boolean language sql stable security definer
      set search_path = public
      as 'select exists (select 1 from public.parent_links pl
           where pl.student_id = p_student_id
             and pl.parent_user_id = auth.uid())';
    $fn$;
    execute $fn$
      create function public.is_parent_of_student(p_student_id text)
      returns boolean language sql stable security definer
      set search_path = public
      as 'select exists (select 1 from public.parent_links pl
           where pl.student_id::text = p_student_id
             and pl.parent_user_id = auth.uid())';
    $fn$;
  end if;

  if to_regclass('public.parent_links') is null then
    -- Phase 3 not run yet: stub returning false so the policies below
    -- still create. Running phase3_parent_links.sql later replaces
    -- these with the real parent_links check.
    if not exists (
      select 1 from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.proname = 'is_parent_of_student'
    ) then
      execute $fn$
        create function public.is_parent_of_student(p_student_id uuid)
        returns boolean language sql stable security definer
        set search_path = public
        as 'select false';
      $fn$;
      execute $fn$
        create function public.is_parent_of_student(p_student_id text)
        returns boolean language sql stable security definer
        set search_path = public
        as 'select false';
      $fn$;
    end if;
  end if;
end $$;


-- ----------------------------------------------------------------------------
-- Section 1: fee structures + concessions + payments
--   heads is a jsonb list of {"name": "Tuition", "amount": 3000} rows;
--   when heads are present monthly_amount is their sum (the app keeps
--   them in sync). class_id is nullable: before Phase 6a (or for a
--   grade that has no class row) class_name carries the grade text.
-- ----------------------------------------------------------------------------
create table if not exists public.fee_structures (
  id             uuid primary key default gen_random_uuid(),
  class_id       uuid,
  class_name     text,
  monthly_amount numeric not null default 0 check (monthly_amount >= 0),
  heads          jsonb not null default '[]'::jsonb,
  academic_year  text,
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

-- One ACTIVE structure per class + academic year (by class id when
-- linked, otherwise by class name text, case-/space-insensitive).
-- Deactivating a structure frees the slot for its replacement.
create unique index if not exists fee_structures_class_year_active_idx
  on public.fee_structures (
    class_id, coalesce(lower(btrim(academic_year)), ''))
  where is_active and class_id is not null;

create unique index if not exists fee_structures_name_year_active_idx
  on public.fee_structures (
    lower(btrim(class_name)), coalesce(lower(btrim(academic_year)), ''))
  where is_active and class_id is null
    and class_name is not null and btrim(class_name) <> '';

create table if not exists public.student_concessions (
  id         uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (id)
               on delete cascade,
  type       text not null default 'other'
               check (type in ('sibling', 'scholarship', 'staff', 'other')),
  mode       text not null default 'percent'
               check (mode in ('percent', 'fixed')),
  value      numeric not null default 0 check (value >= 0),
  reason     text,
  is_active  boolean not null default true,
  created_at timestamptz not null default now(),
  check (mode <> 'percent' or value <= 100)
);

create index if not exists student_concessions_student_idx
  on public.student_concessions (student_id) where is_active;

create table if not exists public.fee_payments (
  id              uuid primary key default gen_random_uuid(),
  voucher_id      uuid not null references public.fee_vouchers (id)
                    on delete cascade,
  amount          numeric not null check (amount > 0),
  method          text not null default 'cash'
                    check (method in ('cash', 'bank', 'online')),
  received_by     uuid default auth.uid(),
  paid_at         timestamptz not null default now(),
  status          text not null default 'active'
                    check (status in ('active', 'reversed')),
  reversal_reason text,
  reversed_by     uuid,
  reversed_at     timestamptz,
  created_at      timestamptz not null default now()
);

create index if not exists fee_payments_voucher_idx
  on public.fee_payments (voucher_id, paid_at desc);


-- ----------------------------------------------------------------------------
-- Section 2: voucher discount/fine/class columns + late-fine settings
-- ----------------------------------------------------------------------------
alter table public.fee_vouchers
  add column if not exists discount_amount  numeric not null default 0,
  add column if not exists discount_reason  text,
  add column if not exists late_fine_amount numeric not null default 0,
  add column if not exists late_fine_reason text,
  add column if not exists class_id         uuid;

create index if not exists fee_vouchers_class_id_idx
  on public.fee_vouchers (class_id);
create index if not exists fee_vouchers_student_month_idx
  on public.fee_vouchers (student_id, month);

alter table public.institution_settings
  add column if not exists late_fine_amount     numeric not null default 0,
  add column if not exists late_fine_grace_days integer not null default 0,
  add column if not exists late_fine_enabled    boolean not null default false;

-- class_id foreign keys, only when Phase 6a's classes table exists
-- (see ROBUSTNESS in the header). Re-running this file after 6a adds
-- any FK that was skipped.
do $$
begin
  if to_regclass('public.classes') is not null then
    if not exists (
      select 1 from pg_constraint
      where conname = 'fee_structures_class_id_fkey'
        and conrelid = 'public.fee_structures'::regclass
    ) then
      alter table public.fee_structures
        add constraint fee_structures_class_id_fkey
        foreign key (class_id) references public.classes (id)
        on delete set null;
    end if;

    if not exists (
      select 1 from pg_constraint
      where conname = 'fee_vouchers_class_id_fkey'
        and conrelid = 'public.fee_vouchers'::regclass
    ) then
      alter table public.fee_vouchers
        add constraint fee_vouchers_class_id_fkey
        foreign key (class_id) references public.classes (id)
        on delete set null;
    end if;
  end if;
end $$;


-- ----------------------------------------------------------------------------
-- Section 3: payroll (salary profiles, runs, payslips, advances)
--   allowances / deductions are jsonb lists of {"name", "amount"}.
--   month is the display month text the app uses everywhere
--   (e.g. 'December 2026'), unique per run.
-- ----------------------------------------------------------------------------
create table if not exists public.salary_profiles (
  id          uuid primary key default gen_random_uuid(),
  teacher_id  uuid not null unique references public.teachers (id)
                on delete cascade,
  basic       numeric not null default 0 check (basic >= 0),
  allowances  jsonb not null default '[]'::jsonb,
  deductions  jsonb not null default '[]'::jsonb,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.payroll_runs (
  id           uuid primary key default gen_random_uuid(),
  month        text not null,
  status       text not null default 'draft'
                 check (status in ('draft', 'finalized', 'paid')),
  total_amount numeric not null default 0,
  created_by   uuid default auth.uid(),
  created_at   timestamptz not null default now(),
  finalized_at timestamptz
);

create unique index if not exists payroll_runs_month_unique_idx
  on public.payroll_runs (lower(btrim(month)));

create table if not exists public.payslips (
  id                uuid primary key default gen_random_uuid(),
  run_id            uuid not null references public.payroll_runs (id)
                      on delete cascade,
  teacher_id        uuid not null references public.teachers (id)
                      on delete cascade,
  basic             numeric not null default 0,
  allowances        jsonb not null default '[]'::jsonb,
  deductions        jsonb not null default '[]'::jsonb,
  allowances_total  numeric not null default 0,
  deductions_total  numeric not null default 0,
  advance_recovery  numeric not null default 0,
  absent_days       integer not null default 0,
  absent_deduction  numeric not null default 0,
  bonus             numeric not null default 0,
  net_amount        numeric not null default 0,
  status            text not null default 'pending'
                      check (status in ('pending', 'paid')),
  paid_at           timestamptz,
  created_at        timestamptz not null default now(),
  unique (run_id, teacher_id)
);

create index if not exists payslips_run_idx
  on public.payslips (run_id);
create index if not exists payslips_teacher_idx
  on public.payslips (teacher_id);

create table if not exists public.salary_advances (
  id               uuid primary key default gen_random_uuid(),
  teacher_id       uuid not null references public.teachers (id)
                     on delete cascade,
  amount           numeric not null check (amount > 0),
  recovered_amount numeric not null default 0
                     check (recovered_amount >= 0),
  date             date not null default current_date,
  reason           text,
  status           text not null default 'outstanding'
                     check (status in ('outstanding', 'partial', 'recovered')),
  created_at       timestamptz not null default now(),
  check (recovered_amount <= amount)
);

create index if not exists salary_advances_teacher_idx
  on public.salary_advances (teacher_id, date, created_at);


-- ----------------------------------------------------------------------------
-- Section 4: donation funds + donations (seeded default funds)
-- ----------------------------------------------------------------------------
create table if not exists public.funds (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  type       text not null default 'general'
               check (type in ('zakat', 'sadaqah', 'general',
                               'building', 'other')),
  is_active  boolean not null default true,
  created_at timestamptz not null default now()
);

create unique index if not exists funds_name_type_unique_idx
  on public.funds (lower(btrim(name)), type);

create table if not exists public.donations (
  id          uuid primary key default gen_random_uuid(),
  fund_id     uuid not null references public.funds (id)
                on delete restrict,
  donor_name  text,  -- null / empty means anonymous
  amount      numeric not null check (amount > 0),
  date        date not null default current_date,
  method      text not null default 'cash'
                check (method in ('cash', 'bank', 'online')),
  received_by uuid default auth.uid(),
  note        text,
  created_at  timestamptz not null default now()
);

create index if not exists donations_fund_idx
  on public.donations (fund_id, date desc);

-- Four default funds, only when no fund of that type exists yet
-- (renaming a fund in the app is never undone by re-running).
insert into public.funds (name, type)
select seed.name, seed.type
from (values
  ('Zakat Fund', 'zakat'),
  ('Sadaqah Fund', 'sadaqah'),
  ('General Fund', 'general'),
  ('Building Fund', 'building')
) as seed (name, type)
where not exists (
  select 1 from public.funds f where f.type = seed.type
);


-- ----------------------------------------------------------------------------
-- Section 5: Row Level Security + grants
--   Finance trio = admin / principal / accountant. Payroll manage =
--   admin / principal, accountant read-only (see header). Delete is
--   admin-only except payslips (draft regeneration, admin/principal).
-- ----------------------------------------------------------------------------
alter table public.fee_structures      enable row level security;
alter table public.student_concessions enable row level security;
alter table public.fee_payments        enable row level security;
alter table public.salary_profiles     enable row level security;
alter table public.payroll_runs        enable row level security;
alter table public.payslips            enable row level security;
alter table public.salary_advances     enable row level security;
alter table public.funds               enable row level security;
alter table public.donations           enable row level security;

-- fee_structures: finance manage; parent/student may read the fee
-- structure (transparency); teacher: no finance access.
drop policy if exists "fee_structures_select_finance_or_family"
  on public.fee_structures;
create policy "fee_structures_select_finance_or_family"
  on public.fee_structures for select to authenticated
  using (public.has_role(
    'admin', 'principal', 'accountant', 'parent', 'student'));

drop policy if exists "fee_structures_insert_finance"
  on public.fee_structures;
create policy "fee_structures_insert_finance"
  on public.fee_structures for insert to authenticated
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "fee_structures_update_finance"
  on public.fee_structures;
create policy "fee_structures_update_finance"
  on public.fee_structures for update to authenticated
  using (public.has_role('admin', 'principal', 'accountant'))
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "fee_structures_delete_admin"
  on public.fee_structures;
create policy "fee_structures_delete_admin"
  on public.fee_structures for delete to authenticated
  using (public.has_role('admin'));

-- student_concessions: finance manage; family reads own child's.
drop policy if exists "concessions_select_finance_or_linked"
  on public.student_concessions;
create policy "concessions_select_finance_or_linked"
  on public.student_concessions for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant')
    or public.is_linked_student(student_id::text)
    or public.is_parent_of_student(student_id::text)
  );

drop policy if exists "concessions_insert_finance"
  on public.student_concessions;
create policy "concessions_insert_finance"
  on public.student_concessions for insert to authenticated
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "concessions_update_finance"
  on public.student_concessions;
create policy "concessions_update_finance"
  on public.student_concessions for update to authenticated
  using (public.has_role('admin', 'principal', 'accountant'))
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "concessions_delete_admin"
  on public.student_concessions;
create policy "concessions_delete_admin"
  on public.student_concessions for delete to authenticated
  using (public.has_role('admin'));

-- fee_payments: finance manage; family reads payments on own
-- vouchers (through the voucher's student link). Reversal is an
-- UPDATE (status -> reversed), never a delete; the app additionally
-- restricts reversal to admin.
drop policy if exists "fee_payments_select_finance_or_linked"
  on public.fee_payments;
create policy "fee_payments_select_finance_or_linked"
  on public.fee_payments for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant')
    or exists (
      select 1 from public.fee_vouchers v
      where v.id = voucher_id
        and (
          public.is_linked_student(v.student_id::text)
          or public.is_parent_of_student(v.student_id::text)
        )
    )
  );

drop policy if exists "fee_payments_insert_finance"
  on public.fee_payments;
create policy "fee_payments_insert_finance"
  on public.fee_payments for insert to authenticated
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "fee_payments_update_finance"
  on public.fee_payments;
create policy "fee_payments_update_finance"
  on public.fee_payments for update to authenticated
  using (public.has_role('admin', 'principal', 'accountant'))
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "fee_payments_delete_admin"
  on public.fee_payments;
create policy "fee_payments_delete_admin"
  on public.fee_payments for delete to authenticated
  using (public.has_role('admin'));

-- Payroll tables: admin/principal manage, accountant read-only.
-- (One identical policy set per table; payslip delete also allows
-- principal so a draft run can be regenerated.)
drop policy if exists "salary_profiles_select_payroll"
  on public.salary_profiles;
create policy "salary_profiles_select_payroll"
  on public.salary_profiles for select to authenticated
  using (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "salary_profiles_insert_admin_principal"
  on public.salary_profiles;
create policy "salary_profiles_insert_admin_principal"
  on public.salary_profiles for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "salary_profiles_update_admin_principal"
  on public.salary_profiles;
create policy "salary_profiles_update_admin_principal"
  on public.salary_profiles for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "salary_profiles_delete_admin"
  on public.salary_profiles;
create policy "salary_profiles_delete_admin"
  on public.salary_profiles for delete to authenticated
  using (public.has_role('admin'));

drop policy if exists "payroll_runs_select_payroll"
  on public.payroll_runs;
create policy "payroll_runs_select_payroll"
  on public.payroll_runs for select to authenticated
  using (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "payroll_runs_insert_admin_principal"
  on public.payroll_runs;
create policy "payroll_runs_insert_admin_principal"
  on public.payroll_runs for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "payroll_runs_update_admin_principal"
  on public.payroll_runs;
create policy "payroll_runs_update_admin_principal"
  on public.payroll_runs for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "payroll_runs_delete_admin"
  on public.payroll_runs;
create policy "payroll_runs_delete_admin"
  on public.payroll_runs for delete to authenticated
  using (public.has_role('admin'));

drop policy if exists "payslips_select_payroll" on public.payslips;
create policy "payslips_select_payroll"
  on public.payslips for select to authenticated
  using (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "payslips_insert_admin_principal"
  on public.payslips;
create policy "payslips_insert_admin_principal"
  on public.payslips for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "payslips_update_admin_principal"
  on public.payslips;
create policy "payslips_update_admin_principal"
  on public.payslips for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "payslips_delete_admin_principal"
  on public.payslips;
create policy "payslips_delete_admin_principal"
  on public.payslips for delete to authenticated
  using (public.has_role('admin', 'principal'));

drop policy if exists "salary_advances_select_payroll"
  on public.salary_advances;
create policy "salary_advances_select_payroll"
  on public.salary_advances for select to authenticated
  using (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "salary_advances_insert_admin_principal"
  on public.salary_advances;
create policy "salary_advances_insert_admin_principal"
  on public.salary_advances for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "salary_advances_update_admin_principal"
  on public.salary_advances;
create policy "salary_advances_update_admin_principal"
  on public.salary_advances for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "salary_advances_delete_admin"
  on public.salary_advances;
create policy "salary_advances_delete_admin"
  on public.salary_advances for delete to authenticated
  using (public.has_role('admin'));

-- Donations: finance trio only; teacher/parent/student: no access.
drop policy if exists "funds_select_finance" on public.funds;
create policy "funds_select_finance"
  on public.funds for select to authenticated
  using (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "funds_insert_finance" on public.funds;
create policy "funds_insert_finance"
  on public.funds for insert to authenticated
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "funds_update_finance" on public.funds;
create policy "funds_update_finance"
  on public.funds for update to authenticated
  using (public.has_role('admin', 'principal', 'accountant'))
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "funds_delete_admin" on public.funds;
create policy "funds_delete_admin"
  on public.funds for delete to authenticated
  using (public.has_role('admin'));

drop policy if exists "donations_select_finance" on public.donations;
create policy "donations_select_finance"
  on public.donations for select to authenticated
  using (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "donations_insert_finance" on public.donations;
create policy "donations_insert_finance"
  on public.donations for insert to authenticated
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "donations_update_finance" on public.donations;
create policy "donations_update_finance"
  on public.donations for update to authenticated
  using (public.has_role('admin', 'principal', 'accountant'))
  with check (public.has_role('admin', 'principal', 'accountant'));

drop policy if exists "donations_delete_admin" on public.donations;
create policy "donations_delete_admin"
  on public.donations for delete to authenticated
  using (public.has_role('admin'));

-- Table-level grants (RLS still restricts rows by role; anon gets
-- nothing). fee_vouchers / institution_settings re-asserted for the
-- new columns' sake — harmless if fix_table_grants.sql already ran.
grant select, insert, update, delete on
  public.fee_structures,
  public.student_concessions,
  public.fee_payments,
  public.salary_profiles,
  public.payroll_runs,
  public.payslips,
  public.salary_advances,
  public.funds,
  public.donations,
  public.fee_vouchers,
  public.institution_settings
to authenticated;


-- ----------------------------------------------------------------------------
-- Section 6: verification queries (read-only, commented out)
--   Run these after the file and share the results for confirmation.
--   Expected: 9 new tables; 4 seeded funds; late-fine columns with
--   late_fine_enabled = false; voucher discount/fine columns present;
--   36 policies on the new tables (4 per table).
-- ----------------------------------------------------------------------------
-- select table_name from information_schema.tables
-- where table_schema = 'public'
--   and table_name in ('fee_structures', 'student_concessions',
--                      'fee_payments', 'salary_profiles',
--                      'payroll_runs', 'payslips', 'salary_advances',
--                      'funds', 'donations')
-- order by table_name;
--
-- select name, type, is_active from public.funds order by type;
--
-- select column_name, data_type, column_default
-- from information_schema.columns
-- where table_schema = 'public'
--   and ((table_name = 'fee_vouchers'
--         and column_name in ('discount_amount', 'discount_reason',
--                             'late_fine_amount', 'late_fine_reason',
--                             'class_id'))
--        or (table_name = 'institution_settings'
--            and column_name like 'late_fine%'))
-- order by table_name, column_name;
--
-- select tablename, count(*) as policies
-- from pg_policies
-- where schemaname = 'public'
--   and tablename in ('fee_structures', 'student_concessions',
--                     'fee_payments', 'salary_profiles',
--                     'payroll_runs', 'payslips', 'salary_advances',
--                     'funds', 'donations')
-- group by tablename
-- order by tablename;
