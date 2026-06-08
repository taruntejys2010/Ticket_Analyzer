USE SCHEMA SUPPORT_ANALYTICS.SILVER;
 
CREATE OR REPLACE TABLE ENRICHED_TICKETS (
    -- ── Inherited from Bronze (copied, not referenced) ──
    ticket_id             VARCHAR(50)   NOT NULL,
    subject               VARCHAR(500),
    raw_text              TEXT,
    source_system         VARCHAR(50),
    submitter_email       VARCHAR(255),
    created_at            TIMESTAMP_NTZ,
 
    -- ── CORTEX: CLASSIFY_TEXT output ─────────────────────
    category              VARCHAR(100)
        COMMENT 'billing | bug | feature_request | account | general_inquiry',
    category_confidence   FLOAT
        COMMENT 'Classification confidence 0.0 (low) to 1.0 (high)',
 
    -- ── CORTEX: SENTIMENT output ─────────────────────────
    sentiment_label       VARCHAR(20)
        COMMENT 'positive | neutral | negative (derived from score)',
    sentiment_score       FLOAT
        COMMENT 'Raw SENTIMENT score: -1.0 = very negative, +1.0 = very positive',
 
    -- ── CORTEX: COMPLETE outputs (3 separate LLM calls) ──
    priority              VARCHAR(20)
        COMMENT 'critical | high | medium | low — LLM-assigned urgency',
    root_cause_summary    TEXT
        COMMENT 'One-sentence LLM summary of the core issue',
    suggested_action      TEXT
        COMMENT 'LLM-recommended next step for the support agent',
 
    -- ── CORTEX: TRANSLATE / DETECT_LANGUAGE outputs ──────
    detected_language     VARCHAR(10)
        COMMENT 'ISO 639-1 code: en | fr | es | de | etc.',
    translated_text       TEXT
        COMMENT 'English translation — NULL if original was already English',
 
    -- ── Pipeline metadata ─────────────────────────────────
    enriched_at           TIMESTAMP_NTZ  DEFAULT SYSDATE()
        COMMENT 'Timestamp when Cortex enrichment completed',
    cortex_model          VARCHAR(50)    DEFAULT 'snowflake-arctic'
        COMMENT 'Which Cortex model was used for COMPLETE calls',
 
    PRIMARY KEY (ticket_id)
);

DESC TABLE ENRICHED_TICKETS;
 
