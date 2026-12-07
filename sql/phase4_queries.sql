-- Ticket Market Analytics - Phase 4 Queries
-- Group 1: Nicholas Silva, Nathan Ho
-- BAX-421, Fall 2026
--
-- Notes that apply to every query (same as our Phase 3 report, except one change to how titles are counted):
--   * cancelled listings are excluded, rescheduled ones are kept (10,735 listings, 961 venues)
--   * event titles are compared case-insensitively (MySQL's default), so "Opry 100" and
--     "OPRY 100" count as one title (6,913 distinct titles vs 6,959 with exact matching in Phase 3)
--   * El Paso's NAICS 711320 values are NULL (Census suppressed them), we never treat them as 0
--   * this is listing supply, not ticket sales or attendance

USE ticket_market_analytics;


-- ============================================================
-- Q1. Market size
-- Which metros have the most event listings, and how many venues host them?
-- ============================================================
SELECT
    m.market_label AS metro,
    COUNT(*) AS listings,
    COUNT(DISTINCT e.venue_id) AS venues,
    ROUND(COUNT(*) / COUNT(DISTINCT e.venue_id), 1) AS listings_per_venue
FROM event e
JOIN venue v ON v.venue_id = e.venue_id
JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
WHERE e.status <> 'cancelled'
GROUP BY m.market_label
ORDER BY listings DESC;

-- Findings:
-- New York has 2,312 listings (21.5% of all 10,735), more than LA (963) and Las Vegas (874) combined.
-- Listings per venue go from 19.8 in New York down to 4.9 in San Antonio.
-- El Paso is the smallest market with 69 listings at 10 venues.


-- ============================================================
-- Q2. Event mix
-- How does the Music and Sports balance, and the genre mix, vary across metros?
-- ============================================================

-- Q2a: Music vs Sports share, plus how much of each metro is a vague genre label
SELECT
    m.market_label AS metro,
    COUNT(*) AS listings,
    ROUND(100 * SUM(CASE WHEN s.segment = 'Music' THEN 1 ELSE 0 END) / COUNT(*), 1) AS music_pct,
    ROUND(100 * SUM(CASE WHEN s.segment = 'Sports' THEN 1 ELSE 0 END) / COUNT(*), 1) AS sports_pct,
    ROUND(100 * SUM(CASE WHEN g.genre IN ('Other', 'Undefined', 'Miscellaneous') THEN 1 ELSE 0 END) / COUNT(*), 1) AS vague_genre_pct
FROM event e
JOIN venue v ON v.venue_id = e.venue_id
JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
JOIN genre g ON g.genre_id = e.genre_id
JOIN segment s ON s.segment_id = g.segment_id
WHERE e.status <> 'cancelled'
GROUP BY m.market_label
ORDER BY sports_pct DESC;

-- Findings:
-- Sports share goes from 8.9% (New York) to 68.5% (Oklahoma City).
-- 4 metros are majority Sports: Oklahoma City, San Jose, El Paso, Indianapolis.
-- 34.3% of Las Vegas listings and 30.1% of Dallas-Fort Worth's have a vague genre
-- (Other / Undefined / Miscellaneous), so genre-level conclusions there are limited.


-- Q2b: how many genres each metro lists, and which genre leads
WITH genre_counts AS (
    SELECT m.market_label AS metro, g.genre, COUNT(*) AS listings
    FROM event e
    JOIN venue v ON v.venue_id = e.venue_id
    JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
    JOIN genre g ON g.genre_id = e.genre_id
    WHERE e.status <> 'cancelled'
    GROUP BY m.market_label, g.genre
),
ranked AS (
    SELECT metro, genre, listings,
        COUNT(*) OVER (PARTITION BY metro) AS genres_listed,
        SUM(listings) OVER (PARTITION BY metro) AS metro_listings,
        ROW_NUMBER() OVER (PARTITION BY metro ORDER BY listings DESC, genre) AS genre_rank
    FROM genre_counts
)
SELECT metro, genres_listed, genre AS top_genre,
       ROUND(100 * listings / metro_listings, 1) AS top_genre_pct
FROM ranked
WHERE genre_rank = 1
ORDER BY top_genre_pct DESC;

-- Findings:
-- New York lists 34 of the 41 genres, Oklahoma City only 10.
-- New York's top genre is Jazz (48.3%). Las Vegas's top label is "Undefined" (29.3%),
-- mostly the resident Strip shows. Basketball is the top genre in 5 metros, Hockey in 3.
-- Dallas-Fort Worth has a tie (Miscellaneous and Other, 66 each); the query breaks it alphabetically.


-- ============================================================
-- Q3. Venue concentration
-- What share of each metro's listings do its top venue and top three venues hold?
-- (venue_id is a Ticketmaster record, not a building, so if one building has
--  several IDs the concentration could be understated)
-- ============================================================
WITH venue_counts AS (
    SELECT m.market_label AS metro, v.venue_id, v.venue_name, COUNT(*) AS listings
    FROM event e
    JOIN venue v ON v.venue_id = e.venue_id
    JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
    WHERE e.status <> 'cancelled'
    GROUP BY m.market_label, v.venue_id, v.venue_name
),
ranked AS (
    SELECT metro, venue_name, listings,
        SUM(listings) OVER (PARTITION BY metro) AS metro_listings,
        ROW_NUMBER() OVER (PARTITION BY metro ORDER BY listings DESC, venue_id) AS venue_rank
    FROM venue_counts
)
SELECT
    metro,
    MAX(CASE WHEN venue_rank = 1 THEN venue_name END) AS top_venue,
    ROUND(100 * SUM(CASE WHEN venue_rank = 1 THEN listings ELSE 0 END) / metro_listings, 1) AS top1_pct,
    ROUND(100 * SUM(CASE WHEN venue_rank <= 3 THEN listings ELSE 0 END) / metro_listings, 1) AS top3_pct
FROM ranked
GROUP BY metro, metro_listings
ORDER BY top3_pct DESC;

-- Findings:
-- Top 3 venue share goes from 20.5% (Boston) to 65.2% (Oklahoma City).
-- In Oklahoma City, Jacksonville, San Jose and El Paso the top 3 hold over half,
-- and the main arena is #1 in each.
-- The big markets are the most spread out: Boston, LA (21.4%), SF-Oakland (21.8%).
-- New York's top venue is the jazz club Mezzrow with only 10.9% of its listings.


-- ============================================================
-- Q4. Title variety
-- How many distinct titles does each metro list, relative to its total listings?
-- (low ratio = lots of listings share a title, e.g. multi-date runs or nightly shows.
--  the data doesn't tell us which, so we just report the pattern)
-- ============================================================
WITH title_counts AS (
    SELECT m.market_label AS metro, e.event_name AS title, COUNT(*) AS listings
    FROM event e
    JOIN venue v ON v.venue_id = e.venue_id
    JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
    WHERE e.status <> 'cancelled'
    GROUP BY m.market_label, e.event_name
),
ranked AS (
    SELECT metro, title, listings,
        SUM(listings) OVER (PARTITION BY metro) AS metro_listings,
        COUNT(*) OVER (PARTITION BY metro) AS distinct_titles,
        ROW_NUMBER() OVER (PARTITION BY metro ORDER BY listings DESC, title) AS title_rank
    FROM title_counts
)
SELECT
    metro,
    metro_listings AS listings,
    distinct_titles,
    ROUND(distinct_titles / metro_listings, 2) AS unique_title_ratio,
    SUM(CASE WHEN listings >= 10 THEN 1 ELSE 0 END) AS titles_listed_10_plus,
    MAX(CASE WHEN title_rank = 1 THEN title END) AS most_listed_title,
    MAX(listings) AS most_listed_count
FROM ranked
GROUP BY metro, metro_listings, distinct_titles
ORDER BY unique_title_ratio;

-- Findings:
-- Ratio goes from 0.28 in Las Vegas (874 listings, 242 titles, Jabbawockeez alone
-- is listed 138 times) to 0.98 in Houston.
-- New York (0.54) has 24 titles listed 10+ times and Las Vegas has 16. No other metro has more than 3.
-- Data quality issue: Chicago's most listed title is the placeholder "TBD/TBD" (19 listings).
-- In 9 smaller metros several titles tie for most listed (only 2-6 listings each);
-- the query shows the first one alphabetically.


-- ============================================================
-- Q5. Supply per resident
-- How many listings does each metro have per 100,000 residents, and how does that
-- compare with its median household income?
-- (population is residents only, so tourist metros will look high)
-- ============================================================

-- Q5a: listings per 100k residents, and how each metro ranks on that vs on income
-- (the inner query is a derived table: one row per metro with its rate per 100k)
SELECT
    metro,
    listings,
    population,
    ROUND(rate_per_100k, 1) AS listings_per_100k,
    income AS median_household_income,
    RANK() OVER (ORDER BY rate_per_100k DESC) AS supply_rank,
    RANK() OVER (ORDER BY income DESC) AS income_rank
FROM (
    SELECT
        m.market_label AS metro,
        COUNT(*) AS listings,
        d.population,
        d.median_household_income AS income,
        100000 * COUNT(*) / d.population AS rate_per_100k
    FROM event e
    JOIN venue v ON v.venue_id = e.venue_id
    JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
    JOIN metro_demographic d ON d.metro_area_geoid = m.metro_area_geoid
    WHERE e.status <> 'cancelled'
    GROUP BY m.market_label, d.population, d.median_household_income
) AS metro_rates
ORDER BY supply_rank;

-- Findings:
-- Las Vegas has 36.3 listings per 100k residents, about 4x the overall rate of 8.9.
-- Nashville is 2nd (20.4) and Houston is last (3.1).
-- Supply and income ranks don't really line up: San Jose is #1 on income but 18th on
-- supply, Las Vegas is 21st on income but #1 on supply.


-- Q5b: split the 24 metros into 4 income groups (1 = highest income) and compare
-- their average listings per 100k. avg_without_top_metro leaves out the highest
-- metro in each group so one outlier (Las Vegas) doesn't drive the comparison.
WITH metro_rates AS (
    SELECT
        m.market_label AS metro,
        d.median_household_income AS income,
        100000 * COUNT(*) / d.population AS rate_per_100k
    FROM event e
    JOIN venue v ON v.venue_id = e.venue_id
    JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
    JOIN metro_demographic d ON d.metro_area_geoid = m.metro_area_geoid
    WHERE e.status <> 'cancelled'
    GROUP BY m.market_label, d.population, d.median_household_income
),
quartiles AS (
    SELECT metro, income, rate_per_100k,
        NTILE(4) OVER (ORDER BY income DESC) AS income_quartile
    FROM metro_rates
)
SELECT
    income_quartile,
    COUNT(*) AS metros,
    MIN(income) AS min_income,
    MAX(income) AS max_income,
    ROUND(AVG(rate_per_100k), 1) AS avg_listings_per_100k,
    ROUND((SUM(rate_per_100k) - MAX(rate_per_100k)) / (COUNT(*) - 1), 1) AS avg_without_top_metro
FROM quartiles
GROUP BY income_quartile
ORDER BY income_quartile;

-- Findings:
-- The lowest income group has the highest average (11.4) but only because of Las Vegas.
-- Without each group's top metro it's 8.4, 7.4, 6.9, 6.4 from highest to lowest income,
-- a small step down. Only 24 metros so we treat this as a pattern, not a conclusion.


-- ============================================================
-- Q6. Industry context
-- How does each metro's listing count compare with its entertainment-industry
-- establishments and employees?
-- (the 3 NAICS codes don't overlap so we add them up. SUM skips NULLs, so El Paso's
--  totals are lower bounds - we count the suppressed cells and label it instead of using 0)
-- ============================================================
WITH metro_listings AS (
    SELECT m.metro_area_geoid, m.market_label AS metro, COUNT(*) AS listings
    FROM event e
    JOIN venue v ON v.venue_id = e.venue_id
    JOIN metro_area m ON m.metro_area_geoid = v.metro_area_geoid
    WHERE e.status <> 'cancelled'
    GROUP BY m.metro_area_geoid, m.market_label
),
industry_totals AS (
    SELECT
        metro_area_geoid,
        SUM(establishments) AS establishments,
        SUM(employees) AS employees,
        SUM(CASE WHEN establishments IS NULL THEN 1 ELSE 0 END) AS suppressed_cells
    FROM metro_industry
    GROUP BY metro_area_geoid
)
SELECT
    ml.metro,
    ml.listings,
    it.establishments,
    it.employees,
    ROUND(ml.listings / it.establishments, 2) AS listings_per_establishment,
    ROUND(1000 * ml.listings / it.employees, 1) AS listings_per_1k_employees,
    CASE WHEN it.suppressed_cells > 0 THEN 'Incomplete (Census suppressed)' ELSE 'Complete' END AS industry_data
FROM metro_listings ml
JOIN industry_totals it ON it.metro_area_geoid = ml.metro_area_geoid
ORDER BY ml.listings / it.establishments DESC;

-- Findings:
-- Overall there are 1.89 listings per entertainment establishment (10,735 listings / 5,671 establishments).
-- Las Vegas is highest at 5.23 (2.76x the overall rate). Charlotte is lowest at 0.63
-- (252 establishments but only 158 listings).
-- LA (1.06) and Philadelphia (1.03) are also low relative to their industry size.
-- El Paso's 4.60 is an upper bound since a suppressed cell (0-2 establishments) is missing,
-- so the real number is somewhere between 4.06 and 4.60.

