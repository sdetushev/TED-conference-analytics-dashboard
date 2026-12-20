-- TED Analytics Dashboard | PostgreSQL
-- Справочные read-only запросы: эквиваленты расчётов, настроенных в Wizard
-- DataLens. Это не исходные автоматически сгенерированные запросы DataLens.
-- Выполняются отдельно на базе со схемой ted. Подключение и данные не включены.
-- Запросы приведены для воспроизведения логики; здесь не запускались на источнике.

-- 1. Объединённый датасет (логика связей).
SELECT
    e.conf_id,
    e.event_name,
    e.country,
    t.talk_id,
    t.url,
    t.title,
    t.description,
    NULLIF(t.film_date, '')::date AS film_date,
    t.duration,
    t.duration / 60.0 AS duration_min,
    t.views_count,
    t.main_tag,
    t.speaker_id,
    t.laughter_count,
    t.applause_count,
    t.language_sp,
    t.event_id,
    s.author_id,
    s.speaker_name,
    s.speaker_occupation,
    s.speaker_description
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id;

-- 2. Верхнеуровневые показатели.
-- Контроль без фильтров: 327 | 3377 | 2943 | 80.
SELECT
    COUNT(DISTINCT e.conf_id) AS conference_count,
    COUNT(DISTINCT t.talk_id) AS talk_count,
    COUNT(DISTINCT t.speaker_id) AS speaker_count,
    COUNT(DISTINCT t.main_tag) AS tag_count
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id;

-- 3. Таблица конференций: уровень стран.
SELECT
    e.country,
    AVG(t.duration) / 60.0 AS avg_duration_min,
    MAX(t.views_count) AS max_views_count,
    SUM(t.applause_count) AS total_applause,
    COUNT(DISTINCT t.speaker_id) AS speaker_count
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
GROUP BY e.country
ORDER BY speaker_count DESC, e.country;

-- 4. Следующий уровень детализации: конференции выбранной страны.
-- Canada — пример. Замените условие при проверке другой страны.
SELECT
    e.event_name,
    AVG(t.duration) / 60.0 AS avg_duration_min,
    MAX(t.views_count) AS max_views_count,
    SUM(t.applause_count) AS total_applause,
    COUNT(DISTINCT t.speaker_id) AS speaker_count
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE e.country = 'Canada'
GROUP BY e.event_name
ORDER BY speaker_count DESC, e.event_name;

-- 5. Топ-10 выступлений по случаям смеха.
-- Группировка по названию соответствует текущему Wizard-чарту.
-- Вторичный ключ сортировки делает результат SQL устойчивым при равенстве.
SELECT
    t.title,
    SUM(t.laughter_count) AS total_laughter
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE t.title IS NOT NULL
    AND t.laughter_count IS NOT NULL
GROUP BY t.title
ORDER BY total_laughter DESC, t.title
LIMIT 10;

-- 6. Топ-20 основных тегов.
SELECT
    t.main_tag,
    COUNT(DISTINCT t.talk_id) AS talk_count
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE t.main_tag IS NOT NULL
GROUP BY t.main_tag
ORDER BY talk_count DESC, t.main_tag
LIMIT 20;

-- 7. Топ-10 профессий по сумме аплодисментов.
SELECT
    s.speaker_occupation,
    SUM(t.applause_count) AS total_applause
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE s.speaker_occupation IS NOT NULL
    AND t.applause_count IS NOT NULL
GROUP BY s.speaker_occupation
ORDER BY total_applause DESC, s.speaker_occupation
LIMIT 10;

-- 8. Детальная таблица: первая страница.
SELECT
    t.title,
    s.speaker_name,
    s.speaker_occupation,
    e.event_name,
    e.country,
    NULLIF(t.film_date, '')::date AS film_date,
    t.main_tag,
    t.duration / 60.0 AS duration_min,
    t.views_count,
    t.laughter_count,
    t.applause_count,
    t.language_sp,
    t.description,
    t.url AS video_url
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE t.talk_id IS NOT NULL
ORDER BY t.views_count DESC NULLS LAST, t.talk_id
LIMIT 20 OFFSET 0;

-- 9. Пример проверки интерактивного селектора.
-- Контроль для Canada: 17 | 582 | 560 | 46.
SELECT
    COUNT(DISTINCT e.conf_id) AS conference_count,
    COUNT(DISTINCT t.talk_id) AS talk_count,
    COUNT(DISTINCT t.speaker_id) AS speaker_count,
    COUNT(DISTINCT t.main_tag) AS tag_count
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE e.country = 'Canada';

-- 10. Дополнительные проверки качества (не отдельные чарты дашборда).

-- Потенциальное размножение выступлений после соединений.
SELECT
    t.talk_id,
    COUNT(*) AS joined_rows
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE t.talk_id IS NOT NULL
GROUP BY t.talk_id
HAVING COUNT(*) > 1
ORDER BY joined_rows DESC, t.talk_id;

-- Одноимённые выступления: возможное объединение в рейтинге по title.
SELECT
    t.title,
    COUNT(DISTINCT t.talk_id) AS talk_count
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
WHERE t.title IS NOT NULL
GROUP BY t.title
HAVING COUNT(DISTINCT t.talk_id) > 1
ORDER BY talk_count DESC, t.title;

-- Пропуски в основных полях присоединённых выступлений.
SELECT
    COUNT(*) AS joined_talk_rows,
    COUNT(*) FILTER (WHERE t.main_tag IS NULL) AS missing_tag,
    COUNT(*) FILTER (WHERE t.laughter_count IS NULL) AS missing_laughter,
    COUNT(*) FILTER (WHERE t.applause_count IS NULL) AS missing_applause,
    COUNT(*) FILTER (WHERE s.speaker_occupation IS NULL) AS missing_occupation
FROM ted.events AS e
LEFT JOIN ted.talks AS t
    ON e.conf_id = t.event_id
LEFT JOIN ted.speakers AS s
    ON t.speaker_id = s.author_id
WHERE t.talk_id IS NOT NULL;
