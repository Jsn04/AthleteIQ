import React, { useState, useEffect, useMemo } from 'react';
import { whatsappNumber } from '../components/profile/profile';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import Title from '../components/motion/Title';
import api from '../api';
import { useLive, useSquad } from '../data';
import { readyText } from '../components/common/risk';
import Figure from '../components/motion/Figure';
import Stats from '../components/common/Stats';
import Close from '../components/common/Close';
import RiskBadge from '../components/common/RiskBadge';
import DidntLoad from '../components/common/DidntLoad';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import CheckinSignals from '../components/common/CheckinSignals';
import CoachShell from '../components/common/CoachShell';
import CoachPassword, { FirstPasswordNotice, usesFirstPassword } from '../components/squad/CoachPassword';
import TeamPerformance from '../components/performance/TeamPerformance';
import Overview from '../components/squad/Overview';
import { today } from '../components/squad/squad';
import BulkLogModal from './BulkLogModal';
import { Arrow, Go, success } from './landing/Form';
import TopLoader from '../components/common/TopLoader';

const getCoachSport = () => localStorage.getItem('coachSport') || null;
const getAcademyId = () => localStorage.getItem('academyId') || '';
const getAcademyType = () => localStorage.getItem('academyType') || 'sport';
const norm = (str) => (str || '').trim().toLowerCase();

const LiveIndicator = ({ lastUpdated }) => (lastUpdated ? <span className="text-soft t-label tabular-nums">Updated {lastUpdated}</span> : null);

const TONE = { red: 'text-rest', yellow: 'text-easy', green: 'text-go' };

/** One athlete today: who, the score, the four answers, and what is behind them. */
function AthleteCard({ athlete, checkin, insight, injury, level, status, saving, onMark }) {
  const said = insight?.insight && insight.insight !== 'No data yet' ? insight.insight : '';
  const acwr = injury?.metrics?.has_acwr && injury.acwr > 0 ? injury.acwr : null;
  const facts = [
    injury?.injury_risk_score != null && ['Injury risk', injury.injury_risk_score, TONE[injury.risk_level]],
    acwr && ['ACWR', acwr, acwr > 1.5 ? TONE.red : acwr > 1.3 ? TONE.yellow : acwr < 0.8 ? 'text-ink' : TONE.green],
    injury && !acwr && ['ACWR', `${injury.sessions_28d || 0}/12 sessions`],
    insight?.baseline_active ? ['Baseline', `Active (${insight.baseline_days}d)`] : insight?.baseline_days > 0 && ['Baseline', `${insight.baseline_days}/14d`],
    insight?.confidence?.enough_data && ['Trust', `${insight.confidence.score}%`, insight.confidence.score < 70 ? TONE.yellow : ''],
    insight?.deviations?.hrv && ['Heart', `${insight.deviations.heart_rate?.value || '—'} BPM, HRV ${insight.deviations.hrv.value}ms`, TONE.red],
  ].filter(Boolean);
  const mark = (key, label, tone) => (
    <button type="button" aria-pressed={status === key} disabled={saving} onClick={() => onMark(athlete, key)}
      className={`h-11 px-4 rounded-xl border t-label font-semibold ${status === key ? tone : 'border-edge text-soft hover:border-soft hover:text-ink'}`}>{label}</button>
  );
  return (
    <article className="border border-line rounded-2xl p-4 sm:p-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div className="min-w-0">
          <h3 className="t-sub"><Link to={`/athlete/${encodeURIComponent(athlete.name)}`} className="hover:underline underline-offset-4 decoration-2">{athlete.name}</Link></h3>
          <p className="text-soft t-label mt-1">{athlete.sport}{athlete.age ? `, age ${athlete.age}` : ''}</p>
        </div>
        <div className="flex items-center gap-4">
          <RiskBadge risk={level} checkedIn={!!checkin} />
          {insight?.score != null && checkin && <p className="flex items-center gap-2"><span className={`t-title ${readyText(insight.score)}`}><Figure value={insight.score} /></span><span className="text-soft t-label leading-tight">Ready<br />to train</span></p>}
        </div>
      </div>

      {checkin ? (
        <dl className="grid grid-cols-2 sm:grid-cols-4 gap-x-6 gap-y-4 mt-6">
          {[['Energy', checkin.energy], ['Sleep', checkin.sleep], ['Soreness', checkin.soreness], ['Mood', checkin.mood]].map(([label, value]) => (
            <div key={label} className="t-label">
              <div className="flex justify-between"><dt className="text-soft">{label}</dt><dd className="font-semibold tabular-nums">{value}/10</dd></div>
              <div className="h-2 rounded-full bg-line mt-2 overflow-hidden"><div className="bar-grow h-full rounded-full bg-soft" style={{ width: `${value * 10}%` }} /></div>
            </div>
          ))}
        </dl>
      ) : <p className="text-soft t-body mt-4">No check-in today — remind {athlete.name.split(' ')[0]}.</p>}

      {said && <p className="t-body mt-6 max-w-[60ch]">{said}</p>}
      <div className={checkin?.text_analysis ? 'mt-6' : ''}><CheckinSignals analysis={checkin?.text_analysis} /></div>

      <div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-4 mt-6 pt-4 border-t border-line">
        <dl className="flex flex-wrap gap-x-6 gap-y-2 t-label">
          {facts.map(([label, value, tone = '']) => <div key={label} className="flex gap-2"><dt className="text-soft">{label}</dt><dd className={`font-semibold tabular-nums ${tone}`}>{value}</dd></div>)}
          {injury?.deception_flag && <div className="text-easy font-semibold">Deception flagged</div>}
        </dl>
        <div className="flex items-center gap-2" role="group" aria-label={`Attendance for ${athlete.name}`}>
          <span className="text-soft t-label mr-2">{saving ? 'Saving' : 'Attendance'}</span>
          {mark('present', 'Present', 'border-go text-go')}
          {mark('absent', 'Absent', 'border-rest text-rest')}
        </div>
      </div>
    </article>
  );
}

