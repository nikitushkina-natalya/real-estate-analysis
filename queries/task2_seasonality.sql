WITH limits AS (
    SELECT
        PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.flats
),

filtered_id AS (
    SELECT id
    FROM real_estate.flats
    WHERE
        total_area < (SELECT total_area_limit FROM limits)
        AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
        AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
        AND ((ceiling_height < (SELECT ceiling_height_limit_h FROM limits)
            AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) OR ceiling_height IS NULL)
),

base_data AS (
    SELECT
        f.id,
        f.total_area,
        f.rooms,
        f.ceiling_height,
        a.last_price,
        a.first_day_exposition,
        a.days_exposition,
        (a.first_day_exposition + CAST(a.days_exposition AS INTEGER)) AS date_removed,
        (a.last_price::numeric / f.total_area::numeric) AS price_per_sqm
    FROM real_estate.flats AS f
    JOIN filtered_id AS good ON f.id = good.id
    JOIN real_estate.advertisement AS a ON f.id = a.id
    JOIN real_estate.city AS c ON f.city_id = c.city_id
    WHERE
        f.type_id = 'F8EM'
        AND EXTRACT(YEAR FROM a.first_day_exposition) BETWEEN 2015 AND 2018
        AND f.total_area > 0
        AND a.last_price > 0
),

stats_published AS (
    SELECT
        EXTRACT(MONTH FROM first_day_exposition) AS month_num,
        CASE
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 1 THEN 'Январь'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 2 THEN 'Февраль'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 3 THEN 'Март'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 4 THEN 'Апрель'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 5 THEN 'Май'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 6 THEN 'Июнь'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 7 THEN 'Июль'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 8 THEN 'Август'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 9 THEN 'Сентябрь'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 10 THEN 'Октябрь'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 11 THEN 'Ноябрь'
            WHEN EXTRACT(MONTH FROM first_day_exposition) = 12 THEN 'Декабрь'
        END AS month_name,
        COUNT(*) AS count_published,
        ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_published_percent,
        ROUND(AVG(price_per_sqm)::numeric, 2) AS avg_price_per_sqm,
        ROUND(AVG(total_area)::numeric, 2) AS avg_total_area
    FROM base_data
    GROUP BY EXTRACT(MONTH FROM first_day_exposition)
),

stats_removed AS (
    SELECT
        EXTRACT(MONTH FROM date_removed) AS month_num,
        CASE
            WHEN EXTRACT(MONTH FROM date_removed) = 1 THEN 'Январь'
            WHEN EXTRACT(MONTH FROM date_removed) = 2 THEN 'Февраль'
            WHEN EXTRACT(MONTH FROM date_removed) = 3 THEN 'Март'
            WHEN EXTRACT(MONTH FROM date_removed) = 4 THEN 'Апрель'
            WHEN EXTRACT(MONTH FROM date_removed) = 5 THEN 'Май'
            WHEN EXTRACT(MONTH FROM date_removed) = 6 THEN 'Июнь'
            WHEN EXTRACT(MONTH FROM date_removed) = 7 THEN 'Июль'
            WHEN EXTRACT(MONTH FROM date_removed) = 8 THEN 'Август'
            WHEN EXTRACT(MONTH FROM date_removed) = 9 THEN 'Сентябрь'
            WHEN EXTRACT(MONTH FROM date_removed) = 10 THEN 'Октябрь'
            WHEN EXTRACT(MONTH FROM date_removed) = 11 THEN 'Ноябрь'
            WHEN EXTRACT(MONTH FROM date_removed) = 12 THEN 'Декабрь'
        END AS month_name,
        COUNT(*) AS count_removed,
        ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_removed_percent,
        ROUND(AVG(price_per_sqm)::numeric, 2) AS avg_price_per_sqm,
        ROUND(AVG(total_area)::numeric, 2) AS avg_total_area
    FROM base_data
    WHERE date_removed IS NOT NULL
    GROUP BY EXTRACT(MONTH FROM date_removed)
)

SELECT
    COALESCE(p.month_name, r.month_name) AS month,
    p.count_published,
    p.share_published_percent,
    p.avg_price_per_sqm AS avg_price_per_sqm_published,
    p.avg_total_area AS avg_total_area_published,
    r.count_removed,
    r.share_removed_percent,
    r.avg_price_per_sqm AS avg_price_per_sqm_removed,
    r.avg_total_area AS avg_total_area_removed
FROM stats_published p
FULL JOIN stats_removed r ON p.month_num = r.month_num
ORDER BY COALESCE(p.month_num, r.month_num);
