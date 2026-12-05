# HR-платформа на PostgreSQL

Учебный проект реляционной базы данных для системы подбора персонала. База хранит информацию о компаниях, вакансиях, кандидатах, их навыках и откликах, а также автоматизирует часть бизнес-правил на уровне СУБД.

## Возможности

- справочники компаний, городов и навыков
- вакансии с форматом работы, требуемым опытом и зарплатой
- обязательные и желательные навыки вакансий
- профили кандидатов и их навыки
- отклики со статусами `new`, `viewed`, `rejected` и `offer`
- первичные и внешние ключи, ограничения `CHECK` и `UNIQUE`, индексы
- представления для просмотра расширенной информации о вакансиях и кандидатах
- триггеры для контроля откликов и изменения их статусов
- функция поиска кандидатов, обладающих всеми обязательными навыками вакансии

Все объекты создаются в схеме `main`.

## Структура SQL-скриптов


| Файл | Назначение |
| --- | --- |
| idz_tables.sql | Создание схемы, таблиц, ограничений и индексов |
| idz_views.sql | Создание представлений |
| idz_triggers.sql | Создание триггерных функций и триггеров |
| idz_functions.sql | Создание функции `find_valid_applications` |
| idz_fill.sql | Тестовые данные |
| database.sql | Логический бэкап базы |

## Запуск

Для развёртывания нужен PostgreSQL. Рекомендуется использовать новую пустую базу данных.

```bash
createdb idz

psql -d idz -v ON_ERROR_STOP=1 -f idz_tables.sql
psql -d idz -v ON_ERROR_STOP=1 -f idz_views.sql
psql -d idz -v ON_ERROR_STOP=1 -f idz_triggers.sql
psql -d idz -v ON_ERROR_STOP=1 -f idz_functions.sql
psql -d idz -v ON_ERROR_STOP=1 -f idz_fill.sql
```

ИЛИ 

```bash
createdb 'название базы'
psql -d 'название базы' -f database.sql
```

idz_fill.sql выполняет `TRUNCATE ... RESTART IDENTITY CASCADE`, поэтому перед загрузкой тестовых данных удаляет существующие записи из таблиц проекта.



## ER-диаграмма

![ER-диаграмма базы данных](er_diagram.png)


## Описание связей

-  companies — vacancies (1:N): компания может иметь произвольное число вакансий, каждая вакансия обязательно принадлежит одной компании.
-  cities — vacancies (0..1:N): вакансия привязана к городу, но для удалённых вакансий город не указывается.
- cities — candidates (1:N, обязательная): каждый кандидат привязан к одному городу проживания.
-  vacancies — candidates (M:N): реализована через applications, которая дополнительно хранит дату отклика, текущий статус и дату последнего изменения статуса.
- vacancies — skills (M:N): реализована через vacancy_skills.
- candidates — skills (M:N): реализована через candidate_skills.


## Внутренние и внешние ограничения целостности

Внутренние ограничения целостности задаются при создании таблиц (файл idz_tables.sql):
- первичные ключи GENERATED ALWAYS AS IDENTITY используются в companies, skills, cities, vacancies, candidates и applications. В vacancy_skills и candidate_skills применяются составные первичные ключи (vacancy_id, skill_id) и (candidate_id, skill_id).
- NOT NULL установлено для обязательных атрибутов. Исключение — vacancy_city: город может отсутствовать для remote вакансии. 
- UNIQUE применяется к названиям компаний и навыков паре (city_name, country) (для названий городов, навыков и компаний используется unique индекc по выражению) и набору (company_id, vacancy_name, vacancy_city, vacancy_format) (при этом nulls not distinct).  Частичный индекс applications_one_active запрещает кандидату иметь более одного активного отклика на ту же вакансию. 
- CHECK ограничивает vacancy_format и status допустимыми списками значений, проверяет чтобы опыт и зарплата не были отрицательными, запрещает дату рождения в будущем и не позволяет указать город у удалённой вакансии.
- Внешние ключи поддерживают ссылочную целостность. ON DELETE CASCADE используется в vacancy_skills, candidate_skills и applications, а также для вакансий компании, так как строки не будут иметь смысла без родительской записи. Для vacancy_city и candidate_city выбрано ON DELETE RESTRICT, чтобы удаление города не приводило к массовому каскадному удалению вакансий и кандидатов.
- Для ускорения соединений, проверок внешних ключей созданы индексы по внешним ключам. 

