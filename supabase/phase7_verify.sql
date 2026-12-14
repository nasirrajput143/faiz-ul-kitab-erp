-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 7 verification (READ-ONLY, changes nothing)
-- Run AFTER supabase/phase7_operations.sql. Every row should say OK.
-- ============================================================================
select 'calendar_events table' as check_name,
  case when to_regclass('public.calendar_events') is not null
       then 'OK' else 'MISSING' end as result
union all
select 'leave_applications table',
  case when to_regclass('public.leave_applications') is not null
       then 'OK' else 'MISSING' end
union all
select 'audit_logs table',
  case when to_regclass('public.audit_logs') is not null
       then 'OK' else 'MISSING' end
union all
select 'device_tokens table',
  case when to_regclass('public.device_tokens') is not null
       then 'OK' else 'MISSING' end
union all
select 'RLS enabled on all 4 tables',
  case when (select count(*) from pg_class
             where relnamespace = 'public'::regnamespace
               and relname in ('calendar_events','leave_applications',
                               'audit_logs','device_tokens')
               and relrowsecurity) = 4
       then 'OK' else 'CHECK' end
union all
select 'security policies (14 expected)',
  case when (select count(*) from pg_policies
             where schemaname = 'public'
               and tablename in ('calendar_events','leave_applications',
                                 'audit_logs','device_tokens')) >= 14
       then 'OK' else 'CHECK count' end;
