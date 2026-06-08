import streamlit as st
import pandas as pd
 
# ── Page config ─────────────────────────────────────────────
st.set_page_config(
    page_title='Support Ticket Analyzer',
    page_icon='🎫',
    layout='wide',
    initial_sidebar_state='expanded',
)
 
# ── Custom CSS ──────────────────────────────────────────────
st.markdown('''
<style>
  .kpi-card { background:#0f172a; border:1px solid #1e293b;
    border-radius:12px; padding:1.2rem 1.4rem; margin-bottom:1rem; }
  .kpi-label { font-size:12px; color:#64748b;
    text-transform:uppercase; letter-spacing:0.06em; margin:0; }
  .kpi-value { font-size:32px; font-weight:700; color:#f8fafc; margin:4px 0 0; }
  .kpi-pos { font-size:12px; color:#22c55e; }
  .kpi-neg { font-size:12px; color:#ef4444; }
  .kpi-neu { font-size:12px; color:#94a3b8; }
  .anomaly-banner { background:linear-gradient(90deg,#7f1d1d,#991b1b);
    border:1px solid #ef4444; border-radius:8px;
    padding:0.8rem 1.2rem; margin-bottom:1rem; color:#fca5a5; font-size:14px; }
  .section-hdr { font-size:11px; font-weight:600; color:#64748b;
    text-transform:uppercase; letter-spacing:0.08em;
    margin-bottom:0.5rem; border-bottom:1px solid #1e293b; padding-bottom:4px; }
</style>''', unsafe_allow_html=True)
 
# ── Snowflake session (Streamlit-in-Snowflake auto-connects) ─
@st.cache_resource
def get_session():
    from snowflake.snowpark.context import get_active_session
    return get_active_session()
 
@st.cache_data(ttl=300)   # 5-minute cache
def q(sql):
    return get_session().sql(sql).to_pandas()
 
def cortex_complete(prompt, model='snowflake-arctic'):
    safe = prompt.replace("'", "''")
    df = get_session().sql(
        f"SELECT SNOWFLAKE.CORTEX.COMPLETE('{model}','{safe}') AS r"
    ).to_pandas()
    return df['R'].iloc[0] if not df.empty else ''
 
# ── Sidebar ─────────────────────────────────────────────────
with st.sidebar:
    st.markdown('### 🎫 Ticket Analyzer')
    st.caption('Powered by Snowflake Cortex AI')
    st.divider()
    page = st.radio('Navigate', [
        '📊 Overview', '🏷️ Categories',
        '😊 Sentiment', '🔍 Explorer', '🤖 AI Summarizer'
    ], label_visibility='collapsed')
    st.divider()
    days = st.slider('Days back', 7, 90, 30)
    st.divider()
    if st.button('🔄 Refresh'):
        st.cache_data.clear()
        st.rerun()
    anomalies = q('SELECT * FROM SUPPORT_ANALYTICS.GOLD.ANOMALY_LOG'
                  ' ORDER BY METRIC_DATE DESC LIMIT 5')
    if not anomalies.empty:
        st.error(f'⚠️ {len(anomalies)} anomaly day(s)')
 
