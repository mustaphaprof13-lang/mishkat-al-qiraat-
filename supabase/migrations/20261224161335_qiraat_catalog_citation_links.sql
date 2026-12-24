-- Link catalog entities to traceable scientific citations.
-- Applied to Supabase project jsiqcukwssuvrkvoaxpy as 20261224161335.

create table if not exists public.qiraat_imam_citations (
  imam_id uuid not null references public.qiraat_imams(id) on delete cascade,
  citation_id uuid not null references public.citations(id) on delete restrict,
  created_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (imam_id, citation_id)
);
create table if not exists public.qiraat_narrator_citations (
  narrator_id uuid not null references public.qiraat_narrators(id) on delete cascade,
  citation_id uuid not null references public.citations(id) on delete restrict,
  created_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (narrator_id, citation_id)
);
create table if not exists public.transmission_path_citations (
  path_id uuid not null references public.transmission_paths(id) on delete cascade,
  citation_id uuid not null references public.citations(id) on delete restrict,
  created_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (path_id, citation_id)
);
create index if not exists qiraat_imam_citations_citation_idx on public.qiraat_imam_citations(citation_id);
create index if not exists qiraat_narrator_citations_citation_idx on public.qiraat_narrator_citations(citation_id);
create index if not exists transmission_path_citations_citation_idx on public.transmission_path_citations(citation_id);
alter table public.qiraat_imam_citations enable row level security;
alter table public.qiraat_narrator_citations enable row level security;
alter table public.transmission_path_citations enable row level security;
grant select, insert, delete on public.qiraat_imam_citations to authenticated;
grant select, insert, delete on public.qiraat_narrator_citations to authenticated;
grant select, insert, delete on public.transmission_path_citations to authenticated;

create policy qiraat_imam_citations_read_verified_or_manager on public.qiraat_imam_citations for select to authenticated using (
  (select private.has_permission('qiraat.catalog.manage'))
  or exists (select 1 from public.qiraat_imams i join public.citations c on c.id = qiraat_imam_citations.citation_id join public.sources s on s.id = c.source_id
    where i.id = qiraat_imam_citations.imam_id and i.content_state = 'approved'::public.content_status and c.verification_status = 'verified' and s.verification_status = 'verified')
);
create policy qiraat_imam_citations_insert_manager on public.qiraat_imam_citations for insert to authenticated with check (
  (select private.has_permission('qiraat.catalog.manage')) and exists (select 1 from public.qiraat_imams i where i.id = imam_id and i.content_state <> 'approved'::public.content_status)
);
create policy qiraat_imam_citations_delete_manager on public.qiraat_imam_citations for delete to authenticated using (
  (select private.has_permission('qiraat.catalog.manage')) and exists (select 1 from public.qiraat_imams i where i.id = imam_id and i.content_state <> 'approved'::public.content_status)
);

create policy qiraat_narrator_citations_read_verified_or_manager on public.qiraat_narrator_citations for select to authenticated using (
  (select private.has_permission('qiraat.catalog.manage'))
  or exists (select 1 from public.qiraat_narrators n join public.citations c on c.id = qiraat_narrator_citations.citation_id join public.sources s on s.id = c.source_id
    where n.id = qiraat_narrator_citations.narrator_id and n.content_state = 'approved'::public.content_status and c.verification_status = 'verified' and s.verification_status = 'verified')
);
create policy qiraat_narrator_citations_insert_manager on public.qiraat_narrator_citations for insert to authenticated with check (
  (select private.has_permission('qiraat.catalog.manage')) and exists (select 1 from public.qiraat_narrators n where n.id = narrator_id and n.content_state <> 'approved'::public.content_status)
);
create policy qiraat_narrator_citations_delete_manager on public.qiraat_narrator_citations for delete to authenticated using (
  (select private.has_permission('qiraat.catalog.manage')) and exists (select 1 from public.qiraat_narrators n where n.id = narrator_id and n.content_state <> 'approved'::public.content_status)
);

create policy transmission_path_citations_read_verified_or_manager on public.transmission_path_citations for select to authenticated using (
  (select private.has_permission('qiraat.catalog.manage'))
  or exists (select 1 from public.transmission_paths p join public.citations c on c.id = transmission_path_citations.citation_id join public.sources s on s.id = c.source_id
    where p.id = transmission_path_citations.path_id and p.content_state = 'approved'::public.content_status and c.verification_status = 'verified' and s.verification_status = 'verified')
);
create policy transmission_path_citations_insert_manager on public.transmission_path_citations for insert to authenticated with check (
  (select private.has_permission('qiraat.catalog.manage')) and exists (select 1 from public.transmission_paths p where p.id = path_id and p.content_state <> 'approved'::public.content_status)
);
create policy transmission_path_citations_delete_manager on public.transmission_path_citations for delete to authenticated using (
  (select private.has_permission('qiraat.catalog.manage')) and exists (select 1 from public.transmission_paths p where p.id = path_id and p.content_state <> 'approved'::public.content_status)
);
