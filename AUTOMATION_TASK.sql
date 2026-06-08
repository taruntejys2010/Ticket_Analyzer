--Scheduled Task — auto-enrichment every 30 minutes
-- ============================================================
 
USE SCHEMA SUPPORT_ANALYTICS.SILVER;
 
-- Create the task
-- SCHEDULE = '30 MINUTE' means it runs every 30 minutes

CREATE OR REPLACE TASK ENRICHMENT_TASK
    WAREHOUSE   = CORTEX_WH
    SCHEDULE    = '30 MINUTE'
    COMMENT     = 'Auto-runs Cortex enrichment on unprocessed Bronze tickets'
AS
    CALL SILVER.ENRICH_NEW_TICKETS();
 
-- Tasks are created SUSPENDED by default — resume explicitly
ALTER TASK SILVER.ENRICHMENT_TASK RESUME;
 
-- Confirm the task is active
SHOW TASKS IN SCHEMA SILVER;
 
-- ── Monitor task execution history ──────────────────────────
-- Run this after 30 minutes to see the first scheduled run
SELECT
    name,
    state,
    scheduled_time,
    completed_time,
    return_value,
    error_message
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD('hour', -2, CURRENT_TIMESTAMP()),
    TASK_NAME => 'ENRICHMENT_TASK'
))
ORDER BY scheduled_time DESC
LIMIT 10;
 
-- ── Manually trigger the task right now (useful for testing) ─
EXECUTE TASK SILVER.ENRICHMENT_TASK;
 
-- ── Suspend the task (use when you are done with the demo) ──
 ALTER TASK SILVER.ENRICHMENT_TASK SUSPEND;
