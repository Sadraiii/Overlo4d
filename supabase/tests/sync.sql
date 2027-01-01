\set ON_ERROR_STOP on
insert into auth.users values ('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');

create function public.expect(ok boolean, what text) returns void language plpgsql
as $$ begin if ok is not true then raise exception 'FAILED: %', what; end if; end $$;
-- Runs a statement that must be refused.
create function public.refused(statement text, what text) returns void language plpgsql
as $$
begin
    begin
        execute statement;
    exception when others then
        return;
    end;
    raise exception 'FAILED: %', what;
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
select expect((select count(*) from push_records('[{"id":"x","base_version":0,"data":"v1"}]')) = 1, 'a new record is stored');
select expect((select count(*) from push_records('[{"id":"x","base_version":0,"data":"stale"}]')) = 0, 'a stale change is not taken');
select expect((select count(*) from push_records(
    (select jsonb_build_array(jsonb_build_object('id', 'x', 'base_version', version, 'data', 'v2')) from sync_records))) = 1,
    'a change from the current version is taken');
select expect((select data from sync_records) = 'v2', 'the new value is stored');
select expect((select data from sync_history) = 'v1', 'the old value is kept');
select expect((select data from pull_records(0, 10)) = 'v2', 'pull returns it');
select expect((select count(*) from pull_records((select max(version) from sync_records), 10)) = 0, 'nothing newer');
select refused($$insert into sync_records values (auth.uid(), 'y', 1, 'z', now())$$, 'no direct insert');
select refused($$update sync_records set data = 'z'$$, 'no direct update');
select refused($$delete from sync_records$$, 'no direct delete');

set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000b';
select expect((select count(*) from sync_records) = 0, 'another account sees no records');
select expect((select count(*) from sync_history) = 0, 'another account sees no history');
select expect((select count(*) from pull_records(0, 10)) = 0, 'another account pulls nothing');
select expect((select count(*) from push_records('[{"id":"x","base_version":0,"data":"mine"}]')) = 1, 'the same ID is separate per account');
select delete_account();

set request.jwt.claim.sub = '';
select refused($$select push_records('[]')$$, 'no writing without an account');
select refused($$select delete_account()$$, 'no deleting without an account');
set role anon;
select refused($$select * from sync_records$$, 'signed-out visitors read nothing');
select refused($$select * from pull_records(0, 10)$$, 'signed-out visitors pull nothing');

reset role;
select expect((select count(*) from auth.users) = 1, 'the deleted account is gone');
select expect((select count(*) from sync_records) = 1, 'only its records went with it');
select expect((select data from sync_records) = 'v2', 'the other account is untouched');
