--
-- PostgreSQL database dump
--

\restrict NwFhDJId3scYlRFuRydVqucu5yhX45EkInG65lTyFHFvlWucY6211gY8wrtqkyT

-- Dumped from database version 18.6 (Postgres.app)
-- Dumped by pg_dump version 18.6 (Postgres.app)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: main; Type: SCHEMA; Schema: -; Owner: reflectionmarq
--

CREATE SCHEMA main;


ALTER SCHEMA main OWNER TO reflectionmarq;

--
-- Name: find_valid_applications(integer); Type: FUNCTION; Schema: main; Owner: reflectionmarq
--

CREATE FUNCTION main.find_valid_applications(vac_id integer) RETURNS TABLE(applications_id integer, candidate_name text, status text)
    LANGUAGE plpgsql
    AS $$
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


ALTER FUNCTION main.find_valid_applications(vac_id integer) OWNER TO reflectionmarq;

--
-- Name: application_cd(); Type: FUNCTION; Schema: public; Owner: reflectionmarq
--

CREATE FUNCTION public.application_cd() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin 
    if exists (select 1 from main.applications ap where ap.vacancy_id = new.vacancy_id
    and ap.candidate_id = new.candidate_id and ap.status = 'rejected' and now() - ap.status_updated_at < '120 days'::interval) THEN
        raise exception 'Повторный отклик на вакансию доступен спустя 120 дней после последнего отказа';
    end if;
    return new;
end;
$$;


ALTER FUNCTION public.application_cd() OWNER TO reflectionmarq;

--
-- Name: application_change_status(); Type: FUNCTION; Schema: public; Owner: reflectionmarq
--

CREATE FUNCTION public.application_change_status() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
    if (OLD.status = 'rejected' and (NEW.status in ('new','offer','viewed'))) THEN
        raise exception 'Переход статуса из rejected невозможен';
    elsif (OLD.status = 'offer' and (NEW.status in ('new','viewed','rejected'))) THEN
        raise exception 'Переход статуса из offer невозможен';
    end if;

    return NEW;
end;
$$;


ALTER FUNCTION public.application_change_status() OWNER TO reflectionmarq;

--
-- Name: check_vacancy_trigger_func(); Type: FUNCTION; Schema: public; Owner: reflectionmarq
--

CREATE FUNCTION public.check_vacancy_trigger_func() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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


ALTER FUNCTION public.check_vacancy_trigger_func() OWNER TO reflectionmarq;

--
-- Name: find_valid_applications(integer); Type: FUNCTION; Schema: public; Owner: reflectionmarq
--

