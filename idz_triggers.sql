begin;

CREATE or replace function check_vacancy_trigger_func()
RETURNS trigger
language plpgsql
as $$
BEGIN
    if NOT EXISTS (select 1 from main.vacancies where vacancy_id = new.vacancy_id ) THEN
        raise exception 'Такой вакансии не существует';
    elsif (select main.vacancies.vacancy_is_open from main.vacancies where vacancy_id = new.vacancy_id) = false THEN
        raise exception 'Нельзя откликнуться на закрытую вакансию';
    else
        return new;
    end if;
end;
$$;

CREATE or replace function application_change_status()
RETURNS trigger
language plpgsql
as $$
begin
    if (OLD.status = 'rejected' and (NEW.status in ('new','offer','viewed'))) THEN
        raise exception 'Переход статуса из rejected невозможен';
    elsif (OLD.status = 'offer' and (NEW.status in ('new','viewed','rejected'))) THEN
        raise exception 'Переход статуса из offer невозможен';
    end if;

    return NEW;
end;
$$;

create or replace function status_updated_at()
RETURNS trigger
language plpgsql
as $$
begin
    new.status_updated_at := now();
    return new;
end;
$$;

create or replace function application_cd()
RETURNS trigger
language plpgsql
as $$
begin 
    if exists (select 1 from main.applications ap where ap.vacancy_id = new.vacancy_id
    and ap.candidate_id = new.candidate_id and ap.status = 'rejected' and now() - ap.status_updated_at < '120 days'::interval) THEN
        raise exception 'Повторный отклик на вакансию доступен спустя 120 дней после последнего отказа';
    end if;
    return new;
end;
$$;

Create or replace trigger check_open_trigger
BEFORE INSERT on main.applications
for each row
execute function check_vacancy_trigger_func();

create or replace trigger application_change_status_trigger
BEFORE UPDATE on  main.applications
for each row
execute function application_change_status();

create or replace trigger status_updated_at_trigger
before update of status on main.applications
for each row
execute function status_updated_at();

create or replace trigger application_cd_trigger
before insert on main.applications
for each row
execute function application_cd();

commit;
