-- Encrypted sync records. The server only ever sees opaque IDs and ciphertext.
-- Everyone can read their own rows and nothing else; writes go through push_records,
-- which checks that each change was made from the current version.

create sequence public.sync_version;

create table public.sync_records (
    user_id uuid not null references auth.users (id) on delete cascade,
    id text not null check (length(id) between 1 and 128),
    version bigint not null,
    data text not null check (length(data) <= 2000000),
    updated_at timestamptz not null default now(),
    primary key (user_id, id)
);
create index sync_records_changes on public.sync_records (user_id, version);

-- Values that were replaced, kept 30 days so an overwritten edit can be recovered.
create table public.sync_history (
    user_id uuid not null references auth.users (id) on delete cascade,
    id text not null,
    version bigint not null,
    data text not null,
    replaced_at timestamptz not null default now(),
    primary key (user_id, id, version)
);
create index sync_history_age on public.sync_history (user_id, replaced_at);

alter table public.sync_records enable row level security;
alter table public.sync_history enable row level security;

revoke all on public.sync_records, public.sync_history from anon, authenticated;
revoke all on sequence public.sync_version from anon, authenticated;
grant select on public.sync_records, public.sync_history to authenticated;

create policy own_records on public.sync_records for select to authenticated using (user_id = auth.uid());
create policy own_history on public.sync_history for select to authenticated using (user_id = auth.uid());

create function public.pull_records(after_version bigint, page_size integer)
returns table (id text, version bigint, data text)
language sql stable security invoker set search_path = ''
as $$
    select r.id, r.version, r.data
    from public.sync_records r
    where r.user_id = auth.uid() and r.version > after_version
    order by r.version
    limit least(greatest(page_size, 1), 1000)
$$;

create function public.push_records(changes jsonb)
returns table (id text, version bigint)
language plpgsql security definer set search_path = ''
as $$
#variable_conflict use_column
declare
    owner uuid := auth.uid();
    change record;
    current_row public.sync_records%rowtype;
    next_version bigint;
begin
    if owner is null then
        raise exception 'Sign in first.';
    end if;
    if jsonb_array_length(changes) > 500 then
        raise exception 'Too many changes at once.';
    end if;
    -- One writer per account at a time, so versions are committed in order and a pull can't skip one.
    perform pg_advisory_xact_lock(hashtextextended(owner::text, 0));

    delete from public.sync_history h where h.user_id = owner and h.replaced_at < now() - interval '30 days';

    for change in
        select * from jsonb_to_recordset(changes) as c (id text, base_version bigint, data text)
    loop
        select * into current_row from public.sync_records r where r.user_id = owner and r.id = change.id;
        if coalesce(current_row.version, 0) <> change.base_version then
            continue;
        end if;
        next_version := nextval('public.sync_version');
        if current_row.version is null then
            insert into public.sync_records (user_id, id, version, data)
            values (owner, change.id, next_version, change.data);
        else
            insert into public.sync_history (user_id, id, version, data)
            values (owner, current_row.id, current_row.version, current_row.data);
            update public.sync_records r
            set version = next_version, data = change.data, updated_at = now()
            where r.user_id = owner and r.id = change.id;
        end if;
        return query select change.id, next_version;
    end loop;

    if (select count(*) from public.sync_records r where r.user_id = owner) > 200000 then
        raise exception 'This account holds too many records.';
    end if;
end
$$;

-- Removes the signed-in account; its records go with it.
create function public.delete_account()
returns void
language plpgsql security definer set search_path = ''
as $$
begin
    if auth.uid() is null then
        raise exception 'Sign in first.';
    end if;
    delete from auth.users u where u.id = auth.uid();
end
$$;

revoke execute on function public.pull_records(bigint, integer), public.push_records(jsonb), public.delete_account()
    from public, anon;
grant execute on function public.pull_records(bigint, integer), public.push_records(jsonb), public.delete_account()
    to authenticated;