# ════════════════════════════════════════════════════════════
# PAGE 1: OVERVIEW
# ════════════════════════════════════════════════════════════
if page == '📊 Overview':
    st.title('📊 Support Operations Overview')
 
    # Anomaly banner
    if not anomalies.empty:
        row = anomalies.iloc[0]
        st.markdown(
            f'<div class="anomaly-banner">🚨 <b>Anomaly detected on '
            f'{str(row["METRIC_DATE"])[:10]}</b> — '
            f'{row["ANOMALY_MESSAGE"]} (z={row["Z_SCORE"]})</div>',
            unsafe_allow_html=True)
 
    # KPI cards
    m = q(f'''SELECT COUNT(*) AS T,
               ROUND(AVG(SENTIMENT_SCORE),3) AS S,
               SUM(CASE WHEN PRIORITY=\'critical\' THEN 1 ELSE 0 END) AS C,
               SUM(CASE WHEN SENTIMENT_LABEL=\'negative\' THEN 1 ELSE 0 END) AS N
            FROM SUPPORT_ANALYTICS.SILVER.ENRICHED_TICKETS
            WHERE CREATED_AT >= DATEADD(day,-{days},SYSDATE())''')
    if not m.empty:
        row = m.iloc[0]
        c1,c2,c3,c4 = st.columns(4)
        with c1:
            st.markdown(f'<div class="kpi-card"><p class="kpi-label">Total Tickets</p>'
                        f'<p class="kpi-value">{int(row["T"]):,}</p>'
                        f'<span class="kpi-neu">Last {days} days</span></div>',
                        unsafe_allow_html=True)
        with c2:
            s = float(row['S'])
            cl = 'kpi-pos' if s > 0 else 'kpi-neg'
            st.markdown(f'<div class="kpi-card"><p class="kpi-label">Avg Sentiment</p>'
                        f'<p class="kpi-value">{s:.3f}</p>'
                        f'<span class="{cl}">{"Positive" if s>0.2 else "Negative" if s<-0.2 else "Neutral"}</span></div>',
                        unsafe_allow_html=True)
        with c3:
            st.markdown(f'<div class="kpi-card"><p class="kpi-label">Critical</p>'
                        f'<p class="kpi-value" style="color:#ef4444">{int(row["C"])}</p>'
                        f'<span class="kpi-neg">Immediate action</span></div>',
                        unsafe_allow_html=True)
        with c4:
            n = int(row['N']); t = max(int(row['T']),1)
            st.markdown(f'<div class="kpi-card"><p class="kpi-label">Negative %</p>'
                        f'<p class="kpi-value">{round(n/t*100,1)}%</p>'
                        f'<span class="kpi-neg">{n} tickets</span></div>',
                        unsafe_allow_html=True)
 
    st.divider()
    daily = q(f'SELECT * FROM SUPPORT_ANALYTICS.GOLD.DAILY_METRICS'
              f' WHERE METRIC_DATE >= DATEADD(day,-{days},CURRENT_DATE())'
              f' ORDER BY METRIC_DATE')
    if not daily.empty:
        col1,col2 = st.columns([2,1])
        with col1:
            st.markdown('<p class="section-hdr">Daily ticket volume</p>',
                        unsafe_allow_html=True)
            chart_data = daily.set_index('METRIC_DATE')[['TOTAL_TICKETS','CRITICAL_COUNT']]
            st.bar_chart(chart_data, color=['#3b82f6','#ef4444'])
        with col2:
            st.markdown('<p class="section-hdr">Anomaly log</p>',
                        unsafe_allow_html=True)
            if anomalies.empty:
                st.success('No anomalies 🎉')
            else:
                for _,r in anomalies.head(5).iterrows():
                    st.error(f'**{str(r["METRIC_DATE"])[:10]}**\n{r["ANOMALY_MESSAGE"]}')
    if not daily.empty:
        st.markdown('<p class="section-hdr">Avg sentiment trend</p>',
                    unsafe_allow_html=True)
        st.line_chart(daily.set_index('METRIC_DATE')['AVG_SENTIMENT'], color='#a78bfa')
 
# ════════════════════════════════════════════════════════════
# PAGE 2: CATEGORIES
# ════════════════════════════════════════════════════════════
elif page == '🏷️ Categories':
    st.title('🏷️ Category Intelligence')
    st.caption('Powered by SNOWFLAKE.CORTEX.CLASSIFY_TEXT')
    tix = q(f'''SELECT CATEGORY, SENTIMENT_SCORE, SENTIMENT_LABEL,
                   CATEGORY_CONFIDENCE, SOURCE_SYSTEM, TICKET_ID
                FROM SUPPORT_ANALYTICS.SILVER.ENRICHED_TICKETS
                WHERE CREATED_AT >= DATEADD(day,-{days},SYSDATE())''')
    if not tix.empty:
        col1,col2 = st.columns(2)
        with col1:
            st.markdown('<p class="section-hdr">Category distribution</p>',
                        unsafe_allow_html=True)
            cc = tix.groupby('CATEGORY').size().reset_index(name='cnt')
            st.bar_chart(cc.set_index('CATEGORY')['cnt'])
        with col2:
            st.markdown('<p class="section-hdr">Avg sentiment per category</p>',
                        unsafe_allow_html=True)
            cs = tix.groupby('CATEGORY')['SENTIMENT_SCORE'].mean().sort_values()
            st.bar_chart(cs, horizontal=True, color='#a78bfa')
        # Summary table
        st.markdown('<p class="section-hdr">Category summary table</p>',
                    unsafe_allow_html=True)
        summ = tix.groupby('CATEGORY').agg(
            Count=('TICKET_ID','count'),
            Avg_Sentiment=('SENTIMENT_SCORE','mean'),
            Avg_Confidence=('CATEGORY_CONFIDENCE','mean')
        ).round(3).reset_index()
        st.dataframe(summ, use_container_width=True, hide_index=True)
 
