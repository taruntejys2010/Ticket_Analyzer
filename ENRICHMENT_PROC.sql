-- Reads Bronze (is_processed=FALSE) → enriches → writes Silver
-- Safe to run multiple times — idempotent by design
-- ============================================================
 
USE SCHEMA SUPPORT_ANALYTICS.SILVER;
 
CREATE OR REPLACE PROCEDURE ENRICH_NEW_TICKETS()
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
    row_count INTEGER DEFAULT 0;
BEGIN
 
    -- ── STEP 1: Cortex enrichment INSERT ──────────────────
    INSERT INTO SILVER.ENRICHED_TICKETS (
        ticket_id, subject, raw_text, source_system,
        submitter_email, created_at,
        category, category_confidence,
        sentiment_label, sentiment_score,
        priority, root_cause_summary, suggested_action,
        detected_language, translated_text
    )
    WITH classified_tickets AS (
        SELECT
            r.*,
            PARSE_JSON(
                SNOWFLAKE.CORTEX.CLASSIFY_TEXT(
                    r.raw_text,
                    ARRAY_CONSTRUCT(
                        OBJECT_CONSTRUCT('label','billing',
                            'description','payment, invoice, charge, refund, subscription, pricing'),
                        OBJECT_CONSTRUCT('label','bug',
                            'description','error, crash, not working, broken, exception, failure'),
                        OBJECT_CONSTRUCT('label','feature_request',
                            'description','add feature, enhancement, suggestion, would love, please add'),
                        OBJECT_CONSTRUCT('label','account',
                            'description','login, password, access, locked out, profile, SSO, MFA'),
                        OBJECT_CONSTRUCT('label','general_inquiry',
                            'description','question, how to, help, information, guidance, inquiry')
                    )
                )
            ) AS classify_result
        FROM SUPPORT_ANALYTICS.BRONZE.RAW_TICKETS r
        WHERE r.is_processed = FALSE
    )
    SELECT
        r.ticket_id,
        r.subject,
        r.raw_text,
        r.source_system,
        r.submitter_email,
        r.created_at,
 
        -- ── CLASSIFY_TEXT: auto-label category ──────────
        r.classify_result:label::VARCHAR       AS category,
        r.classify_result:score::FLOAT         AS category_confidence,
 
        -- ── SENTIMENT: derive label from score ──────────
        CASE
            WHEN SNOWFLAKE.CORTEX.SENTIMENT(r.raw_text) >= 0.2  THEN 'positive'
            WHEN SNOWFLAKE.CORTEX.SENTIMENT(r.raw_text) <= -0.2 THEN 'negative'
            ELSE 'neutral'
        END                               AS sentiment_label,
        SNOWFLAKE.CORTEX.SENTIMENT(r.raw_text) AS sentiment_score,
 
        -- ── COMPLETE call 1: priority extraction ────────
        TRIM(SNOWFLAKE.CORTEX.COMPLETE(
            'llama3.1-8b',
            CONCAT(
                'Classify the urgency of this support ticket with ONLY one word. ',
                'Respond with exactly one of: critical, high, medium, or low. ',
                'critical = system down or data loss. high = major function broken. ',
                'medium = partial issue. low = question or minor request. ',
                'Ticket: ', LEFT(r.raw_text, 600)
            )
        ))                                AS priority,
 
        -- ── COMPLETE call 2: root cause summary ─────────
        SNOWFLAKE.CORTEX.COMPLETE(
            'llama3.1-8b',
            CONCAT(
                'Summarize this support ticket in exactly ONE concise sentence. ',
                'Focus on the core problem the customer is experiencing. ',
                'Write for a support agent who needs to act quickly. ',
                'Ticket: ', LEFT(r.raw_text, 800)
            )
        )                                 AS root_cause_summary,
 
        -- ── COMPLETE call 3: suggested action ───────────
        SNOWFLAKE.CORTEX.COMPLETE(
            'llama3.1-8b',
            CONCAT(
                'What is the single most helpful next action a support agent ',
                'should take for this ticket? Be specific and brief — max 20 words. ',
                'Ticket: ', LEFT(r.raw_text, 600)
            )
        )                                 AS suggested_action,
 
        -- ── LANGUAGE DETECTION via COMPLETE ──────────────
        TRIM(SNOWFLAKE.CORTEX.COMPLETE(
            'llama3.1-8b',
            CONCAT(
                'What language is this text written in? ',
                'Respond with ONLY the ISO 639-1 two-letter language code (e.g. en, es, fr, de). ',
                'Text: ', LEFT(r.raw_text, 200)
            )
        ))                                AS detected_language,
 
        -- ── TRANSLATE: English translation if non-English
        SNOWFLAKE.CORTEX.TRANSLATE(r.raw_text, '', 'en') AS translated_text
 
    FROM classified_tickets r;
 
    -- ── STEP 2: Mark Bronze records as processed ──────────
    UPDATE SUPPORT_ANALYTICS.BRONZE.RAW_TICKETS
    SET    is_processed = TRUE
    WHERE  is_processed = FALSE
    AND    ticket_id IN (SELECT ticket_id FROM SILVER.ENRICHED_TICKETS);
 
    RETURN 'Enrichment complete. Rows inserted: ' || SQLROWCOUNT;
END;
$$;
 
-- ── Run the enrichment immediately (first time) ─────────────
-- This will take 2-5 minutes for 50 tickets on XSMALL
-- You will see the results in the bottom panel when done
CALL SILVER.ENRICH_NEW_TICKETS();
-- Count: should be 50
SELECT COUNT(*) AS enriched_count FROM SILVER.ENRICHED_TICKETS;
 
-- Sample: view first 5 tickets with all Cortex outputs
SELECT
    ticket_id,
    LEFT(subject, 40)            AS subject,
    category,
    ROUND(category_confidence,2) AS confidence,
    sentiment_label,
    ROUND(sentiment_score,3)     AS sentiment,
    priority,
    LEFT(root_cause_summary, 80) AS root_cause,
    detected_language
FROM SILVER.ENRICHED_TICKETS
ORDER BY created_at DESC
LIMIT 5;

-- Verify non-English tickets were translated
SELECT
    ticket_id,
    detected_language,
    LEFT(raw_text, 60)        AS original_text,
    LEFT(translated_text, 80) AS translated_to_english
FROM SILVER.ENRICHED_TICKETS
WHERE detected_language != 'en'
ORDER BY ticket_id;
 
-- Category distribution
SELECT category, COUNT(*) AS count
FROM SILVER.ENRICHED_TICKETS
GROUP BY category
ORDER BY count DESC;
 
-- Sentiment distribution
SELECT sentiment_label, COUNT(*) AS count,
       ROUND(AVG(sentiment_score),3) AS avg_score
FROM SILVER.ENRICHED_TICKETS
GROUP BY sentiment_label
ORDER BY count DESC;