## Представления
Созданы три представления (файл idz_views.sql):
- main.check_vacancies — представление, объединяющее вакансии с названиями компаний и городов. 
- main.candidates_full_info — представление с именем, городом, датой рождения, опытом и массивом навыков кандидата.
- main.vacancies_full_info — представление с названием вакансии и отсортированным массивом требуемых навыков.

## Триггеры
Реализованы четыре триггерные функции и четыре триггера (файл idz_triggers.sql):
- check_vacancy_trigger_func + check_open_trigger (BEFORE INSERT ON applications) запрещают отклик на закрытую вакансию.
- application_change_status + application_change_status_trigger (BEFORE UPDATE) запрещают переходы из rejected и offer в другие статусы
- status_updated_at + status_updated_at_trigger (BEFORE UPDATE OF status) автоматически устанавливают status_updated_at = now() при изменении статуса.
- application_cd + application_cd_trigger (BEFORE INSERT) запрещают повторный отклик в течение 120 дней после последнего rejected

## Функции
Функция main.find_valid_applications(vac_id INT) (файл idz_functions.sql) возвращает отклики на заданную вакансию, для которых полный набор навыков кандидата в точности совпадает с полным набором навыков вакансии. Сначала формируется отсортированный массив названий навыков вакансии, затем для каждого отклика строится аналогичный массив навыков кандидата. Совпавшие отклики возвращаются в виде таблицы (applications_id, candidate_name, status). 

## Примеры запросов
1)
```PostgreSQL
SELECT c.company_name,
       COUNT(v.vacancy_id) FILTER (WHERE v.vacancy_is_open) AS open_vacancies,
       COALESCE(ROUND(AVG(v.vacancy_salary_from)
                FILTER (WHERE v.vacancy_is_open)), 0) AS avg_salary_from,
       COALESCE(SUM(a.total), 0) AS applications,
       COALESCE(SUM(a.offers), 0) AS offers
FROM main.companies c
LEFT JOIN main.vacancies v ON v.company_id = c.company_id
LEFT JOIN (
    SELECT vacancy_id,
           COUNT(*) AS total,
           COUNT(*) FILTER (WHERE status = 'offer') AS offers
    FROM main.applications
    GROUP BY vacancy_id
) a ON a.vacancy_id = v.vacancy_id
GROUP BY c.company_id, c.company_name
ORDER BY applications DESC;
```

Для каждой компании выводится количество открытых вакансий, средняя зарплата, количество откликов и офферов


| company_name | open_vacancies | avg_salary_from | applications | offers |
|---|---:|---:|---:|---:|
| Ozon | 6 | 246667 | 9 | 0 |
| Яндекс | 7 | 255714 | 9 | 2 |
| Сбер | 7 | 331429 | 8 | 3 |
| Авито | 5 | 218000 | 6 | 1 |
| Тинькофф | 5 | 164000 | 6 | 0 |
| Газпром нефть | 4 | 272500 | 6 | 0 |
| МТС | 5 | 260000 | 6 | 1 |
| Ростелеком | 3 | 130000 | 3 | 0 |
| Банк открытие | 3 | 203333 | 3 | 0 |
| VK | 3 | 263333 | 3 | 0 |


2)
```PostgreSQL
SELECT v.vacancy_id,
       c.company_name,
       v.vacancy_name,
       v.vacancy_is_open
FROM main.vacancies v
JOIN main.companies c USING (company_id)
WHERE NOT EXISTS (
    SELECT 1
    FROM main.applications a
    WHERE a.vacancy_id = v.vacancy_id
)
ORDER BY v.vacancy_is_open DESC, c.company_name, v.vacancy_name;
```
Запрос возвращает вакансии, на которые нет откликов в applications

| vacancy_id | company_name | vacancy_name | vacancy_is_open |
|---:|---|---|---|
| 44 | Яндекс | ML инженер (NLP) | true |
| 41 | VK | Devops инженер (sre) | false |
| 11 | VK | Frontend разработчик (React, middle) | false |
| 49 | Авито | Backend разработчик (Java, highload) | false |
| 46 | Ростелеком | Linux администратор | false |