# ════════════════════════════════════════════════════════════
# PAGE 3: SENTIMENT
# ════════════════════════════════════════════════════════════
elif page == '😊 Sentiment':
    st.title('😊 Sentiment Analysis')
    st.caption('SNOWFLAKE.CORTEX.SENTIMENT — Score range: -1.0 to +1.0')
    tix = q(f'''SELECT SENTIMENT_LABEL, SENTIMENT_SCORE,
                   SOURCE_SYSTEM, TICKET_ID, SUBJECT,
                   ROOT_CAUSE_SUMMARY, PRIORITY
                FROM SUPPORT_ANALYTICS.SILVER.ENRICHED_TICKETS
                WHERE CREATED_AT >= DATEADD(day,-{days},SYSDATE())''')
    if not tix.empty:
        pos = (tix['SENTIMENT_LABEL']=='positive').sum()
        neu = (tix['SENTIMENT_LABEL']=='neutral').sum()
        neg = (tix['SENTIMENT_LABEL']=='negative').sum()
        tot = len(tix)
        c1,c2,c3 = st.columns(3)
        with c1:
            st.markdown(f'<div class="kpi-card"><p class="kpi-label">Positive</p>'
                        f'<p class="kpi-value" style="color:#22c55e">{round(pos/tot*100,1)}%</p>'
                        f'<span class="kpi-pos">{pos} tickets</span></div>',
                        unsafe_allow_html=True)
        with c2:
            st.markdown(f'<div class="kpi-card"><p class="kpi-label">Neutral</p>'
                        f'<p class="kpi-value" style="color:#94a3b8">{round(neu/tot*100,1)}%</p>'
                        f'<span class="kpi-neu">{neu} tickets</span></div>',
                        unsafe_allow_html=True)
        with c3:
            st.markdown(f'<div class="kpi-card"><p class="kpi-label">Negative</p>'
                        f'<p class="kpi-value" style="color:#ef4444">{round(neg/tot*100,1)}%</p>'
                        f'<span class="kpi-neg">{neg} tickets</span></div>',
                        unsafe_allow_html=True)
        st.divider()
        col1,col2 = st.columns(2)
        with col1:
            st.markdown('<p class="section-hdr">Score distribution</p>',
                        unsafe_allow_html=True)
            hist_data = pd.cut(tix['SENTIMENT_SCORE'], bins=25).value_counts().sort_index()
            st.bar_chart(hist_data, color='#a78bfa')
        with col2:
            st.markdown('<p class="section-hdr">By source system</p>',
                        unsafe_allow_html=True)
            ss = tix.pivot_table(index='SOURCE_SYSTEM', columns='SENTIMENT_LABEL', aggfunc='size', fill_value=0)
            st.bar_chart(ss)
        st.markdown('<p class="section-hdr">Most negative tickets</p>',
                    unsafe_allow_html=True)
        worst = tix.nsmallest(10,'SENTIMENT_SCORE')[
            ['TICKET_ID','SUBJECT','SENTIMENT_SCORE','PRIORITY','ROOT_CAUSE_SUMMARY']]
        st.dataframe(worst.style.background_gradient(
            subset=['SENTIMENT_SCORE'], cmap='RdYlGn', vmin=-1, vmax=1),
            use_container_width=True, hide_index=True)
 
