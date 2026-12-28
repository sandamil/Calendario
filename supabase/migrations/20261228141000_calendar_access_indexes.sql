set local lock_timeout = '2s';
set local statement_timeout = '10s';
create index calendar_audiences_account_idx on private.calendar_audiences (account);
create index calendar_group_people_person_idx on private.calendar_group_people (person);
create index calendar_rights_audience_idx on private.calendar_rights (audience);
