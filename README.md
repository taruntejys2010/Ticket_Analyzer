# Support Ticket Analyzer

An end-to-end AI-powered support ticket analytics pipeline built entirely on **Snowflake**, using **Cortex AI** functions for classification, sentiment analysis, summarization, and translation — with a **Streamlit-in-Snowflake** dashboard for real-time insights.

## Architecture

```
┌─────────────┐      ┌─────────────────┐      ┌──────────────────┐      ┌────────────────┐
│   Sources   │ ──►  │  Bronze Layer   │ ──►  │   Silver Layer   │ ──►  │   Gold Layer   │
│ Zendesk/Jira│      │  RAW_TICKETS    │      │ ENRICHED_TICKETS │      │ Dynamic Tables │
│ CSV / API   │      │  (raw ingest)   │      │  (Cortex AI)     │      │ + Anomaly Det. │
└─────────────┘      └─────────────────┘      └──────────────────┘      └────────────────┘
                                                                                 │
                                                                                 ▼
                                                                        ┌────────────────┐
                                                                        │   Streamlit    │
                                                                        │   Dashboard    │
                                                                        └────────────────┘
```

## Cortex AI Functions Used

| Function | Purpose |
|----------|---------|
| `CORTEX.CLASSIFY_TEXT` | Auto-categorize tickets (billing, bug, feature_request, account, general_inquiry) |
| `CORTEX.SENTIMENT` | Score ticket sentiment from -1.0 to +1.0 |
| `CORTEX.COMPLETE` | Extract priority, root cause summary, and suggested actions via LLM |
| `CORTEX.TRANSLATE` | Translate non-English tickets to English |

## Project Structure

```
Ticket_Analyzer/
├── Infrastructure.sql      # Database, schemas, and warehouse setup
├── BRONZE_LAYER.sql        # Raw ticket table + sample data (50 tickets)
├── SILVER_LAYER.sql        # Enriched tickets table schema
├── ENRICHMENT_PROC.sql     # Stored procedure: Cortex AI enrichment pipeline
├── GOLD_LAYER.sql          # Dynamic tables: daily metrics, category trends, anomaly detection
├── AUTOMATION_TASK.sql     # Scheduled task: auto-enrichment every 30 minutes
└── app.py/                 # Streamlit-in-Snowflake dashboard
    ├── streamlit_app.py
    ├── snowflake.yml
    └── pyproject.toml
```

## Data Pipeline (Medallion Architecture)

### Bronze Layer
- Raw ticket ingestion with zero transformation
- Supports multiple sources: Zendesk, Jira, CSV, API, Snowpipe
- Includes `is_processed` flag for incremental processing

### Silver Layer
- Cortex AI enrichment via stored procedure `ENRICH_NEW_TICKETS()`
- Produces: category, confidence score, sentiment label/score, priority, root cause summary, suggested action, language detection, and English translation

### Gold Layer
- **DAILY_METRICS** — Daily volume and sentiment KPIs (Dynamic Table, 1-hour lag)
- **CATEGORY_TRENDS** — Weekly category breakdown by source system
- **ANOMALY_LOG** — Flags days with ticket volume > 2 standard deviations above 14-day rolling average
- **PRIORITY_DISTRIBUTION** — Priority x category cross-tab view

## Dashboard Pages

1. **Overview** — KPI cards, daily volume chart, anomaly alerts, sentiment trend
2. **Categories** — Category distribution, average sentiment per category
3. **Sentiment** — Score distribution, breakdown by source system, most negative tickets
4. **Explorer** — Filterable ticket browser with full enrichment details
5. **AI Summarizer** — On-demand executive summaries, ticket deep-dives, and natural language Q&A via `CORTEX.COMPLETE`

## Setup

### Prerequisites
- Snowflake account with Cortex AI enabled
- `ACCOUNTADMIN` role (or equivalent privileges)
- A warehouse (XSMALL is sufficient)

### Deployment Steps

1. **Create infrastructure:**
   ```sql
   -- Run Infrastructure.sql
   ```

2. **Create Bronze table and load sample data:**
   ```sql
   -- Run BRONZE_LAYER.sql
   ```

3. **Create Silver table:**
   ```sql
   -- Run SILVER_LAYER.sql
   ```

4. **Run Cortex enrichment (takes 2-5 min on XSMALL for 50 tickets):**
   ```sql
   -- Run ENRICHMENT_PROC.sql
   ```

5. **Create Gold dynamic tables:**
   ```sql
   -- Run GOLD_LAYER.sql
   ```

6. **Enable automation (optional):**
   ```sql
   -- Run AUTOMATION_TASK.sql
   ```

7. **Deploy the Streamlit app** via Snowsight UI or Snowflake CLI.

## Key Features

- **Fully serverless** — No external infrastructure; everything runs inside Snowflake
- **Incremental processing** — Only unprocessed tickets are enriched (idempotent)
- **Multi-language support** — Auto-detects language and translates to English
- **Anomaly detection** — Statistical z-score alerting on volume spikes
- **Real-time dashboard** — Auto-refreshing Streamlit app with 5-minute data cache
- **AI-powered chat** — Ask questions about your support data in natural language

## Technologies

- Snowflake (Snowpark, Dynamic Tables, Tasks, Stored Procedures)
- Snowflake Cortex AI (CLASSIFY_TEXT, SENTIMENT, COMPLETE, TRANSLATE)
- Streamlit-in-Snowflake
- Python / Pandas

## License

MIT