function SportSection({ sport, athletes, insights, injuryRisks, checkins, onNavigate, skipLock = false, attendance = {}, onMarkAttendance, markingAttendance = {} }) {
  const sessionKey = `unlocked_${sport.toLowerCase()}`;
  const [unlocked, setUnlocked] = useState(() => skipLock || sessionStorage.getItem(sessionKey) === 'true');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');

  useEffect(() => { if (skipLock) setUnlocked(true); }, [skipLock]);

  const checkinOf = (name) => checkins.find(c => norm(c.athlete_name) === norm(name));

  // Combined risk: worst of readiness risk + injury risk
  const levelOf = (name) => {
    const both = [insights[name]?.risk || 'unknown', injuryRisks[name]?.risk_level || 'unknown'];
    return ['red', 'yellow', 'green'].find((l) => both.includes(l)) || both[0];
  };
  const count = (level) => athletes.filter(a => levelOf(a.name) === level).length;

  const unlock = (e) => {
    e.preventDefault();
    if (password.trim().toLowerCase() === sport.toLowerCase()) {
      sessionStorage.setItem(sessionKey, 'true');
      setUnlocked(true);
      setError('');
      setPassword('');
    } else setError('Incorrect password');
  };
  const lock = () => {
    sessionStorage.removeItem(sessionKey);
    setUnlocked(false);
    setPassword('');
  };

  return (
    <section aria-label={sport}>
      <div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-4 mb-6">
        <div className="flex flex-wrap items-baseline gap-x-4 gap-y-1">
          <h2 className="t-sub">{sport}</h2>
          <p className="text-soft t-label">{athletes.length} athletes, {athletes.filter(a => checkinOf(a.name)).length} checked in</p>
          {count('red') > 0 && <p className="text-rest t-label font-semibold">{count('red')} high risk</p>}
          {count('yellow') > 0 && <p className="text-easy t-label font-semibold">{count('yellow')} caution</p>}
          {skipLock && <p className="text-go t-label font-semibold">Your sport</p>}
        </div>
        {unlocked && !skipLock && (
          <div className="flex gap-2">
            <button type="button" onClick={lock} className="btn-line">Lock</button>
            <button type="button" onClick={() => onNavigate(`/sport/${encodeURIComponent(sport)}`)} className="btn-line">Full view<Arrow /></button>
          </div>
        )}
      </div>

      {!unlocked ? (
        <form onSubmit={unlock} className="border border-line rounded-2xl p-4 sm:p-6 flex flex-wrap items-end justify-between gap-x-6 gap-y-4">
          <div>
            <h3 className="t-body font-semibold">{sport} is locked</h3>
            <p className="text-soft t-label mt-1">Enter the sport name to unlock</p>
            {error && <p role="alert" className="text-rest t-label font-semibold mt-2">{error}</p>}
          </div>
          <div className="flex gap-2 w-full sm:w-auto">
            <input type="text" value={password} onChange={(e) => { setPassword(e.target.value); setError(''); }} placeholder={`Type "${sport}"`} aria-label={`Type ${sport} to unlock`} aria-invalid={!!error} className="field sm:w-60" />
            <button type="submit" className="btn">Unlock</button>
          </div>
        </form>
      ) : (
        <div className="stagger grid gap-4">
          {athletes.map(athlete => (
            <AthleteCard key={athlete.id} athlete={athlete} checkin={checkinOf(athlete.name)} insight={insights[athlete.name]} injury={injuryRisks[athlete.name]} level={levelOf(athlete.name)}
              status={attendance[norm(athlete.name)]} saving={markingAttendance[norm(athlete.name)]} onMark={onMarkAttendance} />
          ))}
        </div>
      )}
    </section>
  );
}

