import React, { useState, useMemo } from 'react';
import WhenSeen from '../components/motion/WhenSeen';
import { useParams, useNavigate } from 'react-router-dom';
import CoachShell from '../components/common/CoachShell';
import { comparedToUsual } from '../components/common/risk';
import Title from '../components/motion/Title';
import { coachHome, isGymAcademy } from '../homeRoutes';
import { GymLogModal } from './GymTrainerDashboard';
import api from '../api';
import { aiPath, useLive } from '../data';
import DidntLoad from '../components/common/DidntLoad';
import { LEVEL_FILL, levelText, readyText } from '../components/common/risk';
import Stats from '../components/common/Stats';
import Panel from '../components/common/Panel';
import Close from '../components/common/Close';
import { Go, success } from './landing/Form';
import RiskBadge from '../components/common/RiskBadge';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import BulkLogModal from './BulkLogModal';
import WeeklyReport from './WeeklyReport';
import ParentCode from '../components/profile/ParentCode';
import CoachContacts from '../components/profile/CoachContacts';
import Performance from '../components/performance/Performance';
import ResetPassword from '../components/profile/ResetPassword';
import { sameName } from '../components/profile/profile';
import TopLoader from '../components/common/TopLoader';
import {
  LineChart, Line, AreaChart, Area, XAxis, YAxis, CartesianGrid,
  Tooltip, ResponsiveContainer,
} from 'recharts';

const ANSWERS = [['energy', 'Energy'], ['sleep', 'Sleep'], ['soreness', 'Soreness'], ['mood', 'Mood']];
const AXIS = { fill: 'rgb(var(--soft))', fontSize: 14 };
const TIP = { backgroundColor: 'rgb(var(--paper))', border: '1px solid rgb(var(--edge))', borderRadius: 12 };
const getAcademyId = () => localStorage.getItem('academyId') || '';

