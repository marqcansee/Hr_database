--проверить работоспособность
begin;

CREATE or replace function main.find_valid_applications(vac_id INT)
returns TABLE(applications_id INT, candidate_name TEXT, status TEXT)
language plpgsql
as $$
DECLARE
    array_skills TEXT[];
    ids INT[];
BEGIN
array_skills := ARRAY(SELECT s.skill_name from main.vacancies v
    join main.vacancy_skills vs using(vacancy_id)
    join main.skills s using(skill_id) where v.vacancy_id = vac_id and vs.skill_required = 'Required' order by s.skill_name);
ids := ARRAY(SELECT ap.applications_id from main.applications ap
    join main.candidate_skills cs  using(candidate_id)
    join main.skills s using(skill_id) where ap.vacancy_id = vac_id
    group by ap.applications_id having array_agg(s.skill_name ORDER BY s.skill_name) @> array_skills);

return QUERY SELECT ap.applications_id, c.candidate_full_name, ap.status from main.applications ap
    join main.candidates c using(candidate_id) where ap.applications_id = any(ids) ;
end;
$$;


commit;
