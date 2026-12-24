-- Consolidate catalog SELECT policies and restrict privileged RPC execution to signed-in users.
begin;

drop policy if exists qiraat_imams_catalog_manager_select on public.qiraat_imams;
drop policy if exists imams_read_approved on public.qiraat_imams;
create policy imams_read_approved_or_catalog_manager on public.qiraat_imams
for select to authenticated
using (content_state = 'approved' or (select private.has_permission('qiraat.catalog.manage')));

drop policy if exists qiraat_narrators_catalog_manager_select on public.qiraat_narrators;
drop policy if exists narrators_read_approved on public.qiraat_narrators;
create policy narrators_read_approved_or_catalog_manager on public.qiraat_narrators
for select to authenticated
using (content_state = 'approved' or (select private.has_permission('qiraat.catalog.manage')));

drop policy if exists transmission_paths_catalog_manager_select on public.transmission_paths;
drop policy if exists paths_read_approved on public.transmission_paths;
create policy paths_read_approved_or_catalog_manager on public.transmission_paths
for select to authenticated
using (content_state = 'approved' or (select private.has_permission('qiraat.catalog.manage')));

revoke execute on function public.publish_reading_rule(uuid) from public, anon;
revoke execute on function public.register_scientific_citation(uuid,text,text,text,text,text,text) from public, anon;
revoke execute on function public.register_scientific_source(text,text,text,text,integer,text,text,text,text,text,text) from public, anon;
revoke execute on function public.review_reading_rule(uuid,public.review_decision,text) from public, anon;

grant execute on function public.publish_reading_rule(uuid) to authenticated;
grant execute on function public.register_scientific_citation(uuid,text,text,text,text,text,text) to authenticated;
grant execute on function public.register_scientific_source(text,text,text,text,integer,text,text,text,text,text,text) to authenticated;
grant execute on function public.review_reading_rule(uuid,public.review_decision,text) to authenticated;

commit;
