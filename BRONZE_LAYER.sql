--Bronze Layer — Raw ticket landing table
CREATE OR REPLACE TABLE RAW_TICKETS (
    ticket_id         VARCHAR(50)    NOT NULL
                      COMMENT 'Unique ID from source system (Zendesk, Jira, etc.)',
    source_system     VARCHAR(50)    DEFAULT 'csv'
                      COMMENT 'zendesk | jira | csv | api | snowpipe',
    subject           VARCHAR(500)
                      COMMENT 'Ticket subject / title line',
    raw_text          TEXT           NOT NULL
                      COMMENT 'Full raw ticket body — the text Cortex will process',
    submitter_email   VARCHAR(255)
                      COMMENT 'Customer email address',
    created_at        TIMESTAMP_NTZ
                      COMMENT 'When ticket was created in the source system',
    ingested_at       TIMESTAMP_NTZ  DEFAULT SYSDATE()
                      COMMENT 'When this row landed in Snowflake Bronze',
    raw_metadata      VARIANT
                      COMMENT 'JSON blob — any extra fields from source API',
    is_processed      BOOLEAN        DEFAULT FALSE
                      COMMENT 'FALSE = not yet enriched by Silver. TRUE = enrichment done.',
    PRIMARY KEY (ticket_id)
);

DESCRIBE TABLE RAW_TICKETS;
/*
 -- SNOWPIPE CREATION 
-- Step 1: Create an external stage pointing at your S3 bucket
CREATE OR REPLACE STAGE BRONZE.RAW_TICKETS_STAGE
    URL            = 's3://your-bucket-name/tickets/'
    CREDENTIALS    = (AWS_KEY_ID = 'YOUR_KEY' AWS_SECRET_KEY = 'YOUR_SECRET')
    FILE_FORMAT    = (TYPE = CSV
                      FIELD_OPTIONALLY_ENCLOSED_BY = '"'
                      SKIP_HEADER = 1
                      NULL_IF = ('NULL', 'null', ''))
    COMMENT        = 'S3 stage for incoming ticket CSV files';
 
-- Step 2: Create the Snowpipe with AUTO_INGEST = TRUE
--         AWS SQS notification must be configured on the S3 bucket
CREATE OR REPLACE PIPE BRONZE.TICKETS_PIPE
    AUTO_INGEST = TRUE
    COMMENT     = 'Auto-ingests CSV files dropped into the S3 stage'
AS
COPY INTO BRONZE.RAW_TICKETS (
    ticket_id, subject, raw_text, submitter_email, created_at, source_system
)
FROM (
    SELECT
        $1,              -- ticket_id
        $2,              -- subject
        $3,              -- raw_text
        $4,              -- submitter_email
        $5::TIMESTAMP_NTZ,  -- created_at
        $6               -- source_system
    FROM @BRONZE.RAW_TICKETS_STAGE
);
 
-- Check pipe status
SELECT SYSTEM$PIPE_STATUS('BRONZE.TICKETS_PIPE');  */

 
 
USE SCHEMA SUPPORT_ANALYTICS.BRONZE;
 
INSERT INTO RAW_TICKETS
    (ticket_id, source_system, subject, raw_text, submitter_email, created_at)
VALUES
 
-- ── BILLING CATEGORY (8 tickets) ──────────────────────────
('TKT-001','zendesk','Charged twice this month',
 'Hi, I was charged $29.99 twice on my credit card for my subscription
  on March 1st. Please refund the duplicate charge immediately.
  This is completely unacceptable and I expect a resolution today.',
 'john.doe@gmail.com', DATEADD(day,-28,SYSDATE())),
 
('TKT-002','zendesk','Invoice not received for January',
 'I need my January invoice for accounting purposes. I have checked
  my email and spam folder thoroughly. My account number is ACC-4421.
  Please resend it urgently as my accountant needs it by Friday.',
 'finance@acmecorp.com', DATEADD(day,-25,SYSDATE())),
 