function AthleteProfile() {
  const { name } = useParams();
  const navigate = useNavigate();
  const academyId = getAcademyId();
  const isGym = isGymAcademy();

  const [timeRange, setTimeRange] = useState('7D');
  const [showBulkModal, setShowBulkModal] = useState(false);
  const [showInjuryModal, setShowInjuryModal] = useState(false);
  const [showMlRisk, setShowMlRisk] = useState(false);
  const [injuryForm, setInjuryForm] = useState({
    body_part: 'Knee',
    injury_type: 'Sprain',
    severity: 'mild',
    date_occurred: new Date().toISOString().split('T')[0],
    notes: '',
    status: 'active',
  });
  const [savingInjury, setSavingInjury] = useState('idle');
  const [allLogs, setAllLogs] = useState(false);
  const [showWeeklyReport, setShowWeeklyReport] = useState(false);

  const [logged, setLogged] = useState(0); // a new session can carry a new rating

  // Each part arrives on its own, so a slow score never holds up the page.
  const here = { academy_id: academyId };
  const who = encodeURIComponent(name);
  const past = useLive(`/wellness/history/${who}`, here, { every: 30000 });
  const sessions = useLive(isGym ? null : `/wellness/training-log/${who}`, here, { every: 60000 });
  const score = useLive(aiPath('insights', name), here, { every: 60000, timeout: 30000 });
  const danger = useLive(aiPath('risks', name), here, { every: 60000, timeout: 30000 });
  const hurt = useLive(`/injuries/${who}`, here, { every: 60000 });
  const came = useLive(`/attendance/${who}`, here);
  const squad = useLive('/athletes', here);

  const { loading } = past;
  const insight = score.data || null;
  const injuryRisk = danger.data || null;
  const injuries = hurt.data || [];
  const attendanceLog = came.data || [];
  // undefined while loading, null when it failed
  const record = squad.data ? squad.data.find(a => sameName(a.name, name)) || null : squad.failed ? null : undefined;

  // Gym sessions share the checkins table with member self check-ins.
  // `logged_by` separates them: trainer rows carry no wellness scores.
  const history = useMemo(() => (past.data?.history || []).filter(c => !c.logged_by).reverse().map((c) => ({
    date: new Date(c.created_at).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' }),
    energy: c.energy,
    sleep: c.sleep,
    soreness: c.soreness,
    mood: c.mood,
    readiness: parseFloat(((c.energy + c.sleep + (10 - c.soreness) + c.mood) / 4).toFixed(1)),
    notes: c.notes || '',
    created_at: c.created_at,
  })), [past.data]);
  const trainingLogs = useMemo(() => (isGym
    ? (past.data?.history || []).filter(c => c.logged_by === 'trainer')
    : sessions.data?.logs || []), [isGym, past.data, sessions.data]);

  const everything = [past, sessions, score, danger, hurt, came, squad];
  const fetchData = async (_quiet, bustCache = false) => {
    if (bustCache) {
      // Best effort: the scores are worked out again instead of read back.
      await api.delete(`/ai/cache/${who}`, { params: here }).catch(() => { });
    }
    everything.forEach(part => part.reload());
  };

  const handleLogInjury = async () => {
    setSavingInjury('busy');
    try {
      await api.post('/injuries', {
        ...injuryForm,
        athlete_name: name,
        academy_id: academyId,
      });
      await success(setSavingInjury);
      setSavingInjury('idle');
      setShowInjuryModal(false);
      setInjuryForm({
        body_part: 'Knee', injury_type: 'Sprain', severity: 'mild',
        date_occurred: new Date().toISOString().split('T')[0],
        notes: '', status: 'active',
      });
      fetchData(true);
    } catch (err) {
      console.error('Injury log failed:', err);
      setSavingInjury('failed');
    }
  };

  const handleUpdateInjuryStatus = async (injuryId, newStatus, notes) => {
    try {
      await api.patch(`/injuries/${injuryId}`, { status: newStatus, notes });
      fetchData(true);
    } catch (err) { console.error('Status update failed:', err); }
  };

  const filteredHistory = (() => {
    const n = timeRange === '7D' ? 7 : timeRange === '14D' ? 14 : timeRange === '30D' ? 30 : 999;
    return history.slice(-n);
  })();

  const singleAthleteList = [{ id: name, name }];

  // Minutes the trainer has logged for this member over the last 7 days.
  const weeklyGymMinutes = isGym
    ? trainingLogs.reduce((sum, l) => {
        const days = (Date.now() - new Date(l.created_at).getTime()) / 86400000;
        return days <= 7 ? sum + (Number(l.session_duration) || 0) : sum;
      }, 0)
    : 0;

  const active = injuries.filter(i => i.status === 'active').length;
  const ready = insight?.metrics?.readiness ?? insight?.score;
  const acwr = injuryRisk?.acwr > 0 ? injuryRisk.acwr : null;
  const load = !acwr ? ['', 'Building baseline — need sessions from earlier weeks']
    : acwr > 1.5 ? ['text-rest', 'High risk'] : acwr > 1.3 ? ['text-easy', 'Caution'] : acwr < 0.8 ? ['text-easy', 'Undertraining'] : ['text-go', 'Optimal'];
  const came_ = attendanceLog.filter(a => a.status === 'present').length;
  const logs = [...history].reverse();

  if (loading || past.failed) return (
    <CoachShell current="athletes">
      <div className="fade-in max-w-[1480px] mx-auto">
        <button type="button" onClick={() => navigate(coachHome())} className="text-soft hover:text-ink t-label font-semibold h-11">← Back</button>
        <h1 className="t-title mb-6">{name}</h1>
        {past.failed ? <DidntLoad what={name} onRetry={() => fetchData()} /> : <LoadingSkeleton type="profile" />}
      </div>
    </CoachShell>
  );

  return (
    <CoachShell current="athletes">
      <TopLoader loading={loading} />
      <div className="page-enter max-w-[1480px] mx-auto space-y-6">

        <header>
          <button type="button" onClick={() => navigate(coachHome())} className="text-soft hover:text-ink t-label font-semibold h-11">← Back</button>
          <div className="flex flex-wrap items-end justify-between gap-6">
            <div>
              <div className="flex flex-wrap items-center gap-4">
                <Title>{name}</Title>
                {insight && <RiskBadge risk={insight.risk} />}
                {active > 0 && <span className="text-rest t-label font-semibold">{active} active {active === 1 ? 'injury' : 'injuries'}</span>}
              </div>
              <p className="text-soft t-label mt-2">{isGym ? 'Member training profile' : 'Athlete performance profile'}, {history.length} entries</p>
            </div>
            <div className="flex flex-wrap gap-2">
              <button type="button" onClick={() => setShowBulkModal(true)} className="btn">{isGym ? '+ Log gym session' : '+ Log session'}</button>
              <button type="button" onClick={() => setShowWeeklyReport(true)} className="btn-line">Weekly report</button>
              <button type="button" onClick={() => setShowInjuryModal(true)} className="btn-line">Injury log</button>
              <button type="button" onClick={() => fetchData(false, true)} className="btn-line">Refresh data</button>
            </div>
          </div>
        </header>

        <Stats items={[
          { label: 'Ready to train', value: ready != null ? `${ready}/100` : '—', tone: readyText(ready) },
          { label: 'Injury risk', value: injuryRisk?.injury_risk_score != null ? `${injuryRisk.injury_risk_score}/100` : '—', tone: levelText(injuryRisk?.risk_level) },
          // ACWR needs dated training loads, which the gym pipeline doesn't
          // produce — show logged volume instead.
          isGym ? { label: 'This week', value: weeklyGymMinutes ? `${weeklyGymMinutes} min` : '—', sub: `${trainingLogs.length} session${trainingLogs.length === 1 ? '' : 's'} logged`, info: 'Total minutes logged for this member in the last 7 days.' }
            : { label: 'ACWR', value: acwr || '—', tone: load[0], sub: load[1], info: 'Acute:Chronic Workload Ratio — compares your last 7 days of training load to your 28-day average to flag injury risk from sudden spikes.' },
          { label: 'Active days', value: new Set(history.map(h => h.date)).size },
        ]} />

        <div className="grid lg:grid-cols-2 gap-6">
          <Panel title="Recovery insight">
            <p className={insight?.insight || insight?.athlete_message ? 't-body' : 'text-soft t-body'}>{insight?.insight || insight?.athlete_message || 'Gathering wellness patterns...'}</p>
          </Panel>
          <Panel title="Injury prediction" aside={injuryRisk && <p className={`t-label font-semibold ${levelText(injuryRisk.risk_level)}`}>{{ red: 'High risk', yellow: 'Caution', green: 'Low risk' }[injuryRisk.risk_level] || injuryRisk.risk_level}, {injuryRisk.injury_risk_score}/100</p>}>
            {injuryRisk ? (
              <>
                <div className="h-2 rounded-full bg-line overflow-hidden"><div className="bar-grow h-full rounded-full" style={{ width: `${injuryRisk.injury_risk_score}%`, background: LEVEL_FILL[injuryRisk.risk_level] || LEVEL_FILL.unknown }} /></div>
                {injuryRisk.verdict && <p className="t-body mt-4">{injuryRisk.verdict}</p>}
                {injuryRisk.deception_flag && <p className="text-easy t-label font-semibold mt-4">Deception warning</p>}
                {injuryRisk.signals?.length > 0 && (
                  <>
                    <h3 className="text-soft t-label font-semibold mt-6">Risk signals</h3>
                    <ul className="divide-y divide-line">{injuryRisk.signals.map((sig, i) => <li key={i} className={`t-label py-2 ${sig.startsWith('Baseline alert') ? 'text-ink' : 'text-soft'}`}>{sig}</li>)}</ul>
                  </>
                )}
              </>
            ) : <p className="text-soft t-body">Analyzing training load...</p>}
          </Panel>
        </div>

        <Performance coach academyId={academyId} name={name} key={`performance-${logged}`} />

        <Panel title="Wellness trends" aside={(
          <div className="flex gap-1 rounded-xl border border-line p-1" role="group" aria-label="How far back">
            {['7D', '14D', '30D', 'All'].map(range => (
              <button key={range} type="button" aria-pressed={timeRange === range} onClick={() => setTimeRange(range)} className={`h-9 px-4 rounded-lg t-label font-semibold ${timeRange === range ? 'bg-accent text-on' : 'text-soft hover:text-ink'}`}>{range}</button>
            ))}
          </div>
        )}>
          {filteredHistory.length === 0 ? <p className="text-soft t-body">No wellness data yet for this range.</p> : (
            <>
              <WhenSeen height={260}>
                <ResponsiveContainer width="100%" height={260}>
                  <AreaChart data={filteredHistory} margin={{ top: 8, right: 24, left: -24, bottom: 0 }}>
                    <CartesianGrid stroke="rgb(var(--line))" vertical={false} />
                    <XAxis dataKey="date" tick={AXIS} axisLine={false} tickLine={false} minTickGap={24} />
                    <YAxis domain={[0, 10]} tick={AXIS} axisLine={false} tickLine={false} />
                    <Tooltip contentStyle={TIP} />
                    <Area type="monotone" dataKey="readiness" stroke="rgb(var(--accent))" strokeWidth={3} fill="rgb(var(--accent))" fillOpacity={0.18} name="Wellness" />
                  </AreaChart>
                </ResponsiveContainer>
              </WhenSeen>
              <div className="grid grid-cols-2 xl:grid-cols-4 gap-6 mt-6 pt-6 border-t border-line">
                {ANSWERS.map(([key, label]) => (
                  <div key={key}>
                    <p className="flex justify-between t-label"><span className="text-soft">{label}</span><span className="font-semibold tabular-nums">{filteredHistory[filteredHistory.length - 1][key]}/10</span></p>
                    <WhenSeen height={96}>
                      <ResponsiveContainer width="100%" height={96}>
                        <LineChart data={filteredHistory} margin={{ top: 12, right: 6, left: 6, bottom: 6 }}>
                          <YAxis domain={[0, 10]} hide /><XAxis dataKey="date" hide />
                          <Tooltip contentStyle={TIP} />
                          <Line type="monotone" dataKey={key} name={label} stroke="rgb(var(--soft))" strokeWidth={2} dot={filteredHistory.length < 2} />
                        </LineChart>
                      </ResponsiveContainer>
                    </WhenSeen>
                  </div>
                ))}
              </div>
            </>
          )}
        </Panel>

        <CoachContacts row={record} name={name} gym={isGym} onRetry={() => fetchData(true)} />

        {insight?.deviations?.hrv && (
          <Stats items={[
            { label: 'Heart rate', value: insight.deviations.heart_rate ? `${insight.deviations.heart_rate.value}` : '—', sub: insight.deviations.heart_rate?.status, info: 'Resting heart rate measured via phone camera PPG. Lower resting HR generally indicates better cardiovascular fitness.' },
            { label: 'HRV', value: `${insight.deviations.hrv.value}`, sub: insight.deviations.hrv.status, info: 'Heart Rate Variability (RMSSD) — measures beat-to-beat variation. Higher HRV means better recovery.' },
          ]} />
        )}

        {insight && (
          <Panel title="Baseline intelligence" aside={<p className={`t-label font-semibold ${insight.baseline_active ? 'text-go' : 'text-soft'}`}>{insight.baseline_active ? 'Active' : 'Building'}</p>}
            note={insight.baseline_active ? `Personal baseline built from ${insight.baseline_days} days of data` : 'Personal baseline requires 14 days of check-in data'}>
            {!insight.baseline_active ? (
              <>
                <div className="flex items-center gap-4">
                  <div className="flex-1 h-2 rounded-full bg-line overflow-hidden"><div className="bar-grow h-full rounded-full bg-soft" style={{ width: `${Math.min(((insight.baseline_days || 0) / 14) * 100, 95)}%` }} /></div>
                  <span className="t-label font-semibold tabular-nums">{insight.baseline_days || 0}/14 days</span>
                </div>
                <p className="text-soft t-label mt-4">Using generic thresholds until baseline is ready. Scores will become more personalized after {Math.max(0, 14 - (insight.baseline_days || 0))} more days.</p>
              </>
            ) : (
              <>
                {insight.deviations && (
                  <dl className="grid grid-cols-2 xl:grid-cols-4 gap-6">
                    {ANSWERS.map(([key, label]) => {
                      const dev = insight.deviations[key];
                      if (!dev) return null;
                      const [, says] = comparedToUsual(key, dev.status);
                      return (
                        <div key={key} className="t-label">
                          <div className="flex justify-between"><dt className="text-soft">{label}</dt><dd className="font-semibold tabular-nums">{dev.value}/10</dd></div>
                          <div className="h-2 rounded-full bg-line mt-2 overflow-hidden"><div className="bar-grow h-full rounded-full bg-soft" style={{ width: `${dev.value * 10}%` }} /></div>
                          <dd className={`mt-2 ${['below', 'low'].includes(dev.status) ? 'text-easy' : 'text-soft'}`}>{says[0].toUpperCase() + says.slice(1)}, average {dev.mean}</dd>
                        </div>
                      );
                    })}
                  </dl>
                )}
                {insight.confidence?.enough_data && (
                  <div className="mt-6 pt-6 border-t border-line">
                    <p className="flex justify-between gap-4 t-label"><span className="text-soft">Data trust</span><span className={`font-semibold ${insight.confidence.score < 70 ? 'text-easy' : ''}`}>{insight.confidence.score}%, {insight.confidence.label}</span></p>
                    <div className="h-2 rounded-full bg-line mt-2 overflow-hidden"><div className="bar-grow h-full rounded-full bg-soft" style={{ width: `${insight.confidence.score}%` }} /></div>
                    <p className="text-soft t-label mt-2">Check-in consistency: {insight.baseline_days}/14 days</p>
                    {insight.confidence.flags?.map((flag, i) => <p key={i} className="text-easy t-label mt-2">{flag}</p>)}
                  </div>
                )}
              </>
            )}
          </Panel>
        )}

        <div className="grid lg:grid-cols-2 gap-6 items-start">
          <Panel title={isGym ? 'Recent gym sessions' : 'Recent training sessions'}>
            {trainingLogs.length === 0 ? <p className="text-soft t-body">No logs on record.</p> : (
              <ul className="divide-y divide-line -my-4">
                {trainingLogs.slice(0, 10).map((log, i) => (
                  <li key={i} className="py-4">
                    <div className="flex items-baseline justify-between gap-4">
                      <p className="t-body font-semibold">{isGym ? log.workout_type || 'Session' : `${log.duration} mins`}</p>
                      <p className="text-soft t-label tabular-nums">{new Date(log.created_at).toLocaleDateString()}</p>
                    </div>
                    <p className="text-soft t-label mt-1">
                      {[`${log.intensity} intensity`, !isGym && `RPE ${log.rpe}/10`, isGym && log.session_duration && `${log.session_duration} mins`, isGym && log.progression && `${log.progression} weight`, isGym && log.muscle_groups?.join(', ')].filter(Boolean).join(', ')}
                      {isGym && log.goal_progress && <span className={`font-semibold ml-2 ${log.goal_progress === 'On Track' ? 'text-go' : log.goal_progress === 'Progressing' ? 'text-ink' : 'text-easy'}`}>{log.goal_progress}</span>}
                    </p>
                    {(isGym ? log.notes : log.coach_notes) && <p className="t-label mt-2">{isGym ? log.notes : log.coach_notes}</p>}
                  </li>
                ))}
              </ul>
            )}
          </Panel>

          <Panel title="Injury history" aside={<button type="button" onClick={() => setShowInjuryModal(true)} className="btn-line">+ Log injury</button>}>
            {injuries.length === 0 ? <p className="text-soft t-body">No injuries logged yet.</p> : (
              <ul className="divide-y divide-line -my-4">
                {injuries.map(inj => (
                  <li key={inj.id} className="py-4 flex flex-wrap items-start justify-between gap-4">
                    <div>
                      <p className="t-body font-semibold">{inj.body_part}, {inj.injury_type.toLowerCase()} <span className={`t-label ml-2 ${{ severe: 'text-rest', moderate: 'text-easy' }[inj.severity] || 'text-go'}`}>{inj.severity}</span></p>
                      <p className="text-soft t-label mt-1">{inj.date_occurred}{inj.notes && `. ${inj.notes}`}</p>
                    </div>
                    <select value={inj.status} aria-label={`How the ${inj.body_part.toLowerCase()} is now`} onChange={e => handleUpdateInjuryStatus(inj.id, e.target.value, inj.notes)} className="field !w-auto">
                      <option value="active">Active</option>
                      <option value="recovering">Recovering</option>
                      <option value="cleared">Cleared</option>
                    </select>
                  </li>
                ))}
              </ul>
            )}
          </Panel>
        </div>

        <Panel title="All wellness logs">
          {logs.length === 0 ? <p className="text-soft t-body">No check-ins recorded yet.</p> : (
            <>
              <table className="w-full text-left -mt-2">
                <thead className="text-soft t-label"><tr className="border-b border-line">{['Date', ...ANSWERS.map(([, l]) => l)].map(h => <th key={h} scope="col" className="font-normal py-2 pr-2">{h}</th>)}<th scope="col" className="font-normal py-2 hidden md:table-cell w-[40%]">Note</th></tr></thead>
                <tbody>
                  {(allLogs ? logs : logs.slice(0, 10)).map((entry, i) => (
                    <React.Fragment key={i}>
                      <tr className={entry.notes ? 'md:border-b border-line' : 'border-b border-line'}>
                        <td className="py-4 pr-2 text-soft t-label whitespace-nowrap">{entry.date}</td>
                        {ANSWERS.map(([key]) => <td key={key} className="py-4 pr-2 t-body font-semibold tabular-nums">{entry[key]}</td>)}
                        <td className="py-4 text-soft t-label hidden md:table-cell">{entry.notes}</td>
                      </tr>
                      {entry.notes && <tr className="md:hidden border-b border-line"><td colSpan={5} className="pb-4 text-soft t-label">{entry.notes}</td></tr>}
                    </React.Fragment>
                  ))}
                </tbody>
              </table>
              {logs.length > 10 && <button type="button" onClick={() => setAllLogs(v => !v)} className="text-soft hover:text-ink t-label font-semibold underline underline-offset-4 h-11 mt-2">{allLogs ? 'Show fewer' : `Show all ${logs.length}`}</button>}
            </>
          )}
        </Panel>

        <Panel title="Attendance" note="Last 30 days" aside={attendanceLog.length > 0 && <p className="t-label font-semibold">{Math.round((came_ / attendanceLog.length) * 100)}% attendance rate</p>}>
          {attendanceLog.length === 0 ? <p className="text-soft t-body">No attendance logged yet.</p> : (
            <ul className="flex flex-wrap gap-2">
              {attendanceLog.map((a, i) => {
                const was = a.status === 'present';
                return (
                  <li key={i} className={`px-4 py-2 rounded-xl border t-label text-center ${was ? 'border-line' : 'border-rest'}`}>
                    <span className={`block font-semibold ${was ? 'text-go' : 'text-rest'}`}>{was ? 'Present' : 'Absent'}</span>
                    <span className="text-soft">{new Date(a.date).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}</span>
                  </li>
                );
              })}
            </ul>
          )}
        </Panel>

        {!isGym && <ParentCode athlete={record} academyId={academyId} />}
        {record && <ResetPassword academyId={academyId} athlete={record} />}

        {/* Experimental ML model — off by default and plain, so it can't be
            mistaken for a validated risk signal like the numbers on top. */}
        {injuryRisk?.ml_risk_score != null && (
          <div>
            <button type="button" aria-expanded={showMlRisk} onClick={() => setShowMlRisk(v => !v)} className="text-soft hover:text-ink t-label font-semibold underline underline-offset-4 h-11">{showMlRisk ? 'Hide' : 'Show'} experimental ML model</button>
            {showMlRisk && (
              <div className="drop-in mt-4 rounded-2xl p-4 sm:p-6 border border-dashed border-edge max-w-xl">
                <p className="text-soft t-label">AI model risk, experimental</p>
                <p className="t-title text-soft mt-2">{injuryRisk.ml_risk_score}/100</p>
                <p className="text-soft t-label mt-4">
                  Probability of injury within 7 days, from a machine-learning model trained on
                  workload patterns (ACWR, monotony, load spikes, wellness). Trained on
                  simulated data only, not yet validated on real outcomes. Not a substitute
                  for the Injury Risk score above.
                </p>
              </div>
            )}
          </div>
        )}
      </div>

      {showInjuryModal && (
        <div className="pop" onClick={() => setShowInjuryModal(false)}>
          <form className="max-w-md p-6 space-y-6" role="dialog" aria-modal="true" aria-label="Log injury" onClick={e => e.stopPropagation()} onSubmit={(e) => { e.preventDefault(); if (savingInjury === 'idle' || savingInjury === 'failed') handleLogInjury(); }}>
            <div className="flex justify-between items-start"><h2 className="t-sub">Log injury</h2><Close onClick={() => setShowInjuryModal(false)} /></div>
            <div className="grid grid-cols-2 gap-4">
              {[['body_part', 'Body part', ['Knee', 'Ankle', 'Shoulder', 'Hamstring', 'Back', 'Groin', 'Wrist', 'Other']], ['injury_type', 'Injury type', ['Sprain', 'Strain', 'Fracture', 'Bruise', 'Overuse', 'Other']]].map(([key, label, options]) => (
                <label key={key} className="text-soft t-label font-semibold">{label}
                  <select value={injuryForm[key]} onChange={e => setInjuryForm(f => ({ ...f, [key]: e.target.value }))} className="field mt-2">{options.map(o => <option key={o} value={o}>{o}</option>)}</select>
                </label>
              ))}
            </div>
            <div role="group" aria-label="Severity">
              <p className="text-soft t-label font-semibold mb-2">Severity</p>
              <div className="grid grid-cols-3 gap-2">
                {[['mild', 'Mild', 'border-go text-go'], ['moderate', 'Moderate', 'border-easy text-easy'], ['severe', 'Severe', 'border-rest text-rest']].map(([key, label, tone]) => (
                  <button key={key} type="button" aria-pressed={injuryForm.severity === key} onClick={() => setInjuryForm(f => ({ ...f, severity: key }))} className={`h-12 rounded-xl border t-label font-semibold ${injuryForm.severity === key ? tone : 'border-edge text-soft hover:border-soft hover:text-ink'}`}>{label}</button>
                ))}
              </div>
            </div>
            <label className="block text-soft t-label font-semibold">Date occurred
              <input type="date" value={injuryForm.date_occurred} onChange={e => setInjuryForm(f => ({ ...f, date_occurred: e.target.value }))} className="field mt-2" style={{ colorScheme: 'dark' }} />
            </label>
            <label className="block text-soft t-label font-semibold">Notes (optional)
              <textarea rows={2} value={injuryForm.notes} onChange={e => setInjuryForm(f => ({ ...f, notes: e.target.value }))} placeholder="Happened during sprint drill..." className="field mt-2 resize-none" />
            </label>
            <Go state={savingInjury} busy="Saving..." done="Logged">Log injury</Go>
          </form>
        </div>
      )}

      {showBulkModal && (isGym ? (
        <GymLogModal
          member={{ name }}
          academyId={academyId}
          onClose={() => setShowBulkModal(false)}
          onSaved={() => fetchData(true, true)}
        />
      ) : (
        <BulkLogModal athletes={singleAthleteList} onClose={() => setShowBulkModal(false)} onSuccess={() => { setLogged(n => n + 1); fetchData(false, true); }} />
      ))}
      {showWeeklyReport && (
        <WeeklyReport athleteName={name} academyId={academyId} onClose={() => setShowWeeklyReport(false)} />
      )}
    </CoachShell>
  );
}

export default AthleteProfile;