-- ============================================================
 
USE SCHEMA SUPPORT_ANALYTICS.GOLD;
 
-- ── GOLD TABLE 1: Daily volume + sentiment metrics ──────────
-- Refreshes every hour automatically from Silver
CREATE OR REPLACE DYNAMIC TABLE DAILY_METRICS
    TARGET_LAG = '1 hour'
    WAREHOUSE  = CORTEX_WH
    COMMENT    = 'Daily ticket KPIs — feeds Overview page'
AS
SELECT
    DATE_TRUNC('day', created_at)                         AS metric_date,
    COUNT(*)                                              AS total_tickets,
    ROUND(AVG(sentiment_score), 4)                        AS avg_sentiment,
    SUM(CASE WHEN sentiment_label = 'negative'  THEN 1 ELSE 0 END) AS negative_count,
    SUM(CASE WHEN sentiment_label = 'positive'  THEN 1 ELSE 0 END) AS positive_count,
    SUM(CASE WHEN sentiment_label = 'neutral'   THEN 1 ELSE 0 END) AS neutral_count,
    SUM(CASE WHEN priority = 'critical'         THEN 1 ELSE 0 END) AS critical_count,
    SUM(CASE WHEN priority = 'high'             THEN 1 ELSE 0 END) AS high_count
FROM SILVER.ENRICHED_TICKETS
GROUP BY DATE_TRUNC('day', created_at);
 
-- ── GOLD TABLE 2: Weekly category breakdown ─────────────────
-- Powers the Category heatmap and trend charts
CREATE OR REPLACE DYNAMIC TABLE CATEGORY_TRENDS
    TARGET_LAG = '1 hour'
    WAREHOUSE  = CORTEX_WH
    COMMENT    = 'Weekly per-category rollup — feeds Categories page'
AS
SELECT
    DATE_TRUNC('week', created_at)         AS week_start,
    category,
    source_system,
    COUNT(*)                               AS ticket_count,
    ROUND(AVG(sentiment_score), 4)         AS avg_sentiment,
    ROUND(AVG(category_confidence), 4)     AS avg_confidence
FROM SILVER.ENRICHED_TICKETS
GROUP BY
    DATE_TRUNC('week', created_at),
    category,
    source_system;
 
-- ── GOLD TABLE 3: Anomaly detection ─────────────────────────
-- Flags days where ticket volume spikes > 2 std deviations
-- above the 14-day rolling average
CREATE OR REPLACE DYNAMIC TABLE ANOMALY_LOG
    TARGET_LAG = '1 hour'
    WAREHOUSE  = CORTEX_WH
    COMMENT    = 'Volume anomaly flags — triggers alert banner in dashboard'
AS
WITH rolling_stats AS (
    SELECT
        metric_date,
        total_tickets,
        AVG(total_tickets) OVER (
            ORDER BY metric_date
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) AS rolling_avg_14d,
        STDDEV(total_tickets) OVER (
            ORDER BY metric_date
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) AS rolling_std_14d
    FROM GOLD.DAILY_METRICS
)
SELECT
    metric_date,
    total_tickets,
    ROUND(rolling_avg_14d, 1)             AS rolling_avg,
    ROUND(rolling_std_14d, 1)             AS rolling_std,
    ROUND(
        (total_tickets - rolling_avg_14d)
        / NULLIF(rolling_std_14d, 0),
    2)                                    AS z_score,
    'Spike: ' || total_tickets || ' tickets vs avg ' || ROUND(rolling_avg_14d, 0)
        || ' (z=' || ROUND((total_tickets - rolling_avg_14d) / NULLIF(rolling_std_14d, 0), 1)
        || ')'                            AS anomaly_message
FROM rolling_stats
WHERE total_tickets > (rolling_avg_14d + 2 * NULLIF(rolling_std_14d, 0));
 
-- ── GOLD VIEW: Priority + category cross-tab ─────────────────
CREATE OR REPLACE VIEW PRIORITY_DISTRIBUTION AS
SELECT
    DATE_TRUNC('day', created_at)  AS day,
    priority,
    category,
    COUNT(*)                       AS count,
    ROUND(AVG(sentiment_score), 4) AS avg_sentiment
FROM SILVER.ENRICHED_TICKETS
GROUP BY 1, 2, 3;
 
-- Verify Gold tables
SELECT * FROM GOLD.DAILY_METRICS ORDER BY metric_date DESC LIMIT 7;
SELECT * FROM GOLD.CATEGORY_TRENDS ORDER BY week_start DESC, ticket_count DESC LIMIT 10;
SELECT * FROM GOLD.ANOMALY_LOG ORDER BY metric_date DESC LIMIT 5;
