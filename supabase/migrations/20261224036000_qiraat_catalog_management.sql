-- Phase 20: controlled catalog management for imams, narrators and transmission paths.
-- Catalog managers may create and maintain drafts, but cannot self-approve content.

begin;

insert into public.permissions (code, description)
values ('qiraat.catalog.manage', 'إدارة مسودات فهرس القراءات والأئمة والرواة والطرق دون اعتمادها')
on conflict (code) do update set description = excluded.description;

insert into public.role_permissions (role_id, permission_id)
select r.id, p.id
from public.roles r
cross join public.permissions p
where r.code = 'platform_admin'
  and p.code = 'qiraat.catalog.manage'
on conflict do nothing;

drop policy if exists qiraat_imams_catalog_manager_select on public.qiraat_imams;
create policy qiraat_imams_catalog_manager_select on public.qiraat_imams
for select to authenticated
using ((select private.has_permission('qiraat.catalog.manage')));

drop policy if exists qiraat_narrators_catalog_manager_select on public.qiraat_narrators;
create policy qiraat_narrators_catalog_manager_select on public.qiraat_narrators
for select to authenticated
using ((select private.has_permission('qiraat.catalog.manage')));

drop policy if exists transmission_paths_catalog_manager_select on public.transmission_paths;
create policy transmission_paths_catalog_manager_select on public.transmission_paths
for select to authenticated
using ((select private.has_permission('qiraat.catalog.manage')));

drop policy if exists qiraat_imams_catalog_manager_insert on public.qiraat_imams;
create policy qiraat_imams_catalog_manager_insert on public.qiraat_imams
for insert to authenticated
with check (
  (select private.has_permission('qiraat.catalog.manage'))
  and content_state in ('draft','under_review','needs_update','on_hold','withdrawn')
);

drop policy if exists qiraat_imams_catalog_manager_update on public.qiraat_imams;
create policy qiraat_imams_catalog_manager_update on public.qiraat_imams
for update to authenticated
using ((select private.has_permission('qiraat.catalog.manage')))
with check (
  (select private.has_permission('qiraat.catalog.manage'))
  and content_state in ('draft','under_review','needs_update','on_hold','withdrawn')
);

drop policy if exists qiraat_imams_catalog_manager_delete on public.qiraat_imams;
create policy qiraat_imams_catalog_manager_delete on public.qiraat_imams
for delete to authenticated
using ((select private.has_permission('qiraat.catalog.manage')) and content_state <> 'approved');

drop policy if exists qiraat_narrators_catalog_manager_insert on public.qiraat_narrators;
create policy qiraat_narrators_catalog_manager_insert on public.qiraat_narrators
for insert to authenticated
with check (
  (select private.has_permission('qiraat.catalog.manage'))
  and content_state in ('draft','under_review','needs_update','on_hold','withdrawn')
  and exists (select 1 from public.qiraat_imams i where i.id = imam_id)
);

drop policy if exists qiraat_narrators_catalog_manager_update on public.qiraat_narrators;
create policy qiraat_narrators_catalog_manager_update on public.qiraat_narrators
for update to authenticated
using ((select private.has_permission('qiraat.catalog.manage')))
with check (
  (select private.has_permission('qiraat.catalog.manage'))
  and content_state in ('draft','under_review','needs_update','on_hold','withdrawn')
  and exists (select 1 from public.qiraat_imams i where i.id = imam_id)
);

drop policy if exists qiraat_narrators_catalog_manager_delete on public.qiraat_narrators;
create policy qiraat_narrators_catalog_manager_delete on public.qiraat_narrators
for delete to authenticated
using ((select private.has_permission('qiraat.catalog.manage')) and content_state <> 'approved');

drop policy if exists transmission_paths_catalog_manager_insert on public.transmission_paths;
create policy transmission_paths_catalog_manager_insert on public.transmission_paths
for insert to authenticated
with check (
  (select private.has_permission('qiraat.catalog.manage'))
  and content_state in ('draft','under_review','needs_update','on_hold','withdrawn')
  and exists (select 1 from public.qiraat_narrators n where n.id = narrator_id)
);

drop policy if exists transmission_paths_catalog_manager_update on public.transmission_paths;
create policy transmission_paths_catalog_manager_update on public.transmission_paths
for update to authenticated
using ((select private.has_permission('qiraat.catalog.manage')))
with check (
  (select private.has_permission('qiraat.catalog.manage'))
  and content_state in ('draft','under_review','needs_update','on_hold','withdrawn')
  and exists (select 1 from public.qiraat_narrators n where n.id = narrator_id)
);

drop policy if exists transmission_paths_catalog_manager_delete on public.transmission_paths;
create policy transmission_paths_catalog_manager_delete on public.transmission_paths
for delete to authenticated
using ((select private.has_permission('qiraat.catalog.manage')) and content_state <> 'approved');

grant select, insert, update, delete on public.qiraat_imams, public.qiraat_narrators, public.transmission_paths to authenticated;

commit;