('TKT-003','csv','Cancel subscription and full refund',
 'I want to cancel my annual subscription immediately and receive a
  prorated refund. I signed up 3 months ago and I am not satisfied
  with the product features. I was promised more functionality.',
 'sarah.jones@outlook.com', DATEADD(day,-22,SYSDATE())),
 
('TKT-004','api','Wrong plan charged — need correction',
 'Your billing system charged me for the Enterprise plan at $199/month
  but I clearly selected Professional at $99/month. The $100 difference
  has been applied for 2 months. I need an immediate correction and
  credit of $200 to my account.',
 'cto@startup.io', DATEADD(day,-20,SYSDATE())),
 
('TKT-005','zendesk','Payment method update keeps failing',
 'Every time I navigate to the billing portal and try to update my
  credit card I get a generic error message. I have tried three
  different valid cards. This has been happening for 5 days.',
 'mike.smith@yahoo.com', DATEADD(day,-18,SYSDATE())),
 
('TKT-006','csv','Subscription auto-renewed without notice',
 'My annual subscription renewed automatically yesterday for $349.
  I never received the renewal reminder email you promised to send
  14 days in advance. I would like a full refund and to cancel.',
 'unhappy@customer.net', DATEADD(day,-15,SYSDATE())),
 
('TKT-007','jira','Tax invoice required for enterprise audit',
 'We are undergoing an external audit and require proper tax invoices
  with VAT breakdown for all 12 months of last year. Please provide
  these in PDF format to our accounts team at audit@corp.com.',
 'accounts@enterprise.org', DATEADD(day,-12,SYSDATE())),
 
('TKT-008','api','Discount code not applied at checkout',
 'I used the discount code SAVE20 at checkout but the 20% discount
  was not applied to my final invoice. I was charged full price.
  Please apply the discount retroactively or issue a credit.',
 'promo@user.com', DATEADD(day,-10,SYSDATE())),
 
-- ── BUG CATEGORY (10 tickets) ─────────────────────────────
('TKT-009','jira','App crashes on launch — iOS 17',
 'Your iOS app crashes immediately on launch after I updated to iOS 17.
  I have reinstalled twice. Worked fine on iOS 16. Device: iPhone 14 Pro.
  App version 4.2.1. Crash log attached. This is blocking my daily work.',
 'dev@techfirm.com', DATEADD(day,-17,SYSDATE())),
 
('TKT-010','csv','CSV export button does nothing',
 'The CSV export feature has stopped working completely for 3 days.
  I click Export, the loading spinner appears for 2 seconds, then
  nothing happens. No file is downloaded. Chrome latest on MacOS Sonoma.',
 'analyst@dataco.com', DATEADD(day,-15,SYSDATE())),
 
('TKT-011','zendesk','CRITICAL: Data changes not saving',
 'Production blocker: when my team saves any record the changes
  disappear immediately after page refresh. This affects all 20 users.
  We cannot do any work. This started after your Friday deployment.',
 'ops@enterprise.com', DATEADD(day,-14,SYSDATE())),
 
('TKT-012','api','REST API /v2/users returning 500 errors',
 'Your REST API endpoint /v2/users started returning HTTP 500 errors
  at 14:30 UTC today. Error body: InternalServerError: database
  connection pool exhausted. All other endpoints respond normally.',
 'backend@fintech.io', DATEADD(day,-12,SYSDATE())),
 
('TKT-013','jira','Dashboard widgets infinite spinner',
 'Three of my five dashboard widgets show a perpetual loading spinner.
  This started after your last deployment on Friday evening. Five
  colleagues on my team have exactly the same issue. No console errors.',
 'pm@bigco.com', DATEADD(day,-11,SYSDATE())),
 
('TKT-014','zendesk','Alert notification emails not arriving',
 'I configured alert notifications in settings but I am not receiving
  any emails whatsoever. My email address is verified. Checked spam.
  Tested with two different email providers. Nothing arrives.',
 'user@personal.com', DATEADD(day,-10,SYSDATE())),
 
