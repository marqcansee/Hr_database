begin;
CREATE or replace view main.check_vacancies AS
SELECT vac.vacancy_id, vac.vacancy_name, com.company_name, main.cities.city_name, vac.vacancy_format,
    vac.vacancy_exp, vac.vacancy_salary_from, vac.vacancy_is_open
    from main.vacancies vac join main.companies com using (company_id)
    left join main.cities on vac.vacancy_city = cities.city_id;

create VIEW main.candidates_full_info as
    select c.candidate_id, c.candidate_full_name, main.cities.city_name, c.candidate_birth_date,
           c.candidate_exp, array_agg(s.skill_name) as skills from main.candidates c
               join main.cities on c.candidate_city = main.cities.city_id
               left join main.candidate_skills cs  USING(candidate_id)
               left join main.skills s USING (skill_id) GROUP BY c.candidate_id, main.cities.city_name;

create VIEW main.vacancies_full_info as
    SELECT v.vacancy_id,
    v.vacancy_name,
    array_agg(s.skill_name ORDER BY s.skill_name) AS skills
    FROM main.vacancies v
    JOIN main.vacancy_skills vs USING (vacancy_id)
    JOIN main.skills s USING (skill_id)
    GROUP BY v.vacancy_id;

commit;

