import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { CartesianGrid, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import RiskBadge from '../components/common/RiskBadge';
import ParentShell from '../components/common/ParentShell';
import { readyFill, readyText } from '../components/common/risk';
import { METRICS, wordFor } from '../components/checkin/metrics';
import { lengthOf, suggest } from '../components/mind/exercises';
import Figure from '../components/motion/Figure';
import Title from '../components/motion/Title';
import WhenSeen from '../components/motion/WhenSeen';
import { aiPath, useLive } from '../data';
import WeeklyReport from './WeeklyReport';

const CARD = 'bg-gray-800 rounded-2xl p-6 border border-gray-700';
const HEAD = 'text-lg font-black text-white tracking-tight';
const TONES = { red: 'border-rose-500/40', yellow: 'border-amber-500/40', green: 'border-emerald-500/40' };
const SAYS = { red: 'Needs rest today', yellow: 'Take it easy today', green: 'Ready to train' };
const ROUND = 2 * Math.PI * 34;

const dayOf = (iso) => new Date(iso).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
const ago = (iso) => {
  const days = Math.round((new Date().setHours(0, 0, 0, 0) - new Date(iso).setHours(0, 0, 0, 0)) / 86400000);
  return days <= 0 ? 'today' : days === 1 ? 'yesterday' : `${days} days ago`;
};

/** Advice for at home. Asked for by the parent, because it takes a moment to write. */
function HomeRecovery({ child, name, params, hasHistory }) {
  const [asked, setAsked] = useState(false);
  const advice = useLive(asked && hasHistory ? `/ai/parent-recovery/${encodeURIComponent(name)}` : null, params, { fresh: 600000, timeout: 40000 });
  const plan = advice.data;
  return (
    <section className={CARD} id="recovery">
      <div className="flex justify-between items-start gap-4 flex-wrap">
        <div>
          <h2 className={HEAD}>Recovery at home</h2>
          <p className="text-gray-400 text-sm mt-1">Small things you can do with {child} tonight.</p>
        </div>
        {!plan && (
          <button type="button" disabled={!hasHistory || advice.loading} onClick={() => (advice.failed ? advice.reload() : setAsked(true))}
            className="bg-emerald-600 hover:bg-emerald-500 disabled:bg-gray-700 disabled:text-gray-400 text-white px-5 py-2.5 rounded-xl text-sm font-bold transition">
            {advice.loading ? 'Writing it...' : advice.failed ? 'Try again' : 'Get advice'}
          </button>
        )}
      </div>
      {advice.failed && <p role="alert" className="text-rose-300 text-sm mt-4">The advice didn't come through. Try again in a moment.</p>}
      {!hasHistory && <p className="text-gray-400 text-sm mt-4">This opens after {child}'s first check-in.</p>}
      {advice.loading && <div className="grid md:grid-cols-3 gap-4 mt-5" aria-hidden="true">{[1, 2, 3].map((i) => <div key={i} className="h-32 bg-gray-700/40 rounded-xl animate-pulse" />)}</div>}
      {plan && (
        <div className="drop-in mt-5">
          {plan.coach_message && <p className={`border-l-4 pl-4 text-gray-200 leading-relaxed mb-5 ${TONES[plan.risk_level] || TONES.green}`}>{plan.coach_message}</p>}
          {plan.exercises?.length > 0 && (
            <ol className="stagger grid md:grid-cols-3 gap-4">
              {plan.exercises.map((ex, i) => (
                <li key={i} className="bg-gray-900/50 border border-gray-700/60 rounded-xl p-5">
                  <div className="flex justify-between gap-3 mb-2"><p className="text-white font-black">{ex.name}</p><p className="text-emerald-300 text-sm font-bold whitespace-nowrap">{ex.duration}</p></div>
                  {ex.how && <p className="text-gray-300 text-sm leading-relaxed">{ex.how}</p>}
                  {ex.why && <p className="text-gray-400 text-sm leading-relaxed mt-2">{ex.why}</p>}
                </li>
              ))}
            </ol>
          )}
        </div>
      )}
    </section>
  );
}

/** A parent's read-only look at how their child is doing, laid out like the athlete's own dashboard. */
export default function ParentView() {
  const navigate = useNavigate();
  const { state } = useLocation();
  const name = localStorage.getItem('parentChildName') || '';
  const academyId = localStorage.getItem('academyId') || '';
  const child = name.split(' ')[0];
  const params = { academy_id: academyId };
  const who = encodeURIComponent(name);
  const [report, setReport] = useState(!!state?.report);
  const [all, setAll] = useState(false);
  const moved = useRef(false);

  const past = useLive(name && `/wellness/history/${who}`, { ...params, days: 30 }, { every: 30000 });
  const score = useLive(name && aiPath('insights', name), params, { every: 60000, timeout: 30000 });
  const hurt = useLive(name && `/injuries/${who}`, params, { every: 60000 });

  useEffect(() => { if (!name) navigate('/login', { replace: true }); }, [name, navigate]);
  // "Weekly report" in the menu of another page opens it here, once.
  useEffect(() => {
    if (!state?.report || moved.current) return;
    moved.current = true;
    navigate('/parent', { replace: true });
  }, [state, navigate]);

  const checkins = useMemo(() => (past.data?.history || []).filter((c) => !c.logged_by), [past.data]);
  const chart = useMemo(() => checkins.slice(0, 14).reverse().map((c) => ({ ...c, date: dayOf(c.created_at) })), [checkins]);
  const latest = checkins[0];
  const before = checkins[1];
  const insight = score.data;
  const injuries = (hurt.data || []).filter((i) => i.status === 'active' || i.status === 'recovering');
  const ready = insight?.score ?? null;
  const risk = insight?.risk;
  const calm = suggest(latest);
  const message = insight?.athlete_message && insight.athlete_message !== 'No data yet' ? insight.athlete_message : '';

  return (
    <ParentShell current="home" wait={past.loading} problem={past.failed && { what: 'This page', retry: past.reload }} onReport={() => setReport(true)}>
      <div className="flex justify-between items-end gap-4 mb-8 flex-wrap">
        <div>
          <Title className="text-3xl md:text-5xl font-black tracking-tight">{name}</Title>
          <p className="text-gray-400 text-sm md:text-base mt-2">
            {latest ? `Last check-in ${ago(latest.created_at)}` : 'No check-in yet'} · {localStorage.getItem('academyName') || 'Academy'}
          </p>
        </div>
        {latest && risk && risk !== 'unknown' && <RiskBadge risk={risk} />}
      </div>

      {!latest ? (
        <div className={`${CARD} text-center py-16`}>
          <h2 className="text-2xl font-black mb-2">Nothing from {child || 'your child'} yet</h2>
          <p className="text-gray-400 max-w-md mx-auto mb-6">This page fills in after the first check-in. If {child} has checked in before, the name may be spelled differently here.</p>
          <button type="button" onClick={() => { localStorage.removeItem('role'); localStorage.removeItem('parentChildName'); navigate('/login'); }}
            className="bg-indigo-600 hover:bg-indigo-500 text-white px-6 py-3 rounded-xl font-bold text-sm transition">Enter the name again</button>
        </div>
      ) : (
        <div className="grid grid-cols-1 xl:grid-cols-3 gap-6">
          <div className="xl:col-span-2 space-y-6">
            <section className={`glow bg-gray-800 rounded-2xl p-6 md:p-8 border ${TONES[risk] || 'border-gray-700'}`} aria-live="polite">
              <div className="flex flex-col md:flex-row md:items-center gap-6 md:gap-10">
                <div className="flex items-center gap-6 shrink-0">
                  <div className="relative w-32 h-32">
                    <svg viewBox="0 0 80 80" className="w-full h-full -rotate-90" aria-hidden="true">
                      <circle cx="40" cy="40" r="34" fill="none" stroke="#374151" strokeWidth="6" />
                      {ready != null && <circle className="ring-draw" cx="40" cy="40" r="34" fill="none" stroke={readyFill(ready)} strokeWidth="6" strokeLinecap="round"
                        strokeDasharray={ROUND} strokeDashoffset={ROUND * (1 - ready / 100)} />}
                    </svg>
                    <span className={`absolute inset-0 flex items-center justify-center text-4xl font-black ${ready != null ? readyText(ready) : 'text-gray-500'}`}>{ready != null ? <Figure value={ready} /> : '–'}</span>
                  </div>
                  <div className="md:hidden"><p className="text-xl font-black">{SAYS[risk] || 'Working it out'}</p><p className="text-gray-400 text-sm">out of 100</p></div>
                </div>
                <div className="min-w-0">
                  <h2 className="hidden md:block text-2xl font-black tracking-tight mb-2">{SAYS[risk] || (score.loading ? 'Working out today\'s score' : 'No score today')}</h2>
                  {score.loading
                    ? <div className="space-y-2" aria-label="Loading"><div className="h-4 w-72 max-w-full bg-gray-700/60 rounded animate-pulse" /><div className="h-4 w-52 bg-gray-700/60 rounded animate-pulse" /></div>
                    : message
                      ? <><p className="text-gray-400 text-sm font-bold mb-1">What we told {child}</p><p className="text-gray-200 leading-relaxed">{message}{insight.athlete_advice ? ` ${insight.athlete_advice}` : ''}</p></>
                      : <p className="text-gray-300 leading-relaxed">The score goes from 0 to 100. It comes from {child}'s own answers and recent training.</p>}
                </div>
              </div>
            </section>

            <section className="grid grid-cols-2 lg:grid-cols-4 gap-4" aria-label="Last check-in">
              {METRICS.map((m) => {
                const now = latest[m.key];
                const was = before?.[m.key];
                const d = was == null || now == null ? null : now - was;
                const good = m.highIsBad ? d < 0 : d > 0;
                return (
                  <div key={m.key} className="glow bg-gray-800 rounded-2xl p-5 border border-gray-700">
                    <p className="text-gray-400 text-sm font-bold">{m.label}</p>
                    <p className={`text-4xl font-black mt-1 ${m.color}`}><Figure value={now} /><span className="text-gray-500 text-base font-bold">/10</span></p>
                    <div className="h-1.5 bg-gray-700/60 rounded-full overflow-hidden mt-3"><div className="bar-grow h-full rounded-full" style={{ width: `${now * 10}%`, backgroundColor: m.track }} /></div>
                    <p className="text-gray-300 text-sm mt-3">{wordFor(m, now)}</p>
                    {d != null && <p className={`text-xs font-bold mt-0.5 ${d === 0 ? 'text-gray-500' : good ? 'text-emerald-400' : 'text-amber-400'}`}>{d === 0 ? 'Same as last time' : `${d > 0 ? '+' : '−'}${Math.abs(d)} since last time`}</p>}
                  </div>
                );
              })}
            </section>

            <section className={CARD}>
              <div className="flex justify-between items-baseline gap-4 mb-5 flex-wrap">
                <h2 className={HEAD}>The last {chart.length} check-ins</h2>
                <div className="flex gap-4 flex-wrap">{METRICS.map((m) => <span key={m.key} className="flex items-center gap-2 text-gray-300 text-sm"><i className="w-3 h-1 rounded-full" style={{ backgroundColor: m.track }} />{m.label}</span>)}</div>
              </div>
              <WhenSeen height={300}>
                <ResponsiveContainer width="100%" height={300}>
                  <LineChart data={chart} margin={{ left: -18, right: 8, top: 6 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#374151" vertical={false} />
                    <XAxis dataKey="date" tick={{ fill: '#9ca3af', fontSize: 12 }} axisLine={false} tickLine={false} minTickGap={18} />
                    <YAxis domain={[0, 10]} ticks={[0, 5, 10]} tick={{ fill: '#9ca3af', fontSize: 12 }} axisLine={false} tickLine={false} />
                    <Tooltip contentStyle={{ backgroundColor: '#111827', border: '1px solid #374151', borderRadius: '12px' }} />
                    {METRICS.map((m) => <Line key={m.key} type="monotone" dataKey={m.key} name={m.label} stroke={m.track} strokeWidth={2.5} dot={false} activeDot={{ r: 5 }} />)}
                  </LineChart>
                </ResponsiveContainer>
              </WhenSeen>
              <p className="text-gray-400 text-sm mt-3">For soreness, a low line is good. For the others, a high line is good.</p>
            </section>

            <HomeRecovery child={child} name={name} params={params} hasHistory={!!latest} />
          </div>

          <div className="space-y-6">
            <section className="glow relative overflow-hidden rounded-2xl p-6 border border-indigo-500/40" style={{ background: 'linear-gradient(145deg, rgba(79,70,229,.32), rgba(31,41,55,1) 70%)' }}>
              <h2 className={HEAD}>Weekly report</h2>
              <p className="text-gray-300 text-sm leading-relaxed mt-1 mb-5">Attendance, training and what to do next week, on one page. You can save it as a PDF.</p>
              <button type="button" onClick={() => setReport(true)} className="w-full bg-indigo-600 hover:bg-indigo-500 text-white py-3 rounded-xl font-bold text-sm transition">Open the report</button>
            </section>

            {injuries.length > 0 && (
              <section className="bg-gray-800 rounded-2xl p-6 border border-rose-500/30">
                <h2 className={`${HEAD} mb-4`}>{injuries.length === 1 ? 'Injury' : 'Injuries'}</h2>
                <ul className="space-y-3">
                  {injuries.map((i) => (
                    <li key={i.id} className="bg-gray-900/50 rounded-xl p-4 border border-gray-700/50">
                      <div className="flex justify-between gap-3"><p className="text-white font-bold">{i.body_part}, {String(i.injury_type || '').toLowerCase()}</p>
                        <span className={`text-sm font-bold shrink-0 ${i.status === 'active' ? 'text-rose-400' : 'text-amber-400'}`}>{i.status === 'active' ? 'Active' : 'Recovering'}</span></div>
                      <p className="text-gray-400 text-sm mt-1">Since {dayOf(i.date_occurred)}, {i.severity}{i.notes ? `. ${i.notes}` : ''}</p>
                    </li>
                  ))}
                </ul>
              </section>
            )}

            <section className={CARD}>
              <h2 className={HEAD}>Calm and sleep</h2>
              <p className="text-gray-400 text-sm mt-1 mb-4">These fit {child}'s last answers best.</p>
              <ul className="space-y-3 mb-4">
                {calm.map((e) => (
                  <li key={e.id} className="flex gap-4 bg-gray-900/50 border border-gray-700/50 rounded-xl p-4">
                    <i className="w-1.5 rounded-full shrink-0" style={{ backgroundColor: e.accentColor }} />
                    <div><p className="text-white font-bold">{e.name}<span className="text-gray-400 font-normal text-sm">, {lengthOf(e)}</span></p><p className="text-gray-400 text-sm mt-1">{e.when}</p></div>
                  </li>
                ))}
              </ul>
              <Link to="/meditation" className="block text-center border border-gray-600 hover:border-gray-400 text-gray-200 py-3 rounded-xl font-bold text-sm transition">Do one together</Link>
            </section>

            <section className={CARD}>
              <div className="flex items-end justify-between gap-3 mb-3">
                <h2 className={HEAD}>Check-ins</h2>
                <span className="flex gap-4 text-gray-400 text-[11px] font-bold" aria-hidden="true">{['En', 'Sl', 'So', 'Mo'].map((t) => <span key={t} className="w-6 text-center">{t}</span>)}</span>
              </div>
              <ul className="divide-y divide-gray-700/60">
                {checkins.slice(0, all ? 30 : 4).map((c) => (
                  <li key={c.id || c.created_at} className="py-3 first:pt-0">
                    <div className="flex items-center justify-between gap-3">
                      <span className="text-gray-300 text-sm font-bold">{dayOf(c.created_at)}</span>
                      <span className="flex gap-4">
                        {METRICS.map((m) => <span key={m.key} title={m.label} className={`w-6 text-center font-black ${m.color}`}><span className="sr-only">{m.label} </span>{c[m.key]}</span>)}
                      </span>
                    </div>
                    {c.notes && <p className="text-gray-400 text-sm mt-1">“{c.notes}”</p>}
                  </li>
                ))}
              </ul>
              {checkins.length > 4 && <button type="button" onClick={() => setAll(!all)} className="w-full text-indigo-300 hover:text-indigo-200 text-sm font-bold pt-3 transition">{all ? 'Show fewer' : 'Show more'}</button>}
            </section>
          </div>
        </div>
      )}

      {report && <WeeklyReport athleteName={name} academyId={academyId} onClose={() => setReport(false)} isParentView />}
    </ParentShell>
  );
}