CREATE FUNCTION public.find_valid_applications(vac_id integer) RETURNS TABLE(applications_id integer, candidate_name text, status text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    array_skills TEXT[];
    ids INT[];
BEGIN
array_skills := ARRAY(SELECT s.skill_name from main.vacancies v
    join main.vacancy_skills vs using(vacancy_id)
    join main.skills s using(skill_id) where v.vacancy_id = vac_id order by s.skill_name);
ids := ARRAY(SELECT ap.applications_id from main.applications ap
    join main.candidate_skills cs  using(candidate_id)
    join main.skills s using(skill_id) where ap.vacancy_id = vac_id
    group by applications_id having array_agg(s.skill_name ORDER BY s.skill_name) = array_skills);

return QUERY SELECT ap.applications_id, c.candidate_full_name, ap.status from main.applications ap
    join main.candidates c using(candidate_id) where ap.applications_id = any(ids) ;
end;
$$;


ALTER FUNCTION public.find_valid_applications(vac_id integer) OWNER TO reflectionmarq;

--
-- Name: status_updated_at(); Type: FUNCTION; Schema: public; Owner: reflectionmarq
--

CREATE FUNCTION public.status_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
    new.status_updated_at := now();
    return new;
end;
$$;


ALTER FUNCTION public.status_updated_at() OWNER TO reflectionmarq;

--
-- Name: valid_name_func(); Type: FUNCTION; Schema: public; Owner: reflectionmarq
--

CREATE FUNCTION public.valid_name_func() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
    if tg_table_name = 'skills' then
        new.skill_name := lower(trim(new.skill_name));
    elsif tg_table_name = 'cities' then
        new.city_name := lower(trim(new.city_name));
    elsif tg_table_name = 'companies' then
        new.company_name := lower(trim(new.company_name));
    end if;
    return NEW;
end;
$$;


ALTER FUNCTION public.valid_name_func() OWNER TO reflectionmarq;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: applications; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.applications (
    applications_id integer NOT NULL,
    vacancy_id integer NOT NULL,
    candidate_id integer NOT NULL,
    applied_at timestamp without time zone DEFAULT now() NOT NULL,
    status text DEFAULT 'new'::text NOT NULL,
    status_updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT applications_status_check CHECK ((status = ANY (ARRAY['new'::text, 'viewed'::text, 'rejected'::text, 'offer'::text])))
);


ALTER TABLE main.applications OWNER TO reflectionmarq;

--
-- Name: applications_applications_id_seq; Type: SEQUENCE; Schema: main; Owner: reflectionmarq
--

ALTER TABLE main.applications ALTER COLUMN applications_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME main.applications_applications_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: candidate_skills; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.candidate_skills (
    candidate_id integer NOT NULL,
    skill_id integer NOT NULL
);


ALTER TABLE main.candidate_skills OWNER TO reflectionmarq;

--
-- Name: candidates; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.candidates (
    candidate_id integer NOT NULL,
    candidate_full_name text NOT NULL,
    candidate_city integer NOT NULL,
    candidate_birth_date date NOT NULL,
    candidate_exp smallint NOT NULL,
    CONSTRAINT candidates_candidate_birth_date_check CHECK ((candidate_birth_date < CURRENT_DATE)),
    CONSTRAINT candidates_candidate_exp_check CHECK ((candidate_exp >= 0))
);


ALTER TABLE main.candidates OWNER TO reflectionmarq;

--
-- Name: candidates_candidate_id_seq; Type: SEQUENCE; Schema: main; Owner: reflectionmarq
--

ALTER TABLE main.candidates ALTER COLUMN candidate_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME main.candidates_candidate_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: candidates_full_info; Type: VIEW; Schema: main; Owner: reflectionmarq
--

CREATE VIEW main.candidates_full_info AS
SELECT
    NULL::integer AS candidate_id,
    NULL::text AS candidate_full_name,
    NULL::text AS city_name,
    NULL::date AS candidate_birth_date,
    NULL::smallint AS candidate_exp,
    NULL::text[] AS skills;


ALTER VIEW main.candidates_full_info OWNER TO reflectionmarq;

--
-- Name: cities; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.cities (
    city_id integer NOT NULL,
    city_name text NOT NULL,
    country text NOT NULL
);


ALTER TABLE main.cities OWNER TO reflectionmarq;

--
-- Name: companies; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.companies (
    company_id integer NOT NULL,
    company_name text NOT NULL
);


ALTER TABLE main.companies OWNER TO reflectionmarq;

--
-- Name: vacancies; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.vacancies (
    vacancy_id integer NOT NULL,
    company_id integer NOT NULL,
    vacancy_name text NOT NULL,
    vacancy_city integer,
    vacancy_format text DEFAULT 'office'::text NOT NULL,
    vacancy_exp smallint NOT NULL,
    vacancy_salary_from integer NOT NULL,
    vacancy_is_open boolean DEFAULT true NOT NULL,
    CONSTRAINT vacancies_check CHECK (((vacancy_city IS NULL) OR (vacancy_format <> 'remote'::text))),
    CONSTRAINT vacancies_vacancy_exp_check CHECK ((vacancy_exp >= 0)),
    CONSTRAINT vacancies_vacancy_format_check CHECK ((vacancy_format = ANY (ARRAY['office'::text, 'remote'::text, 'hybrid'::text]))),
    CONSTRAINT vacancies_vacancy_salary_from_check CHECK ((vacancy_salary_from >= 0))
);


ALTER TABLE main.vacancies OWNER TO reflectionmarq;

--
-- Name: check_vacancies; Type: VIEW; Schema: main; Owner: reflectionmarq
--

CREATE VIEW main.check_vacancies AS
 SELECT vac.vacancy_id,
    vac.vacancy_name,
    com.company_name,
    cities.city_name,
    vac.vacancy_format,
    vac.vacancy_exp,
    vac.vacancy_salary_from,
    vac.vacancy_is_open
   FROM ((main.vacancies vac
     JOIN main.companies com USING (company_id))
     LEFT JOIN main.cities ON ((vac.vacancy_city = cities.city_id)));


ALTER VIEW main.check_vacancies OWNER TO reflectionmarq;

--
-- Name: cities_city_id_seq; Type: SEQUENCE; Schema: main; Owner: reflectionmarq
--

ALTER TABLE main.cities ALTER COLUMN city_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME main.cities_city_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: companies_company_id_seq; Type: SEQUENCE; Schema: main; Owner: reflectionmarq
--

ALTER TABLE main.companies ALTER COLUMN company_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME main.companies_company_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: skills; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.skills (
    skill_id integer NOT NULL,
    skill_name text NOT NULL
);


ALTER TABLE main.skills OWNER TO reflectionmarq;

--
-- Name: skills_skill_id_seq; Type: SEQUENCE; Schema: main; Owner: reflectionmarq
--

ALTER TABLE main.skills ALTER COLUMN skill_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME main.skills_skill_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vacancies_full_info; Type: VIEW; Schema: main; Owner: reflectionmarq
--

CREATE VIEW main.vacancies_full_info AS
SELECT
    NULL::integer AS vacancy_id,
    NULL::text AS vacancy_name,
    NULL::text[] AS skills;


ALTER VIEW main.vacancies_full_info OWNER TO reflectionmarq;

--
-- Name: vacancies_vacancy_id_seq; Type: SEQUENCE; Schema: main; Owner: reflectionmarq
--

ALTER TABLE main.vacancies ALTER COLUMN vacancy_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME main.vacancies_vacancy_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vacancy_skills; Type: TABLE; Schema: main; Owner: reflectionmarq
--

CREATE TABLE main.vacancy_skills (
    vacancy_id integer NOT NULL,
    skill_id integer NOT NULL,
    skill_required text DEFAULT 'Required'::text NOT NULL,
    CONSTRAINT vacancy_skills_skill_required_check CHECK ((skill_required = ANY (ARRAY['Required'::text, 'Preferred'::text])))
);


ALTER TABLE main.vacancy_skills OWNER TO reflectionmarq;

--
-- Data for Name: applications; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.applications (applications_id, vacancy_id, candidate_id, applied_at, status, status_updated_at) FROM stdin;
3	3	3	2026-02-10 09:15:00	new	2026-02-10 09:15:00
7	7	7	2026-03-05 12:45:00	new	2026-03-05 12:45:00
11	12	12	2026-02-20 10:00:00	new	2026-02-20 10:00:00
12	13	2	2026-03-03 11:20:00	new	2026-03-03 11:20:00
14	15	15	2026-02-11 14:40:00	new	2026-02-11 14:40:00
16	17	17	2026-02-28 10:50:00	new	2026-02-28 10:50:00
18	19	19	2026-03-09 15:30:00	new	2026-03-09 15:30:00
20	21	21	2026-03-14 11:10:00	new	2026-03-14 11:10:00
23	24	24	2026-03-02 10:05:00	new	2026-03-02 10:05:00
25	26	26	2026-01-16 08:40:00	new	2026-01-16 08:40:00
27	28	28	2026-02-08 16:45:00	new	2026-02-08 16:45:00
29	30	30	2026-01-22 15:15:00	new	2026-01-22 15:15:00
31	32	32	2026-03-13 14:20:00	new	2026-03-13 14:20:00
33	34	34	2026-01-27 13:45:00	new	2026-01-27 13:45:00
35	36	36	2026-02-13 09:55:00	new	2026-02-13 09:55:00
37	38	38	2026-03-10 08:50:00	new	2026-03-10 08:50:00
39	40	40	2026-01-21 16:25:00	new	2026-01-21 16:25:00
41	43	43	2026-03-15 09:35:00	new	2026-03-15 09:35:00
44	48	47	2026-02-15 12:40:00	new	2026-02-15 12:40:00
46	51	49	2026-02-19 11:30:00	new	2026-02-19 11:30:00
47	52	50	2026-01-23 14:00:00	new	2026-01-23 14:00:00
49	3	14	2026-03-17 09:05:00	new	2026-03-17 09:05:00
51	7	16	2026-03-19 12:15:00	new	2026-03-19 12:15:00
53	12	18	2026-03-21 11:45:00	new	2026-03-21 11:45:00
54	13	19	2026-03-22 14:30:00	new	2026-03-22 14:30:00
56	17	21	2026-03-24 16:05:00	new	2026-03-24 16:05:00
58	21	23	2026-03-26 13:55:00	new	2026-03-26 13:55:00
59	36	25	2026-03-27 15:20:00	new	2026-03-27 15:20:00
1	1	1	2026-01-15 10:30:00	offer	2026-01-17 10:30:00
2	2	2	2026-02-02 14:05:00	viewed	2026-02-05 14:05:00
4	4	4	2026-01-20 17:40:00	rejected	2026-01-25 17:40:00
5	5	5	2026-03-01 11:00:00	offer	2026-03-02 11:00:00
6	6	6	2026-02-25 16:20:00	viewed	2026-02-27 16:20:00
8	8	8	2026-03-12 08:30:00	viewed	2026-03-16 08:30:00
9	9	9	2026-01-28 13:10:00	offer	2026-02-02 13:10:00
10	10	10	2026-02-14 15:55:00	rejected	2026-02-15 15:55:00
13	14	14	2026-01-18 09:00:00	viewed	2026-01-22 09:00:00
15	16	16	2026-03-06 16:15:00	rejected	2026-03-07 16:15:00
17	18	18	2026-01-25 12:00:00	viewed	2026-01-28 12:00:00
19	20	20	2026-02-05 09:45:00	offer	2026-02-10 09:45:00
21	22	22	2026-01-30 17:00:00	rejected	2026-02-01 17:00:00
22	23	23	2026-02-18 13:25:00	viewed	2026-02-21 13:25:00
24	25	25	2026-02-22 14:55:00	offer	2026-02-27 14:55:00
26	27	27	2026-03-11 12:35:00	viewed	2026-03-13 12:35:00
28	29	29	2026-03-04 09:25:00	rejected	2026-03-08 09:25:00
30	31	31	2026-02-26 11:55:00	viewed	2026-02-27 11:55:00
32	33	33	2026-02-03 10:35:00	offer	2026-02-06 10:35:00
34	35	35	2026-03-07 17:20:00	viewed	2026-03-12 17:20:00
36	37	37	2026-01-19 12:30:00	rejected	2026-01-21 12:30:00
38	39	39	2026-02-17 14:10:00	viewed	2026-02-21 14:10:00
40	42	42	2026-02-24 11:15:00	offer	2026-02-25 11:15:00
42	45	44	2026-02-06 15:45:00	viewed	2026-02-09 15:45:00
43	47	46	2026-03-12 13:00:00	rejected	2026-03-16 13:00:00
45	50	48	2026-03-08 16:00:00	viewed	2026-03-09 16:00:00
48	1	13	2026-03-16 10:10:00	viewed	2026-03-20 10:10:00
50	5	15	2026-03-18 15:25:00	rejected	2026-03-19 15:25:00
52	9	17	2026-03-20 17:35:00	viewed	2026-03-23 17:35:00
55	15	20	2026-03-23 10:25:00	viewed	2026-03-24 10:25:00
57	20	22	2026-03-25 09:15:00	rejected	2026-03-28 09:15:00
\.


--
-- Data for Name: candidate_skills; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.candidate_skills (candidate_id, skill_id) FROM stdin;
1	1
1	2
1	3
1	8
1	9
2	4
2	2
2	3
2	9
3	5
3	6
3	7
3	15
3	16
4	10
4	8
4	9
4	17
5	1
5	13
5	2
5	20
6	11
6	10
6	9
7	12
7	2
7	3
7	8
8	1
8	9
9	1
9	2
9	8
9	9
9	14
10	2
10	1
10	20
10	3
11	5
11	7
11	9
12	5
12	6
12	7
12	1
12	14
13	1
13	10
13	9
13	17
14	5
14	7
14	16
14	15
15	4
15	2
15	8
16	2
16	20
16	1
17	10
17	8
17	9
18	6
18	7
18	5
19	1
19	2
19	14
20	12
20	3
20	8
21	1
21	13
21	20
22	5
22	16
22	15
22	7
23	4
23	3
23	9
24	2
24	20
24	3
25	8
25	17
25	10
25	9
26	10
26	9
27	11
27	10
27	9
28	6
28	7
28	16
29	5
29	7
29	9
30	1
30	3
30	18
30	19
31	10
31	17
31	8
31	1
32	5
32	7
32	15
32	16
33	4
33	2
33	14
33	9
34	1
34	2
34	9
34	8
35	2
35	1
35	14
36	1
36	13
36	20
36	2
37	11
37	10
37	2
38	7
38	5
38	6
38	16
39	2
39	1
39	20
40	5
40	15
40	16
41	4
41	2
41	8
41	14
42	1
42	2
42	3
42	20
43	1
43	2
43	3
43	9
44	2
44	1
44	19
45	1
45	8
45	17
45	9
46	12
46	2
46	3
46	8
47	5
47	6
47	16
48	10
48	8
48	9
49	12
49	3
49	18
50	6
50	7
50	5
50	15
\.


--
-- Data for Name: candidates; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.candidates (candidate_id, candidate_full_name, candidate_city, candidate_birth_date, candidate_exp) FROM stdin;
1	Анна Смирнова	1	1995-04-12	4
2	Дмитрий Козлов	2	1993-08-25	6
3	Мария Петрова	3	1998-02-14	2
4	Иван Соколов	4	1990-11-03	7
5	Елена Волкова	1	1996-06-30	3
6	Алексей Морозов	5	1988-01-19	10
7	Ольга Новикова	8	1997-09-08	3
8	Сергей Лебедев	9	2001-03-22	1
9	Наталья Кузнецова	1	1992-12-05	8
10	Павел Федоров	3	1999-07-17	2
11	Андрей Белов	2	1994-05-11	5
12	Юлия Орлова	12	2000-10-01	2
13	Максим Захаров	6	1996-01-15	4
14	Екатерина Соловьева	7	1999-11-27	2
15	Артем Титов	10	1991-04-03	7
16	Оксана Борисова	11	1998-08-19	3
17	Николай Чернов	13	1989-02-08	9
18	Татьяна Королева	14	1997-05-23	3
19	Владимир Абрамов	15	1990-09-30	8
20	Светлана Герасимова	4	1994-12-12	5
21	Константин Ефимов	5	1993-03-05	6
22	Ирина Данилова	6	2000-06-18	1
23	Роман Киселев	7	1992-10-09	7
24	Галина Орехова	8	1995-07-07	4
25	Виктор Панов	9	1987-01-25	12
26	Людмила Савельева	10	1991-05-16	6
27	Григорий Тарасов	11	1986-08-08	13
28	Надежда Жукова	12	1998-04-01	2
29	Станислав Комаров	13	1999-09-19	2
30	Вера Быкова	14	1995-02-27	4
31	Игорь Маслов	15	1990-06-11	8
32	Алина Власова	1	2001-12-03	1
33	Тимур Сергеев	2	1993-07-29	6
34	Ксения Рудакова	3	1997-10-14	3
35	Федор Поляков	4	1994-03-21	5
36	Инна Куликова	5	1996-11-30	4
37	Юрий Макаров	6	1989-04-17	11
38	Валентина Зуева	7	1999-01-09	2
39	Борис Фролов	8	1997-08-05	3
40	Марина Шестакова	9	1992-05-28	6
41	Антон Гусев	10	1991-09-22	7
42	Полина Климова	11	2000-02-11	1
43	Денис Лазарев	12	1993-06-24	5
44	Ольга Медведева	13	1998-10-02	2
45	Евгений Антонов	14	1990-03-15	9
46	Яна Богданова	15	1999-05-06	2
47	Валерий Ковалев	1	1988-11-11	11
48	Лариса Павлова	2	1993-08-30	5
49	Кирилл Соболев	3	2002-01-27	0
50	Жанна Ершова	4	1996-09-14	3
\.


--
-- Data for Name: cities; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.cities (city_id, city_name, country) FROM stdin;
1	Москва	Россия
2	Санкт-Петербург	Россия
3	Казань	Россия
4	Новосибирск	Россия
5	Екатеринбург	Россия
6	Нижний Новгород	Россия
7	Самара	Россия
8	Минск	Беларусь
9	Алматы	Казахстан
10	Лондон	Великобритания
11	Берлин	Германия
12	Варшава	Польша
13	Тбилиси	Грузия
14	Ереван	Армения
15	Астана	Казахстан
\.


--
-- Data for Name: companies; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.companies (company_id, company_name) FROM stdin;
1	Яндекс
2	Сбер
3	Тинькофф
4	Авито
5	Ozon
6	VK
7	МТС
8	Ростелеком
9	Газпром нефть
10	Банк открытие
\.


--
-- Data for Name: skills; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.skills (skill_id, skill_name) FROM stdin;
1	Python
2	Sql
3	PostgreSQL
4	Java
5	JavaScript
6	typeScript
7	React
8	Docker
9	Git
10	Linux
11	C++
12	Go
13	Machine learning
14	Rest API
15	HTML
16	CSS
17	Kubernetes
18	Redis
19	Kafka
20	Pandas
\.


--
-- Data for Name: vacancies; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.vacancies (vacancy_id, company_id, vacancy_name, vacancy_city, vacancy_format, vacancy_exp, vacancy_salary_from, vacancy_is_open) FROM stdin;
1	1	Backend разработчик (python)	1	office	2	200000	t
2	2	Java разработчик	1	office	3	280000	t
3	3	Frontend разработчик (React)	1	office	1	150000	t
4	4	Devops инженер	1	hybrid	4	300000	t
5	1	ML инженер	1	office	2	260000	t
6	6	C++ разработчик	2	office	5	320000	t
7	5	Go разработчик	1	hybrid	2	240000	t
8	3	Junior python разработчик	2	office	0	90000	t
9	2	Team lead (python)	1	hybrid	6	450000	t
10	4	Аналитик данных	1	office	1	140000	t
11	6	Frontend разработчик (React, middle)	2	office	2	180000	f
12	5	Fullstack разработчик	1	hybrid	3	260000	t
13	7	Backend разработчик (Java)	1	office	3	270000	t
14	8	Системный администратор	5	office	2	130000	t
15	9	Data engineer	2	office	3	250000	t
16	10	Backend разработчик	1	hybrid	2	220000	t
17	1	Frontend разработчик (TypeScript)	1	office	2	190000	t
18	2	Devops инженер (kubernetes)	1	office	4	320000	t
19	3	Системный аналитик	\N	remote	2	180000	t
20	4	Backend разработчик (Go)	1	office	3	280000	t
21	5	ML инженер (рекомендации)	1	office	3	300000	t
22	6	Backend разработчик (Go, highload)	2	office	4	330000	t
23	7	Frontend разработчик (React, senior)	1	office	5	340000	t
24	1	Аналитик данных (продуктовый)	\N	remote	2	170000	t
25	2	Инженер данных	1	hybrid	3	260000	t
26	8	Сетевой инженер	7	office	2	120000	t
27	9	C++ разработчик (встраиваемые системы)	2	office	4	310000	t
28	10	Devops инженер	1	office	3	240000	t
29	4	Frontend разработчик	3	office	2	160000	t
30	5	Backend разработчик (python, highload)	1	office	4	300000	t
31	1	Sre инженер	1	hybrid	4	350000	t
32	6	Frontend разработчик	3	office	1	140000	t
33	7	Java разработчик (backend)	1	office	3	260000	t
34	2	Python разработчик (банк)	1	office	2	230000	t
35	8	IT-аналитик	5	office	2	140000	t
36	9	Вata scientist	2	hybrid	3	290000	t
37	1	С++ разработчик (backend)	1	office	3	280000	t
38	3	React разработчик	1	office	2	200000	t
39	5	Аналитик данных	1	hybrid	1	150000	t
40	4	Frontend разработчик (JavaScript)	1	office	3	210000	t
41	6	Devops инженер (sre)	2	office	5	360000	f
42	2	Team lead (Java)	1	office	7	480000	t
43	7	Backend разработчик (Python, data)	1	hybrid	3	250000	t
44	1	ML инженер (NLP)	1	office	4	340000	t
45	3	Инженер данных	1	office	2	200000	t
46	8	Linux администратор	6	office	2	110000	f
47	9	Backend разработчик (Python)	2	office	2	240000	t
48	5	Frontend разработчик (next.js)	1	office	3	230000	t
49	4	Backend разработчик (Java, highload)	1	office	5	380000	f
50	10	Системный администратор (Linux)	1	office	3	150000	t
51	2	Mlops инженер	\N	remote	3	300000	t
52	7	Frontend разработчик (vue)	1	office	2	180000	t
\.


--
-- Data for Name: vacancy_skills; Type: TABLE DATA; Schema: main; Owner: reflectionmarq
--

COPY main.vacancy_skills (vacancy_id, skill_id, skill_required) FROM stdin;
1	1	Required
1	2	Required
1	3	Required
1	9	Required
1	8	Preferred
2	4	Required
2	2	Required
2	3	Required
2	9	Preferred
3	5	Required
3	6	Required
3	7	Required
3	15	Preferred
3	16	Preferred
4	10	Required
4	8	Required
4	9	Required
4	17	Preferred
5	1	Required
5	13	Required
5	2	Preferred
5	20	Preferred
6	11	Required
6	10	Required
6	9	Preferred
7	12	Required
7	2	Required
7	3	Required
7	8	Preferred
8	1	Required
8	9	Required
9	1	Required
9	2	Required
9	8	Required
9	9	Required
9	14	Preferred
10	2	Required
10	1	Required
10	20	Required
10	3	Preferred
11	5	Required
11	7	Required
11	6	Preferred
12	5	Required
12	6	Required
12	7	Required
12	1	Required
12	14	Preferred
13	4	Required
13	2	Required
13	3	Required
13	8	Preferred
14	10	Required
14	8	Preferred
14	9	Preferred
15	1	Required
15	2	Required
15	19	Required
15	8	Preferred
16	1	Required
16	2	Required
16	9	Required
17	6	Required
17	7	Required
17	5	Required
17	16	Preferred
18	17	Required
18	8	Required
18	10	Required
18	9	Required
19	2	Required
19	14	Preferred
19	1	Preferred
20	12	Required
20	3	Required
20	8	Required
20	18	Preferred
21	1	Required
21	13	Required
21	20	Required
22	12	Required
22	10	Required
22	3	Required
22	18	Required
22	19	Preferred
23	7	Required
23	6	Required
23	5	Required
23	16	Required
23	15	Preferred
24	2	Required
24	1	Required
24	20	Required
25	1	Required
25	2	Required
25	19	Required
25	9	Preferred
26	10	Required
26	9	Preferred
27	11	Required
27	10	Required
27	9	Required
28	8	Required
28	17	Required
28	10	Required
29	5	Required
29	7	Required
29	16	Preferred
30	1	Required
30	3	Required
30	18	Required
30	19	Required
30	8	Preferred
31	10	Required
31	17	Required
31	8	Required
31	1	Preferred
32	5	Required
32	7	Required
32	15	Preferred
32	16	Preferred
33	4	Required
33	2	Required
33	14	Required
33	9	Preferred
34	1	Required
34	2	Required
34	9	Required
34	8	Preferred
35	2	Required
35	1	Preferred
35	14	Preferred
36	1	Required
36	13	Required
36	20	Required
36	2	Preferred
37	11	Required
37	10	Required
37	2	Preferred
38	7	Required
38	5	Required
38	6	Required
38	16	Required
39	2	Required
39	1	Required
39	20	Required
40	5	Required
40	15	Required
40	16	Required
40	7	Preferred
41	10	Required
41	8	Required
41	17	Required
42	4	Required
42	2	Required
42	8	Required
42	14	Required
43	1	Required
43	2	Required
43	3	Required
43	20	Preferred
44	1	Required
44	13	Required
44	20	Required
44	2	Preferred
45	1	Required
45	2	Required
45	19	Required
46	10	Required
46	9	Required
46	8	Preferred
47	1	Required
47	3	Required
47	9	Required
47	8	Preferred
48	7	Required
48	6	Required
48	5	Required
48	15	Preferred
49	4	Required
49	3	Required
49	18	Required
49	19	Required
50	10	Required
50	8	Required
50	9	Preferred
51	1	Required
51	8	Required
51	17	Required
51	9	Required
52	5	Required
52	6	Required
52	16	Required
52	7	Preferred
\.


--
-- Name: applications_applications_id_seq; Type: SEQUENCE SET; Schema: main; Owner: reflectionmarq
--

SELECT pg_catalog.setval('main.applications_applications_id_seq', 59, true);


--
-- Name: candidates_candidate_id_seq; Type: SEQUENCE SET; Schema: main; Owner: reflectionmarq
--

SELECT pg_catalog.setval('main.candidates_candidate_id_seq', 50, true);


--
-- Name: cities_city_id_seq; Type: SEQUENCE SET; Schema: main; Owner: reflectionmarq
--

SELECT pg_catalog.setval('main.cities_city_id_seq', 15, true);


--
-- Name: companies_company_id_seq; Type: SEQUENCE SET; Schema: main; Owner: reflectionmarq
--

SELECT pg_catalog.setval('main.companies_company_id_seq', 10, true);


--
-- Name: skills_skill_id_seq; Type: SEQUENCE SET; Schema: main; Owner: reflectionmarq
--

SELECT pg_catalog.setval('main.skills_skill_id_seq', 20, true);


--
-- Name: vacancies_vacancy_id_seq; Type: SEQUENCE SET; Schema: main; Owner: reflectionmarq
--

SELECT pg_catalog.setval('main.vacancies_vacancy_id_seq', 52, true);


--
-- Name: applications applications_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.applications
    ADD CONSTRAINT applications_pkey PRIMARY KEY (applications_id);


--
-- Name: candidate_skills candidate_skills_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.candidate_skills
    ADD CONSTRAINT candidate_skills_pkey PRIMARY KEY (candidate_id, skill_id);


--
-- Name: candidates candidates_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.candidates
    ADD CONSTRAINT candidates_pkey PRIMARY KEY (candidate_id);


--
-- Name: cities cities_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.cities
    ADD CONSTRAINT cities_pkey PRIMARY KEY (city_id);


--
-- Name: companies companies_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.companies
    ADD CONSTRAINT companies_pkey PRIMARY KEY (company_id);


--
-- Name: skills skills_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.skills
    ADD CONSTRAINT skills_pkey PRIMARY KEY (skill_id);


--
-- Name: vacancies vacancies_company_id_vacancy_name_vacancy_city_vacancy_form_key; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.vacancies
    ADD CONSTRAINT vacancies_company_id_vacancy_name_vacancy_city_vacancy_form_key UNIQUE (company_id, vacancy_name, vacancy_city, vacancy_format);


--
-- Name: vacancies vacancies_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.vacancies
    ADD CONSTRAINT vacancies_pkey PRIMARY KEY (vacancy_id);


--
-- Name: vacancy_skills vacancy_skills_pkey; Type: CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.vacancy_skills
    ADD CONSTRAINT vacancy_skills_pkey PRIMARY KEY (vacancy_id, skill_id);


--
-- Name: applications_candidate_id_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE INDEX applications_candidate_id_index ON main.applications USING btree (candidate_id);


--
-- Name: applications_one_active; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE UNIQUE INDEX applications_one_active ON main.applications USING btree (candidate_id, vacancy_id) WHERE (status = ANY (ARRAY['new'::text, 'viewed'::text, 'offer'::text]));


--
-- Name: applications_vacancy_id_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE INDEX applications_vacancy_id_index ON main.applications USING btree (vacancy_id);


--
-- Name: candidate_skills_skill_id_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE INDEX candidate_skills_skill_id_index ON main.candidate_skills USING btree (skill_id);


--
-- Name: candidates_city_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE INDEX candidates_city_index ON main.candidates USING btree (candidate_city);


--
-- Name: cities_norm_unique_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE UNIQUE INDEX cities_norm_unique_index ON main.cities USING btree (lower(TRIM(BOTH FROM city_name)), lower(TRIM(BOTH FROM country)));


--
-- Name: companies_norm_unique_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE UNIQUE INDEX companies_norm_unique_index ON main.companies USING btree (lower(TRIM(BOTH FROM company_name)));


--
-- Name: skills_norm_unique_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE UNIQUE INDEX skills_norm_unique_index ON main.skills USING btree (lower(TRIM(BOTH FROM skill_name)));


--
-- Name: vacancies_city_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE INDEX vacancies_city_index ON main.vacancies USING btree (vacancy_city);


--
-- Name: vacancies_company_id_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE INDEX vacancies_company_id_index ON main.vacancies USING btree (company_id);


--
-- Name: vacancy_skills_skill_id_index; Type: INDEX; Schema: main; Owner: reflectionmarq
--

CREATE INDEX vacancy_skills_skill_id_index ON main.vacancy_skills USING btree (skill_id);


--
-- Name: candidates_full_info _RETURN; Type: RULE; Schema: main; Owner: reflectionmarq
--

CREATE OR REPLACE VIEW main.candidates_full_info AS
 SELECT c.candidate_id,
    c.candidate_full_name,
    cities.city_name,
    c.candidate_birth_date,
    c.candidate_exp,
    array_agg(s.skill_name) AS skills
   FROM (((main.candidates c
     JOIN main.cities ON ((c.candidate_city = cities.city_id)))
     LEFT JOIN main.candidate_skills cs USING (candidate_id))
     LEFT JOIN main.skills s USING (skill_id))
  GROUP BY c.candidate_id, cities.city_name;


--
-- Name: vacancies_full_info _RETURN; Type: RULE; Schema: main; Owner: reflectionmarq
--

CREATE OR REPLACE VIEW main.vacancies_full_info AS
 SELECT v.vacancy_id,
    v.vacancy_name,
    array_agg(s.skill_name ORDER BY s.skill_name) AS skills
   FROM ((main.vacancies v
     JOIN main.vacancy_skills vs USING (vacancy_id))
     JOIN main.skills s USING (skill_id))
  GROUP BY v.vacancy_id;


--
-- Name: applications application_cd_trigger; Type: TRIGGER; Schema: main; Owner: reflectionmarq
--

CREATE TRIGGER application_cd_trigger BEFORE INSERT ON main.applications FOR EACH ROW EXECUTE FUNCTION public.application_cd();


--
-- Name: applications application_change_status_trigger; Type: TRIGGER; Schema: main; Owner: reflectionmarq
--

CREATE TRIGGER application_change_status_trigger BEFORE UPDATE ON main.applications FOR EACH ROW EXECUTE FUNCTION public.application_change_status();


--
-- Name: applications check_open_trigger; Type: TRIGGER; Schema: main; Owner: reflectionmarq
--

CREATE TRIGGER check_open_trigger BEFORE INSERT ON main.applications FOR EACH ROW EXECUTE FUNCTION public.check_vacancy_trigger_func();


--
-- Name: applications status_updated_at_trigger; Type: TRIGGER; Schema: main; Owner: reflectionmarq
--

CREATE TRIGGER status_updated_at_trigger BEFORE UPDATE OF status ON main.applications FOR EACH ROW EXECUTE FUNCTION public.status_updated_at();


--
-- Name: applications applications_candidate_id_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.applications
    ADD CONSTRAINT applications_candidate_id_fkey FOREIGN KEY (candidate_id) REFERENCES main.candidates(candidate_id) ON DELETE CASCADE;


--
-- Name: applications applications_vacancy_id_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.applications
    ADD CONSTRAINT applications_vacancy_id_fkey FOREIGN KEY (vacancy_id) REFERENCES main.vacancies(vacancy_id) ON DELETE CASCADE;


--
-- Name: candidate_skills candidate_skills_candidate_id_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.candidate_skills
    ADD CONSTRAINT candidate_skills_candidate_id_fkey FOREIGN KEY (candidate_id) REFERENCES main.candidates(candidate_id) ON DELETE CASCADE;


--
-- Name: candidate_skills candidate_skills_skill_id_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.candidate_skills
    ADD CONSTRAINT candidate_skills_skill_id_fkey FOREIGN KEY (skill_id) REFERENCES main.skills(skill_id) ON DELETE CASCADE;


--
-- Name: candidates candidates_candidate_city_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.candidates
    ADD CONSTRAINT candidates_candidate_city_fkey FOREIGN KEY (candidate_city) REFERENCES main.cities(city_id) ON DELETE RESTRICT;


--
-- Name: vacancies vacancies_company_id_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.vacancies
    ADD CONSTRAINT vacancies_company_id_fkey FOREIGN KEY (company_id) REFERENCES main.companies(company_id) ON DELETE CASCADE;


--
-- Name: vacancies vacancies_vacancy_city_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.vacancies
    ADD CONSTRAINT vacancies_vacancy_city_fkey FOREIGN KEY (vacancy_city) REFERENCES main.cities(city_id) ON DELETE RESTRICT;


--
-- Name: vacancy_skills vacancy_skills_skill_id_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.vacancy_skills
    ADD CONSTRAINT vacancy_skills_skill_id_fkey FOREIGN KEY (skill_id) REFERENCES main.skills(skill_id) ON DELETE CASCADE;


--
-- Name: vacancy_skills vacancy_skills_vacancy_id_fkey; Type: FK CONSTRAINT; Schema: main; Owner: reflectionmarq
--

ALTER TABLE ONLY main.vacancy_skills
    ADD CONSTRAINT vacancy_skills_vacancy_id_fkey FOREIGN KEY (vacancy_id) REFERENCES main.vacancies(vacancy_id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict NwFhDJId3scYlRFuRydVqucu5yhX45EkInG65lTyFHFvlWucY6211gY8wrtqkyT