('TKT-015','csv','Dark mode broken in Firefox 119',
 'The dark mode toggle does not work in Firefox 119 on Windows 11.
  When I click the toggle it switches for one second then reverts
  back to light mode. Works correctly in Chrome and Edge.',
 'ux@agency.com', DATEADD(day,-9,SYSDATE())),
 
('TKT-016','api','Search returning empty for existing records',
 'The global search bar returns zero results for records I can
  visually see in the table. I searched by name, email, and ID.
  This worked perfectly last week. Reindexing did not help.',
 'broken@search.com', DATEADD(day,-7,SYSDATE())),
 
('TKT-017','jira','Duplicate records after CSV import',
 'After importing a 500-row CSV file yesterday I now have 1000 records.
  The import apparently ran twice. I need help bulk-deleting the
  duplicates. There is no bulk delete option in the UI.',
 'dup@dataissue.com', DATEADD(day,-6,SYSDATE())),
 
('TKT-018','zendesk','Webhook not firing on order.completed event',
 'I configured a webhook for the order.completed event 3 days ago.
  It has never fired once. I verified the endpoint with RequestBin.
  The endpoint is live and returns HTTP 200. Config looks correct.',
 'dev@ecomm.shop', DATEADD(day,-5,SYSDATE())),
 
-- ── FEATURE REQUEST CATEGORY (7 tickets) ──────────────────
('TKT-019','zendesk','Please add bulk delete for records',
 'It would be extremely helpful to have a bulk delete option in the
  records table view. Currently I must delete one record at a time
  which takes forever when cleaning up hundreds of test records.',
 'ops@smallbiz.com', DATEADD(day,-8,SYSDATE())),
 
('TKT-020','csv','Native Slack integration for notifications',
 'We would love a native Slack integration so our team can receive
  ticket and alert notifications directly in our Slack channels.
  Many competitors already offer this and it is a team requirement.',
 'collab@remote.team', DATEADD(day,-7,SYSDATE())),
 
('TKT-021','api','Two-factor authentication (2FA / MFA)',
 'Please add TOTP-based two-factor authentication or hardware key
  support. Our company security policy mandates MFA before we can
  expand your product to the full 500-person organisation.',
 'security@corp.com', DATEADD(day,-7,SYSDATE())),
 
('TKT-022','jira','Dark mode with system preference sync',
 'A dark mode would significantly reduce eye strain for our team
  who work extended hours. Ideally it would sync with the OS
  system preference and auto-switch at sunset. Great product overall.',
 'dev@agency.io', DATEADD(day,-6,SYSDATE())),
 
('TKT-023','zendesk','Android mobile application',
 'Are there plans for an Android app? The mobile web experience is
  not responsive enough for field work. A dedicated Android app would
  let our 30 field technicians work offline. Love the desktop version.',
 'android.user@gmail.com', DATEADD(day,-5,SYSDATE())),
 
('TKT-024','csv','API rate limit increase request',
 'We are building an integration that requires higher throughput.
  Current limit of 100 req/min is too low for our use case.
  Would it be possible to increase to 1000 req/min on Enterprise?',
 'api.heavy@user.com', DATEADD(day,-4,SYSDATE())),
 
('TKT-025','api','Custom report builder',
 'It would be great to have a drag-and-drop custom report builder
  where we can select metrics, dimensions, and date ranges without
  needing to export to CSV and use Excel. This is my top feature ask.',
 'reports@manager.com', DATEADD(day,-3,SYSDATE())),
 
-- ── ACCOUNT CATEGORY (8 tickets) ──────────────────────────
('TKT-026','zendesk','Locked out — password reset loop',
 'I cannot log in to my account. I have reset my password four times
  and each time I still receive invalid credentials on the next login.
  My email is locked.user@company.com. Please manually reset my account.',
 'locked.user@company.com', DATEADD(day,-4,SYSDATE())),
 