# ════════════════════════════════════════════════════════════
# PAGE 4: TICKET EXPLORER
# ════════════════════════════════════════════════════════════
elif page == '🔍 Explorer':
    st.title('🔍 Ticket Explorer')
    c1,c2,c3,c4 = st.columns(4)
    with c1: cat = st.selectbox('Category',
        ['All','billing','bug','feature_request','account','general_inquiry'])
    with c2: sent = st.selectbox('Sentiment', ['All','positive','neutral','negative'])
    with c3: pri = st.selectbox('Priority', ['All','critical','high','medium','low'])
    with c4: kw = st.text_input('Search', placeholder='keyword...')
 
    filters = [f'CREATED_AT >= DATEADD(day,-{days},SYSDATE())']
    if cat != 'All': filters.append(f"CATEGORY = '{cat}'")
    if sent != 'All': filters.append(f"SENTIMENT_LABEL = '{sent}'")
    if pri != 'All': filters.append(f"PRIORITY = '{pri}'")
    if kw: filters.append(f"(SUBJECT ILIKE '%{kw}%' OR RAW_TEXT ILIKE '%{kw}%')")
    where = 'WHERE ' + ' AND '.join(filters)
 
    tix = q(f'''SELECT TICKET_ID, SUBJECT, CATEGORY, SENTIMENT_LABEL,
                   SENTIMENT_SCORE, PRIORITY, ROOT_CAUSE_SUMMARY,
                   SUGGESTED_ACTION, SOURCE_SYSTEM, DETECTED_LANGUAGE, ENRICHED_AT
                FROM SUPPORT_ANALYTICS.SILVER.ENRICHED_TICKETS
                {where} ORDER BY CREATED_AT DESC LIMIT 200''')
    st.caption(f'{len(tix)} tickets')
    for _,row in tix.iterrows():
        lang = row.get('DETECTED_LANGUAGE','en')
        flag = f'🌐 {lang.upper()}' if lang and lang != 'en' else ''
        with st.expander(
            f"[{row['TICKET_ID']}] {row.get('SUBJECT','')} · "
            f"{row.get('CATEGORY','—')} · {str(row.get('PRIORITY','')).upper()} {flag}"
        ):
            a,b = st.columns([2,1])
            with a:
                st.markdown(f"**Summary:** {row.get('ROOT_CAUSE_SUMMARY','—')}")
                st.markdown(f"**Action:** {row.get('SUGGESTED_ACTION','—')}")
            with b:
                st.metric('Sentiment', f"{float(row.get('SENTIMENT_SCORE',0)):.3f}")
                st.caption(f"Source: {row.get('SOURCE_SYSTEM','—')}")
 
