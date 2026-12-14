-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 8 verification (READ-ONLY, changes nothing)
-- Run AFTER supabase/phase8_daily.sql. Every row should say OK.
-- ============================================================================
select 'admission_applications table' as check_name,
  case when to_regclass('public.admission_applications') is not null
       then 'OK' else 'MISSING' end as result
union all
select 'library_books table',
  case when to_regclass('public.library_books') is not null
       then 'OK' else 'MISSING' end
union all
select 'library_issues table',
  case when to_regclass('public.library_issues') is not null
       then 'OK' else 'MISSING' end
union all
select 'documents table',
  case when to_regclass('public.documents') is not null
       then 'OK' else 'MISSING' end
union all
select 'notifications table',
  case when to_regclass('public.notifications') is not null
       then 'OK' else 'MISSING' end
union all
select 'library fine column (institution_settings.library_fine_per_day)',
  case when exists (
         select 1 from information_schema.columns
         where table_schema = 'public'
           and table_name = 'institution_settings'
           and column_name = 'library_fine_per_day')
       then 'OK' else 'MISSING' end
union all
select 'RLS enabled on all 5 tables',
  case when (select count(*) from pg_class
             where relnamespace = 'public'::regnamespace
               and relname in ('admission_applications', 'library_books',
                               'library_issues', 'documents',
                               'notifications')
               and relrowsecurity) = 5
       then 'OK' else 'CHECK' end
union all
select 'security policies (20 expected)',
  case when (select count(*) from pg_policies
             where schemaname = 'public'
               and tablename in ('admission_applications', 'library_books',
                                 'library_issues', 'documents',
                                 'notifications')) >= 20
       then 'OK' else 'CHECK count' end
union all
select 'documents storage bucket (private)',
  case when exists (
         select 1 from storage.buckets
         where id = 'documents' and public = false)
       then 'OK' else 'MISSING - create private bucket "documents"' end
union all
select 'documents storage policies (4 expected)',
  case when (select count(*) from pg_policies
             where schemaname = 'storage'
               and tablename = 'objects'
               and policyname like 'documents_%') >= 4
       then 'OK' else 'CHECK count' end;