('TKT-027','csv','Transfer account to personal email',
 'I am changing employers and need to transfer my account from
  my_old@company.com to my_personal@gmail.com. All subscription
  history, data, and billing should transfer with it.',
 'my_old@company.com', DATEADD(day,-4,SYSDATE())),
 
('TKT-028','api','Cannot invite team members on Team plan',
 'I am the account owner on the Team plan which allows 10 users.
  When I try to invite additional members I get Permission denied.
  I currently have 3 users and am trying to add a 4th.',
 'owner@startup.co', DATEADD(day,-3,SYSDATE())),
 
('TKT-029','zendesk','Okta SSO broken for entire company',
 'None of our 50 employees have been able to log in via Okta SSO
  since yesterday afternoon. Direct email/password login still works.
  The SAML assertion appears to be failing. This is a P1 incident.',
 'it.admin@enterprise.org', DATEADD(day,-3,SYSDATE())),
 
('TKT-030','jira','GDPR right to erasure request',
 'Under GDPR Article 17 I formally request complete deletion of my
  account and all associated personal data from your systems.
  Please confirm deletion in writing within the statutory 30 days.',
 'privacy@rights.eu', DATEADD(day,-2,SYSDATE())),
 
('TKT-031','csv','How do I export all my data?',
 'I want to make a complete backup of my account before migrating.
  Can you walk me through the steps to export everything — records,
  attachments, history, and settings? Thank you for your help.',
 'backup@user.com', DATEADD(day,-2,SYSDATE())),
 
('TKT-032','api','SOC2 Type II certification request',
 'We are evaluating your platform for enterprise deployment.
  Could you provide your SOC2 Type II report and clarify your data
  residency policy for EU customers? Our procurement team requires this.',
 'compliance@bigbank.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-033','zendesk','Nonprofit pricing inquiry',
 'We are a registered 501c3 nonprofit with a very limited budget.
  Do you offer discounted pricing for nonprofit organisations?
  We love your product and would really like to use it.',
 'admin@nonprofit.org', DATEADD(day,-1,SYSDATE())),
 
-- ── NON-ENGLISH TICKETS (triggers TRANSLATE) ───────────────
('TKT-034','zendesk','Problema con la facturacion',
 'Me han cobrado dos veces este mes por mi suscripcion. El cargo
  duplicado es de 29.99 euros. Necesito un reembolso urgente.
  Mi numero de cuenta es ESP-9921. Esto es completamente inaceptable.',
 'usuario@correo.es', DATEADD(day,-12,SYSDATE())),
 
('TKT-035','csv','Probleme de connexion au compte',
 'Je ne peux pas me connecter a mon compte depuis hier matin.
  J ai essaye de reinitialiser mon mot de passe trois fois sans
  succes. Pouvez-vous m aider rapidement s il vous plait?',
 'utilisateur@email.fr', DATEADD(day,-11,SYSDATE())),
 
('TKT-036','api','Anwendung sturzt beim Start ab',
 'Die mobile Anwendung sturzt sofort beim Start auf meinem Android
  Telefon ab. Ich habe die neueste Version installiert und die App
  neu installiert. Bitte beheben Sie diesen Fehler dringend.',
 'nutzer@deutsch.de', DATEADD(day,-10,SYSDATE())),
 
-- ── CRITICAL / URGENT TICKETS ──────────────────────────────
('TKT-037','zendesk','URGENT: Complete production outage',
 'CRITICAL ESCALATION: Our entire organisation of 150 users cannot
  access the system at all since 09:00 UTC. Complete outage.
  We are losing approximately $10000 per hour. Need a call NOW.
  Executive sponsor has been notified. Please escalate immediately.',
 'cto@bigenterprise.com', DATEADD(day,-6,SYSDATE())),
 
