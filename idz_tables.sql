CREATE SCHEMA main;
begin;
create table  main.companies (
    company_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    company_name TEXT NOT NULL
);

create table main.skills (
    skill_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    skill_name TEXT NOT NULL
);

create table main.cities (
    city_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    city_name TEXT NOT NULL,
    country TEXT NOT NULL
);

create table main.vacancies (
    vacancy_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY ,
    company_id INT NOT NULL REFERENCES main.companies(company_id) ON DELETE CASCADE,
    vacancy_name TEXT NOT NULL,
    vacancy_city INT REFERENCES main.cities(city_id) ON DELETE RESTRICT,
    vacancy_format TEXT NOT NULL CHECK (vacancy_format in ('office','remote','hybrid')) DEFAULT 'office',
    vacancy_exp SMALLINT NOT NULL CHECK (vacancy_exp >= 0),
    vacancy_salary_from INT NOT NULL CHECK ( vacancy_salary_from >= 0 ),
    vacancy_is_open BOOLEAN NOT NULL DEFAULT true,
    CHECK ( (vacancy_format = 'remote')  = (vacancy_city is null)),
    UNIQUE not null distinct (company_id,vacancy_name,vacancy_city, vacancy_format)
);



create table main.vacancy_skills(
    vacancy_id INT NOT NULL REFERENCES main.vacancies(vacancy_id) ON DELETE CASCADE,
    skill_id INT NOT NULL REFERENCES main.skills(skill_id) ON DELETE CASCADE,
    skill_required TEXT NOT NULL CHECK (skill_required in ('Required','Preferred')) DEFAULT 'Required',
    PRIMARY KEY (vacancy_id,skill_id)
);

create table main.candidates(
    candidate_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_full_name TEXT NOT NULL,
    candidate_city INT NOT NULL REFERENCES main.cities(city_id) ON DELETE RESTRICT,
    candidate_birth_date DATE NOT NULL CHECK (candidate_birth_date < CURRENT_DATE),
    candidate_exp SMALLINT NOT NULL CHECK (candidate_exp >= 0)
);

create table main.candidate_skills(
    candidate_id INT NOT NULL REFERENCES main.candidates(candidate_id) ON DELETE CASCADE,
    skill_id INT NOT NULL REFERENCES main.skills(skill_id) ON DELETE CASCADE,
    PRIMARY KEY (candidate_id,skill_id)
);



create table main.applications (
    applications_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY ,
    vacancy_id INT NOT NULL REFERENCES main.vacancies(vacancy_id) ON DELETE CASCADE,
    candidate_id INT NOT NULL REFERENCES main.candidates(candidate_id) ON DELETE CASCADE,
    applied_at TIMESTAMP NOT NULL DEFAULT now(),
    status TEXT NOT NULL CHECK ( status in ('new','viewed','rejected','offer') ) default 'new',
    status_updated_at TIMESTAMP NOT NULL DEFAULT now()
);


CREATE UNIQUE INDEX applications_one_active
ON main.applications(candidate_id, vacancy_id)
WHERE status IN ('new','viewed','offer');

CREATE INDEX vacancies_company_id_index on main.vacancies(company_id);
CREATE INDEX vacancies_city_index on main.vacancies(vacancy_city);
CREATE INDEX candidates_city_index on main.candidates(candidate_city);
CREATE INDEX vacancy_skills_skill_id_index on main.vacancy_skills(skill_id);
CREATE INDEX candidate_skills_skill_id_index on main.candidate_skills(skill_id);
CREATE INDEX applications_vacancy_id_index on main.applications(vacancy_id);
CREATE INDEX applications_candidate_id_index on main.applications(candidate_id);
CREATE UNIQUE INDEX cities_norm_unique_index on main.cities (lower(trim(city_name)), lower(trim(country)));
CREATE UNIQUE INDEX skills_norm_unique_index on main.skills (lower(trim(skill_name)));
CREATE UNIQUE INDEX companies_norm_unique_index on main.companies (lower(trim(company_name)));
COMMIT;




