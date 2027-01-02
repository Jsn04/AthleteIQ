import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import Answers from '../components/athlete/Answers';
import Injuries from '../components/athlete/Injuries';
import Lane from '../components/athlete/Lane';
import { INJURY, READY } from '../components/athlete/lanes';
import { readHistory } from '../components/checkin/metrics';
import ParentShell from '../components/common/ParentShell';
import { lengthOf, suggest } from '../components/mind/exercises';
import Title from '../components/motion/Title';
import { today } from '../components/squad/squad';
import { aiPath, useLive } from '../data';
import { leave, outside } from '../passes';
import WeeklyReport from './WeeklyReport';

const H2 = 'text-xl font-bold tracking-tight text-white';
const SAYS = { green: 'can train as planned', yellow: 'should go easier today', red: 'should rest today' };
const real = (text) => (text && !['No data yet', 'Insight temporarily unavailable'].includes(text) ? text : '');
const ago = (iso) => {
  const days = Math.round((new Date().setHours(0, 0, 0, 0) - new Date(iso).setHours(0, 0, 0, 0)) / 86400000);
  return days <= 0 ? 'today' : days === 1 ? 'yesterday' : `${days} days ago`;
};

/** Advice for at home. Asked for by the parent, because it takes a moment to write. */
function Tonight({ child, name, params, calm }) {
  const [asked, setAsked] = useState(false);
  const advice = useLive(asked ? `/ai/parent-recovery/${encodeURIComponent(name)}` : null, params, { fresh: 600000, timeout: 40000 });
  const plan = advice.data;
  return (
    <section aria-labelledby="tonight">
      <h2 id="tonight" className={H2}>Tonight at home</h2>
      <div className="grid lg:grid-cols-[minmax(0,1.4fr)_minmax(0,1fr)] gap-x-16 gap-y-10 mt-4">
        <div aria-live="polite">
          {!plan && (
            <>
              <p className="text-gray-300 leading-relaxed max-w-[56ch]">Small things that help {child} recover, chosen from the last answers. It takes a few seconds to write.</p>
              <button type="button" disabled={advice.loading} onClick={() => (advice.failed ? advice.reload() : setAsked(true))}
                className="mt-5 rounded-xl bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 disabled:text-gray-300 px-6 py-3 font-bold text-white transition-colors">
                {advice.loading ? 'Writing it' : advice.failed ? 'Try again' : 'Get advice for tonight'}
              </button>
              {advice.failed && <p role="alert" className="text-rose-300 mt-4">The advice didn't come through. Try again in a moment.</p>}
            </>
          )}
          {plan && (
            <div className="drop-in">
              {plan.coach_message && <p className="text-gray-100 leading-relaxed max-w-[62ch]">{plan.coach_message}</p>}
              <ol className="mt-4">
                {(plan.exercises || []).map((ex, i) => (
                  <li key={i} className="grid grid-cols-[1fr_auto] gap-x-6 py-4 border-b border-gray-700/70">
                    <span className="font-semibold text-gray-100">{ex.name}</span>
                    <span className="text-gray-300 tabular-nums">{ex.duration}</span>
                    <span className="col-span-2 text-gray-400 leading-relaxed mt-1">{[ex.how, ex.why].filter(Boolean).join(' ')}</span>
                  </li>
                ))}
              </ol>
            </div>
          )}
        </div>
        <div>
          <h3 className="font-semibold text-gray-100">Calm down together</h3>
          <ul className="mt-2">
            {calm.map((e) => <li key={e.id} className="py-3 border-b border-gray-700/70"><span className="font-semibold text-gray-100">{e.name}</span><span className="text-gray-400">, {lengthOf(e)}</span><span className="block text-gray-400 text-sm mt-0.5">{e.when}</span></li>)}
          </ul>
          <Link to="/meditation" className="inline-block mt-4 font-semibold text-indigo-300 hover:text-white underline underline-offset-4">Start one</Link>
        </div>
      </div>
    </section>
  );
}

/** What a parent sees of one child: what today should be, how they have felt, and what would help at home. */
export default function ParentView() {
  const navigate = useNavigate();
  const { state } = useLocation();
  const academyId = localStorage.getItem('academyId') || '';
  const name = localStorage.getItem('parentChildName') || '';
  const child = name.split(' ')[0];
  const params = { academy_id: academyId };
  const who = encodeURIComponent(name);
  const [report, setReport] = useState(!!state?.report);
  const moved = useRef(false);

  const past = useLive(name && `/wellness/history/${who}`, { ...params, days: 30 }, { every: 30000 });
  const score = useLive(name && aiPath('insights', name), params, { every: 60000, timeout: 30000 });
  const danger = useLive(name && aiPath('risks', name), params, { every: 60000, timeout: 30000 });
  const hurt = useLive(name && `/injuries/${who}`, params, { every: 60000 });

  // "Weekly report" in the menu of another page opens it here, once.
  useEffect(() => {
    if (!state?.report || moved.current) return;
    moved.current = true;
    navigate('/parent', { replace: true });
  }, [state, navigate]);

  const rows = useMemo(() => past.data?.history || [], [past.data]);
  const own = useMemo(() => rows.filter((r) => !r.logged_by), [rows]);
  const { todays, streak } = readHistory(rows);
  const latest = own[0];
  const insight = score.data || null;
  // The coach's own rule, so that both read the same plan for today.
  const me = today({ name }, todays ? [{ ...todays, athlete_name: name }] : [], insight, danger.data || null);
  const told = [real(insight?.athlete_message), real(insight?.athlete_advice)].filter(Boolean).join(' ');
  const injuries = (hurt.data || []).filter((i) => i.status === 'active' || i.status === 'recovering');

  return (
    <ParentShell current="home" wait={past.loading} problem={past.failed && { what: 'This page', retry: past.reload }} onReport={() => setReport(true)}>
      <header className="flex flex-wrap items-end justify-between gap-5 mb-7">
        <div>
          <Title className="text-3xl sm:text-5xl font-bold tracking-tight text-white">{latest && SAYS[me.plan] ? `${child} ${SAYS[me.plan]}` : name}</Title>
          <p className="text-gray-400 mt-2">{[latest && SAYS[me.plan] && name, localStorage.getItem('academyName'), latest ? `last check-in ${ago(latest.created_at)}` : 'no check-in yet', streak > 1 && `${streak} days in a row`].filter(Boolean).join(', ')}</p>
        </div>
        {latest && <button type="button" onClick={() => setReport(true)} className="rounded-xl bg-indigo-600 hover:bg-indigo-500 px-7 py-3.5 font-bold text-white transition-colors">Weekly report</button>}
      </header>

      {!latest ? (
        <section className="rounded-2xl bg-[#141c2b] border border-gray-700/70 p-7 sm:p-10">
          <Lane parts={READY} value={null} big label="Ready to train" />
          <p className="text-lg text-gray-100 mt-8 max-w-prose">This page fills in after {child}'s first check-in. It takes 30 seconds, before training.</p>
          <button type="button" onClick={() => { leave(); navigate(outside()); }} className="mt-6 rounded-xl border border-gray-600 hover:border-gray-300 px-6 py-3 font-bold text-white transition-colors">Open another child</button>
        </section>
      ) : (
        <div className="space-y-12">
          <section aria-label="Today" className="rounded-2xl bg-[#141c2b] border border-gray-700/70 p-5 sm:p-8">
            <Lane parts={READY} value={me.ready} part={me.plan} big tag={me.ready != null && `${child} ${me.ready}`} label="Ready to train" />
            <div className="grid lg:grid-cols-[minmax(0,1.5fr)_minmax(0,1fr)] gap-x-14 gap-y-9 mt-7">
              <div>
                <h2 className="font-semibold text-gray-100">{told ? `What we told ${child}` : 'Where this comes from'}</h2>
                <p className="text-lg leading-relaxed text-gray-100 mt-2 max-w-[60ch]">{score.loading ? 'Working out the score.' : told || `The score goes from 0 to 100. It comes from ${child}'s own answers and recent training.`}</p>
                {!todays && me.ready != null && <p className="text-gray-400 mt-2">No check-in today, so this is from earlier answers.</p>}
              </div>
              <div>
                <h2 className="font-semibold text-gray-100">Injury risk</h2>
                <Lane parts={INJURY} value={me.danger} part={me.injury} label="Injury risk" />
              </div>
            </div>
          </section>

          <Answers history={own} child={child} />
          <Tonight child={child} name={name} params={params} calm={suggest(latest)} />
          <Injuries list={injuries} />
        </div>
      )}

      {report && <WeeklyReport athleteName={name} academyId={academyId} onClose={() => setReport(false)} isParentView />}
    </ParentShell>
  );
}