# ════════════════════════════════════════════════════════════
# PAGE 5: AI SUMMARIZER
# ════════════════════════════════════════════════════════════
elif page == '🤖 AI Summarizer':
    st.title('🤖 AI Summarizer')
    st.caption('On-demand SNOWFLAKE.CORTEX.COMPLETE analysis')
    tab1, tab2, tab3 = st.tabs(['📋 Category Summary', '🔬 Ticket Deep-Dive', '💬 Chat'])
 
    with tab1:
        cat2 = st.selectbox('Category to summarize',
            ['billing','bug','feature_request','account','general_inquiry','all'])
        if st.button('Generate Executive Summary ✨', type='primary'):
            with st.spinner('Running CORTEX.COMPLETE...'):
                cond = '' if cat2=='all' else f"WHERE CATEGORY='{cat2}'"
                df = q(f'SELECT ROOT_CAUSE_SUMMARY, PRIORITY, SENTIMENT_SCORE'
                       f' FROM SUPPORT_ANALYTICS.SILVER.ENRICHED_TICKETS {cond}'
                       f' ORDER BY CREATED_AT DESC LIMIT 20')
                if not df.empty:
                    digest = '\n'.join(
                        f"- [{r['PRIORITY']}] {r['ROOT_CAUSE_SUMMARY']}"
                        for _,r in df.iterrows() if r['ROOT_CAUSE_SUMMARY']
                    )
                    prompt = (f'You are a support ops analyst. Here are {len(df)} ticket summaries '
                              f'for category {cat2}:\n{digest}\n\n'
                              f'Write a 3-paragraph executive summary: (1) top recurring issues, '
                              f'(2) customer sentiment patterns, (3) recommended team actions. '
                              f'Max 200 words. Be specific.')
                    st.markdown('### 📝 Executive Summary')
                    st.markdown(cortex_complete(prompt))
 
    with tab2:
        tid = st.text_input('Ticket ID', placeholder='e.g. TKT-037')
        if tid:
            row_df = q(f"SELECT * FROM SUPPORT_ANALYTICS.SILVER.ENRICHED_TICKETS"
                       f" WHERE TICKET_ID = '{tid.strip()}'")
            raw_df = q(f"SELECT RAW_TEXT FROM SUPPORT_ANALYTICS.BRONZE.RAW_TICKETS"
                       f" WHERE TICKET_ID = '{tid.strip()}'")
            if not row_df.empty:
                r = row_df.iloc[0]
                c1,c2,c3 = st.columns(3)
                c1.metric('Category', r.get('CATEGORY','—'))
                c2.metric('Priority', r.get('PRIORITY','—'))
                c3.metric('Sentiment', f"{float(r.get('SENTIMENT_SCORE',0)):.3f}")
                st.markdown(f"**Summary:** {r.get('ROOT_CAUSE_SUMMARY','—')}")
                if not raw_df.empty:
                    with st.expander('Raw ticket text'):
                        st.text(raw_df.iloc[0]['RAW_TEXT'])
                if st.button('🔬 Deep-dive analysis'):
                    with st.spinner('Calling Cortex...'):
                        rt = raw_df.iloc[0]['RAW_TEXT'] if not raw_df.empty else ''
                        p = (f'Analyze this support ticket in detail.\n'
                             f'Subject: {r.get("SUBJECT","")}\nBody: {rt[:800]}\n'
                             f'Category: {r.get("CATEGORY","")}\n'
                             f'Sentiment: {r.get("SENTIMENT_SCORE",0):.2f}\n\n'
                             f'Provide:\n1. Root cause analysis (2-3 sentences)\n'
                             f'2. Customer emotion assessment\n'
                             f'3. Step-by-step resolution\n'
                             f'4. Escalation recommendation (yes/no + reason)\n'
                             f'5. Estimated resolution time\n'
                             f'Format with numbered sections.')
                        st.markdown(cortex_complete(p))
 
    with tab3:
        st.markdown('Ask questions about your support data in plain English.')
        if 'hist' not in st.session_state:
            st.session_state.hist = []
        for msg in st.session_state.hist:
            with st.chat_message(msg['role']):
                st.markdown(msg['content'])
        uq = st.chat_input('e.g. Which category is most negative this week?')
        if uq:
            st.session_state.hist.append({'role':'user','content':uq})
            with st.chat_message('user'):
                st.markdown(uq)
            with st.chat_message('assistant'):
                with st.spinner('Fetching data and calling Cortex...'):
                    ctx_df = q('''SELECT CATEGORY, COUNT(*) AS CNT,
                                    ROUND(AVG(SENTIMENT_SCORE),3) AS AVG_S,
                                    SUM(CASE WHEN PRIORITY=\'critical\' THEN 1 ELSE 0 END) AS CRIT
                                 FROM SUPPORT_ANALYTICS.SILVER.ENRICHED_TICKETS
                                 WHERE CREATED_AT >= DATEADD(day,-7,SYSDATE())
                                 GROUP BY CATEGORY ORDER BY CNT DESC''')
                    ctx = ctx_df.to_string(index=False) if not ctx_df.empty else 'No data'
                    p = (f'You are a support ops analyst with this weekly data:\n{ctx}\n\n'
                         f'Answer concisely (max 100 words): {uq}')
                    ans = cortex_complete(p)
                    st.markdown(ans)
                    st.session_state.hist.append({'role':'assistant','content':ans})