('TKT-038','jira','Suspected data breach — urgent security review',
 'We have identified suspicious login activity from 12 unfamiliar
  IP addresses over the past 48 hours. We suspect unauthorised access
  to our account data. Require immediate security audit and incident
  response. This cannot wait. Please contact our CISO directly.',
 'security@financegroup.com', DATEADD(day,-5,SYSDATE())),
 
-- ── POSITIVE / HAPPY TICKETS ───────────────────────────────
('TKT-039','zendesk','Excellent support from your team',
 'I just wanted to take a moment to say how impressed I am with
  your support team. Tom resolved my billing issue in under an hour
  and was incredibly professional and kind throughout. Wonderful service!',
 'happy@customer.com', DATEADD(day,-3,SYSDATE())),
 
('TKT-040','csv','Bulk import feature works perfectly now',
 'The bulk import feature you fixed in last week is working absolutely
  perfectly now. Our team has saved at least 3 hours per day. This was
  the most requested fix and you delivered it quickly. Thank you!',
 'satisfied@team.com', DATEADD(day,-2,SYSDATE())),
 
-- ── LOGIN SPIKE CLUSTER (triggers Anomaly Detection) ───────
-- All 10 tickets on the same day = volume spike = z-score > 2
('TKT-041','api','Cannot login since Friday update',
 'After the update pushed Friday evening I cannot log in at all.
  Getting invalid credentials even though my password is correct.
  Password reset does not help either.',
 'affected1@users.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-042','zendesk','Login completely broken after update',
 'I have seen multiple reports of this. Login stopped working for
  my entire department after Friday evening deployment. Please
  roll back the update or provide a hotfix urgently.',
 'affected2@users.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-043','csv','Authentication failure — entire team affected',
 'None of my 8 team members can log in since yesterday. We are all
  getting the same authentication error. This is blocking all work.
  We need resolution before the business day starts.',
 'affected3@team.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-044','jira','SSO infinite redirect loop post-update',
 'After the Friday update our SSO login enters an infinite redirect
  loop. It accepts the credentials then immediately redirects back
  to the login page. Have tried Chrome, Firefox, and Safari.',
 'affected4@corp.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-045','api','Magic link login giving expired token',
 'Magic link emails arrive instantly but clicking the link shows
  token expired immediately — even within 5 seconds of receiving it.
  This is my only login method since I use passwordless auth.',
 'affected5@sso.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-046','zendesk','Two-factor auth code rejected every time',
 'My TOTP codes are being rejected at login even though my
  authenticator app time is synced correctly. I have tried 5
  consecutive codes. This started after your Friday release.',
 'affected6@user.net', DATEADD(day,-1,SYSDATE())),
 
('TKT-047','csv','Browser extension blocking login page',
 'Your login page is completely blank in Chrome since the update.
  Disabled all extensions — still blank. Works in Incognito mode.
  Cleared cache and cookies. Same result on two different computers.',
 'affected7@chrome.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-048','jira','Session expires immediately after login',
 'I can log in successfully but the session expires the moment
  I land on the dashboard — redirected back to login instantly.
  Cookie settings are correct. Tried on three browsers.',
 'affected8@session.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-049','api','Account locked after password reset',
 'I followed the password reset flow but my account was locked
  immediately after setting the new password. The lockout message
  says too many failed attempts even though I just reset it.',
 'affected9@locked.com', DATEADD(day,-1,SYSDATE())),
 
('TKT-050','zendesk','Login works on mobile but not desktop',
 'I can log in on the mobile app but the web login on desktop fails.
  Same credentials. Same network. Desktop gives session_invalid error.
  This affects 3 colleagues at my company on the same day.',
 'affected10@weird.com', DATEADD(day,-1,SYSDATE()));
 
 --Data load checking
 SELECT * FROM RAW_TICKETS LIMIT 15;

--The last 10 tickets (TKT-041 to TKT-050) all have created_at = DATEADD(day,-1,SYSDATE()), simulating a login-failure spike. This will trigger the Gold anomaly detection and create the alert banner in the Streamlit dashboard.