function Dashboard() {
  const [showBulkModal, setShowBulkModal] = useState(false);
  const [showBroadcast, setShowBroadcast] = useState(false);
  const [showPassword, setShowPassword] = useState(false);
  const [firstPassword, setFirstPassword] = useState(usesFirstPassword);
  const [sentToday, setSentToday] = useState(() => {
    const key = `broadcast_sent_${new Date().toDateString()}`;
    return JSON.parse(localStorage.getItem(key) || '[]');
  });
  const [recoveryData, setRecoveryData] = useState({});
  const [loadingRecovery, setLoadingRecovery] = useState({});
  const [attendance, setAttendance] = useState({});
  const [markingAttendance, setMarkingAttendance] = useState({});
  const [sessionStatus, setSessionStatus] = useState(null);
  const [showSessionSetup, setShowSessionSetup] = useState(false);
  const [sessionStart, setSessionStart] = useState('17:00');
  const [sessionEnd, setSessionEnd] = useState('19:00');
  const [savingTime, setSavingTime] = useState('idle');
  // Pages of one component, so the scores are only loaded once.
  const [params] = useSearchParams();
  const view = ['athletes', 'performance'].includes(params.get('view')) ? params.get('view') : 'dashboard';
  const place = view === 'dashboard' ? 'home' : view;
  useEffect(() => { window.scrollTo(0, 0); }, [view]);
  const navigate = useNavigate();
  const coachSport = getCoachSport();
  const academyId = getAcademyId();
  const isGym = getAcademyType() === 'gym';

  // Each part comes on its own. The squad is on the page as soon as it is
  // known; scores, attendance and reminders fill in behind it.
  const here = isGym ? null : { academy_id: academyId };
  const squad = useLive(here && '/athletes', here, { every: 30000 });
  const today_ = useLive(here && '/wellness', here, { every: 30000 });
  const marks = useLive(here && '/attendance/today', here, { every: 60000 });
  const status = useLive(here && '/wellness/session-status', here, { every: 60000 });
  const athletes = useMemo(() => squad.data || [], [squad.data]);
  const checkins = useMemo(() => today_.data || [], [today_.data]);
  const loading = squad.loading || (!!squad.data && today_.loading);
  const loadError = squad.failed;
  const lastUpdated = squad.at ? new Date(squad.at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : null;
  // A new check-in is a reason to score again.
  const { insights, risks: injuryRisks } = useSquad(academyId, athletes.map(a => a.name), {
    stamp: checkins.map(c => c.id || c.created_at).join(),
  });
  const reloads = [squad.reload, today_.reload, status.reload];
  const fetchData = () => reloads.forEach(r => r());

  useEffect(() => {
    if (isGym) navigate('/gym-dashboard', { replace: true });
  }, [isGym, navigate]);

  useEffect(() => {
    if (!marks.data) return;
    const map = {};
    marks.data.forEach(a => { map[a.athlete_name.toLowerCase().trim()] = a.status; });
    setAttendance(map);
  }, [marks.data]);

  useEffect(() => {
    if (!status.data) return;
    setSessionStatus(status.data);
    // If no session_time configured yet, prompt setup (only once per session)
    if (!status.data.session_time && !sessionStorage.getItem('session_setup_dismissed')) setShowSessionSetup(true);
  }, [status.data]);

  const visibleAthletes = coachSport
    ? athletes.filter(a => norm(a.sport) === norm(coachSport))
    : athletes;

  const checkedInToday = visibleAthletes.filter(a =>
    checkins.find(c => norm(c.athlete_name) === norm(a.name))
  ).length;
  const getCombinedRiskTop = (name) => {
    const rr = insights[name]?.risk || 'unknown';
    const ir = injuryRisks[name]?.risk_level || 'unknown';
    if (rr === 'red' || ir === 'red') return 'red';
    if (rr === 'yellow' || ir === 'yellow') return 'yellow';
    if (rr === 'green' || ir === 'green') return 'green';
    return rr;
  };
  const highRiskCount = visibleAthletes.filter(a => getCombinedRiskTop(a.name) === 'red').length;
  const cautionCount = visibleAthletes.filter(a => getCombinedRiskTop(a.name) === 'yellow').length;

  const sportGroups = visibleAthletes.reduce((groups, athlete) => {
    const sport = athlete.sport || 'General';
    if (!groups[sport]) groups[sport] = [];
    groups[sport].push(athlete);
    return groups;
  }, {});


  const buildMessage = (athlete) => {
    const insight = insights[athlete.name];
    const aiText = insight?.insight || insight?.athlete_message;
    const firstName = athlete.name.split(' ')[0];
    const academyName = localStorage.getItem('academyName') || 'Academy';

    let msg = `👋 Hello from *${academyName}*\n\n`;
    msg += `Here's a quick update on *${athlete.name}* from today's session:\n\n`;
    if (aiText && aiText !== 'No data yet') {
      msg += `📊 *Performance Note:*\n${aiText}\n\n`;
    }
    msg += `✅ ${firstName} has been monitored today using AthleteIQ — our performance tracking system.\n\n`;
    msg += `If you have any questions about ${firstName}'s training, feel free to reach out directly.\n\n`;
    msg += `— Coach, ${academyName}`;
    return msg;
  };

  const handleBroadcastSend = (athlete) => {
    if (!athlete.parent_phone) return;
    const msg = buildMessage(athlete);
    const url = `https://wa.me/${whatsappNumber(athlete.parent_phone)}?text=${encodeURIComponent(msg)}`;
    window.open(url, '_blank');
    const key = `broadcast_sent_${new Date().toDateString()}`;
    const updated = [...sentToday, athlete.name];
    setSentToday(updated);
    localStorage.setItem(key, JSON.stringify(updated));
  };

  const handleSendRecovery = async (athlete) => {
    if (!athlete.parent_phone) return;
    const recoveryKey = `recovery_sent_${athlete.name}_${new Date().toDateString()}`;
    if (localStorage.getItem(recoveryKey)) {
      alert(`Recovery message already sent to ${athlete.name.split(' ')[0]}'s parent today.`);
      return;
    }
    setLoadingRecovery(prev => ({ ...prev, [athlete.name]: true }));
    try {
      const res = await api.get(
        `/ai/parent-recovery/${encodeURIComponent(athlete.name)}`,
        { params: { academy_id: academyId } }
      );
      const data = res.data;
      setRecoveryData(prev => ({ ...prev, [athlete.name]: data }));

      let msg = `🚨 *Recovery Alert — ${athlete.name}*\n`;
      msg += `${localStorage.getItem('academyName') || 'Academy'}\n\n`;
      if (data.coach_message) msg += `*Coach's Note:*\n${data.coach_message}\n\n`;
      if (data.exercises?.length > 0) {
        msg += `*Home Recovery Exercises:*\n`;
        data.exercises.forEach((ex, i) => {
          msg += `${i + 1}. *${ex.name}* (${ex.duration})\n`;
          if (ex.how) msg += `   ${ex.how}\n`;
        });
      }
      msg += `\n🔗 View detailed stats: ${window.location.origin}/login\n`;
      msg += `— AthleteIQ`;

      const url = `https://wa.me/${whatsappNumber(athlete.parent_phone)}?text=${encodeURIComponent(msg)}`;
      window.open(url, '_blank');
      localStorage.setItem(recoveryKey, 'true');
    } catch (err) {
      console.error('Recovery fetch failed:', err);
    } finally {
      setLoadingRecovery(prev => ({ ...prev, [athlete.name]: false }));
    }
  };

  const handleMarkAttendance = async (athlete, status) => {
    const key = athlete.name.toLowerCase().trim();
    setMarkingAttendance(prev => ({ ...prev, [key]: true }));
    try {
      await api.post(`/attendance`, {
        academy_id: academyId,
        athlete_name: athlete.name,
        status: status,
        date: new Date().toISOString().split('T')[0],
      });
      setAttendance(prev => ({ ...prev, [key]: status }));
    } catch (err) {
      console.error('Attendance mark failed:', err);
    } finally {
      setMarkingAttendance(prev => ({ ...prev, [key]: false }));
    }
  };

  const startLogging = () => {
    if (!visibleAthletes.some(a => attendance[norm(a.name)] === 'present')) {
      alert('Mark at least one athlete as Present before logging a session.');
      return;
    }
    setShowBulkModal(true);
  };

  const closeSetup = () => { setShowSessionSetup(false); sessionStorage.setItem('session_setup_dismissed', 'true'); };

  const handleSaveSessionTime = async () => {
    setSavingTime('busy');
    try {
      await api.post(`/wellness/session-time`, {
        start: sessionStart,
        end: sessionEnd,
      }, { params: { academy_id: academyId } });
      await success(setSavingTime);
      setShowSessionSetup(false);
      setSessionStatus(prev => ({
        ...prev,
        session_time: { start: sessionStart, end: sessionEnd },
      }));
    } catch (err) {
      console.error('Failed to save session time:', err);
      setSavingTime('failed');
    }
  };

  if (loading) return (
    <CoachShell current={place} onPassword={() => setShowPassword(true)}>
        <TopLoader loading />
        <div className="fade-in max-w-[1480px] mx-auto"><LoadingSkeleton type="dashboard" /></div>
    </CoachShell>
  );

  const attention = visibleAthletes.filter(a => today(a, checkins, insights[a.name], injuryRisks[a.name]).look).length;

  return (
    <CoachShell current={place} attention={attention} onPassword={() => setShowPassword(true)}>
      <TopLoader loading={loading} />
      <div className="page-enter max-w-[1480px] mx-auto" key={view}>

        <header className="flex flex-wrap items-end justify-between gap-6 mb-6">
          <div>
            <div className="flex items-baseline gap-4 flex-wrap">
              <Title>{view === 'athletes' ? 'Athletes' : view === 'performance' ? 'Performance' : 'Today'}</Title>
              <LiveIndicator lastUpdated={lastUpdated} />
              {coachSport && <span className="text-soft t-label font-semibold">{coachSport} coach</span>}
            </div>
            <p className="text-soft t-label mt-2">
              {new Date().toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' })}, {localStorage.getItem('academyName') || 'Academy'}
            </p>
          </div>
          <div className="flex gap-2 flex-wrap">
            <button type="button" onClick={() => setShowBroadcast(true)} className="btn-line">Broadcast</button>
            <button type="button" onClick={startLogging} disabled={visibleAthletes.length === 0} className="btn">+ Log session</button>
          </div>
        </header>

        {view === 'athletes' && <Stats className="mb-12" items={[
          { label: coachSport ? `${coachSport} athletes` : 'Total athletes', value: visibleAthletes.length },
          { label: 'Active today', value: checkedInToday },
          { label: 'High risk', value: highRiskCount, tone: highRiskCount ? 'text-rest' : '' },
          { label: 'Caution', value: cautionCount, tone: cautionCount ? 'text-easy' : '' },
          { label: 'Absent today', value: Object.values(attendance).filter(s => s === 'absent').length },
        ]} />}

        {firstPassword && <FirstPasswordNotice onChange={() => setShowPassword(true)} />}

        {sessionStatus && sessionStatus.reminder_level !== 'none' && !sessionStatus.logged_today && (
          <div className={`rounded-2xl p-4 sm:px-6 mb-6 border flex items-center justify-between gap-4 flex-wrap ${sessionStatus.reminder_level === 'urgent' ? 'border-rest' : 'border-easy'}`}>
            <div>
              <p className={`t-body font-semibold ${sessionStatus.reminder_level === 'urgent' ? 'text-rest' : 'text-easy'}`}>
                {sessionStatus.reminder_level === 'urgent' ? "Today's session not logged" : "Log today's session"}
              </p>
              <p className="text-soft t-label mt-1">
                Session was {sessionStatus.session_time?.start}–{sessionStatus.session_time?.end}
                {sessionStatus.sessions_not_logged > 0 && `. ${sessionStatus.sessions_not_logged} session${sessionStatus.sessions_not_logged > 1 ? 's' : ''} not logged this week`}
              </p>
            </div>
            <button type="button" onClick={startLogging} className="btn-line">Log session now</button>
          </div>
        )}

        {/* ── Athletes ── */}
        {visibleAthletes.length === 0 ? (
          loadError ? <DidntLoad what="The squad" onRetry={fetchData} /> : (
            <div className="border border-line rounded-2xl p-6 md:p-12">
              <h2 className="t-sub">{coachSport ? `No ${coachSport} athletes found` : 'No athletes found'}</h2>
              <p className="text-soft t-body mt-4">{coachSport ? `No athletes assigned to ${coachSport} yet. Ask an admin to add them.` : 'Get started by adding your athlete profiles.'}</p>
              {!coachSport && <Link to="/athletes" className="btn mt-6">Add athletes</Link>}
            </div>
          )
        ) : view === 'performance' ? (
          <TeamPerformance academyId={academyId} sport={coachSport} />
        ) : view === 'dashboard' ? (
          <Overview athletes={visibleAthletes} checkins={checkins} insights={insights} risks={injuryRisks} attendance={attendance} />
        ) : (
          <div className="space-y-12">
            {Object.entries(sportGroups).map(([sport, sportAthletes]) => (
              <SportSection
                key={sport}
                sport={sport}
                athletes={sportAthletes}
                insights={insights}
                injuryRisks={injuryRisks}
                checkins={checkins}
                onNavigate={navigate}
                skipLock={!!coachSport}
                attendance={attendance}
                onMarkAttendance={handleMarkAttendance}
                markingAttendance={markingAttendance}
              />
            ))}
          </div>
        )}
      </div>

      {showBulkModal && (
        <BulkLogModal
          athletes={visibleAthletes.filter(a => attendance[a.name.toLowerCase().trim()] === 'present')}
          onClose={() => setShowBulkModal(false)}
          onSuccess={fetchData}
        />
      )}

      {showPassword && (
        <CoachPassword academyId={localStorage.getItem('academyId') || ''} onClose={() => setShowPassword(false)} onChanged={() => setFirstPassword(false)}
          sports={[...new Set(athletes.map((a) => (a.sport || '').trim()).filter(Boolean))].sort()} />
      )}

      {showBroadcast && (
        <div className="pop" onClick={() => setShowBroadcast(false)}>
          <div className="max-w-xl max-h-[85vh] flex flex-col" role="dialog" aria-modal="true" aria-label="Parent broadcast" onClick={e => e.stopPropagation()}>
            <div className="flex justify-between items-start gap-4 p-6 border-b border-line shrink-0">
              <div><h2 className="t-sub">Parent broadcast</h2><p className="text-soft t-label mt-2">{checkedInToday} athletes checked in today</p></div>
              <Close onClick={() => setShowBroadcast(false)} />
            </div>
            <ul className="overflow-y-auto flex-1 px-6 divide-y divide-line">
              {visibleAthletes.map(athlete => {
                const checkedIn = !!checkins.find(c => norm(c.athlete_name) === norm(athlete.name));
                const insight = insights[athlete.name];
                const risk = getCombinedRiskTop(athlete.name);
                const says = insight?.insight || insight?.athlete_message;
                return (
                  <li key={athlete.id} className="flex items-center justify-between gap-4 py-4">
                    <div className="min-w-0">
                      <p className="t-body font-semibold truncate">{athlete.name}</p>
                      <p className={`t-label mt-1 ${checkedIn ? TONE[risk] || 'text-soft' : 'text-soft'}`}>{!checkedIn ? 'No check-in today' : says ? says.length > 50 ? `${says.slice(0, 50).trim()}...` : says : 'No insight yet today'}</p>
                    </div>
                    {sentToday.includes(athlete.name) ? <span className="text-go t-label font-semibold shrink-0">Sent</span>
                      : !athlete.parent_phone ? <span className="text-soft t-label shrink-0">No phone</span>
                        : !checkedIn ? <span className="text-soft t-label shrink-0">Skipped</span> : (
                          <div className="flex flex-col gap-2 shrink-0">
                            <button type="button" onClick={() => handleBroadcastSend(athlete)} className="btn">{risk === 'red' ? 'Send update' : 'Send'}<Arrow /></button>
                            {risk === 'red' && <button type="button" onClick={() => handleSendRecovery(athlete)} disabled={loadingRecovery[athlete.name]} className="btn-line">{loadingRecovery[athlete.name] ? 'Loading' : 'Send recovery'}</button>}
                          </div>
                        )}
                  </li>
                );
              })}
            </ul>
            <p className="text-soft t-label px-6 py-4 border-t border-line shrink-0">Only athletes who checked in today are included. Sent status resets daily.</p>
          </div>
        </div>
      )}
      {showSessionSetup && (
        <div className="pop" onClick={closeSetup}>
          <form className="max-w-md p-6" role="dialog" aria-modal="true" aria-label="Set session timing" onClick={e => e.stopPropagation()} onSubmit={(e) => { e.preventDefault(); if (savingTime !== 'busy') handleSaveSessionTime(); }}>
            <h2 className="t-sub">Set session timing</h2>
            <p className="text-soft t-label mt-2 mb-6">We'll remind you to log sessions if you forget. You can change this anytime.</p>
            <div className="grid grid-cols-2 gap-4 mb-6">
              <label className="text-soft t-label font-semibold">Start time<input type="time" value={sessionStart} onChange={e => setSessionStart(e.target.value)} className="field mt-2" style={{ colorScheme: 'dark' }} /></label>
              <label className="text-soft t-label font-semibold">End time<input type="time" value={sessionEnd} onChange={e => setSessionEnd(e.target.value)} className="field mt-2" style={{ colorScheme: 'dark' }} /></label>
            </div>
            <Go state={savingTime} busy="Saving..." done="Saved">Save session time</Go>
            <button type="button" onClick={closeSetup} className="w-full text-soft hover:text-ink t-label font-semibold mt-4 h-11">Skip for now</button>
          </form>
        </div>
      )}
    </CoachShell>
  );
}

export default Dashboard;