import React, { useState, useEffect, useCallback, useRef } from 'react';
import WhenSeen from '../components/motion/WhenSeen';
import { useParams, useNavigate } from 'react-router-dom';
import Title from '../components/motion/Title';
import { coachHome, isGymAcademy } from '../homeRoutes';
import { GymLogModal } from './GymTrainerDashboard';
import axios from 'axios';
import API_BASE_URL from '../config';
import { levelText, readyText } from '../components/common/risk';
import StatCard from '../components/common/StatCard';
import RiskBadge from '../components/common/RiskBadge';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import BulkLogModal from './BulkLogModal';
import WeeklyReport from './WeeklyReport';
import CoachContacts from '../components/profile/CoachContacts';
import Performance from '../components/performance/Performance';
import ResetPassword from '../components/profile/ResetPassword';
import { sameName } from '../components/profile/profile';
import TopLoader from '../components/common/TopLoader';
import {
  LineChart, Line, AreaChart, Area, XAxis, YAxis, CartesianGrid,
  Tooltip, Legend, ResponsiveContainer,
} from 'recharts';

const getAcademyId = () => localStorage.getItem('academyId') || '';

function AthleteProfile() {
  const { name } = useParams();
  const navigate = useNavigate();
  const academyId = getAcademyId();
  const isGym = isGymAcademy();

  const [history, setHistory] = useState([]);
  const [trainingLogs, setTrainingLogs] = useState([]);
  const [insight, setInsight] = useState(null);
  const [injuryRisk, setInjuryRisk] = useState(null);
  const [loading, setLoading] = useState(true);
  const [timeRange, setTimeRange] = useState('7D');
  const [error, setError] = useState(null);
  const [showBulkModal, setShowBulkModal] = useState(false);
  const [injuries, setInjuries] = useState([]);
  const [attendanceLog, setAttendanceLog] = useState([]);
  const [record, setRecord] = useState(undefined); // undefined while loading, null when it failed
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
  const [savingInjury, setSavingInjury] = useState(false);
  const [showWeeklyReport, setShowWeeklyReport] = useState(false);

  const prevCheckinsRef = useRef(null);
  const retryTimerRef = useRef(null);
  const [fetchTick, setFetchTick] = useState(0);
  const [partialLoad, setPartialLoad] = useState(false);
  const [logged, setLogged] = useState(0); // a new session can carry a new rating

  const fetchData = useCallback(async (isSilent = false, bustCache = false) => {
    if (!isSilent) setLoading(true);
    setError(null);
    try {
      // Clear backend cache first when explicitly requested
      if (bustCache) {
        try {
          await axios.delete(
            `${API_BASE_URL}/ai/cache/${encodeURIComponent(name)}`,
            { params: { academy_id: academyId } }
          );
        } catch { /* ignore — cache clear is best-effort */ }
      }
      const params = { academy_id: academyId };
      const [historyRes, logsRes, insightRes, injuryRes] = await Promise.allSettled([
        axios.get(`${API_BASE_URL}/wellness/history/${encodeURIComponent(name)}`, { params }),
        axios.get(`${API_BASE_URL}/wellness/training-log/${encodeURIComponent(name)}`, { params }),
        axios.get(`${API_BASE_URL}/ai/insights/${encodeURIComponent(name)}`, { params }),
        axios.get(`${API_BASE_URL}/ai/injury-risk/${encodeURIComponent(name)}`, { params }),
      ]);

      if (historyRes.status === 'fulfilled') {
        const allRows = historyRes.value.data.history || [];
        // Gym sessions share the checkins table with member self check-ins.
        // `logged_by` separates them: trainer rows carry no wellness scores.
        const rawHistory = allRows.filter(c => !c.logged_by);
        if (isGym) setTrainingLogs(allRows.filter(c => c.logged_by === 'trainer'));
        const chronological = [...rawHistory].reverse();
        const formatted = chronological.map((c) => ({
          date: new Date(c.created_at).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' }),
          energy: c.energy,
          sleep: c.sleep,
          soreness: c.soreness,
          mood: c.mood,
          readiness: parseFloat(((c.energy + c.sleep + (10 - c.soreness) + c.mood) / 4).toFixed(1)),
          notes: c.notes || '',
          created_at: c.created_at,
        }));
        setHistory(formatted);
        prevCheckinsRef.current = JSON.stringify(rawHistory);
      }
      if (!isGym && logsRes.status === 'fulfilled') setTrainingLogs([...logsRes.value.data.logs || []].reverse());
      if (insightRes.status === 'fulfilled') setInsight(insightRes.value.data);
      if (injuryRes.status === 'fulfilled') setInjuryRisk(injuryRes.value.data);

      // Flag a partial load if any of the AI panels came back rejected. A follow-up
      // effect schedules a fast retry so readiness + injury risk don't stay blank
      // while waiting for a 429 or stale Supabase connection to clear.
      setPartialLoad(
        insightRes.status !== 'fulfilled' ||
        injuryRes.status !== 'fulfilled'
      );
      setFetchTick(t => t + 1);

      try {
        const injuriesRes = await axios.get(
          `${API_BASE_URL}/injuries/${encodeURIComponent(name)}`,
          { params: { academy_id: academyId } }
        );
        setInjuries(injuriesRes.data || []);
      } catch { setInjuries([]); }

      try {
        const attRes = await axios.get(
          `${API_BASE_URL}/attendance/${encodeURIComponent(name)}`,
          { params: { academy_id: academyId } }
        );
        setAttendanceLog(attRes.data || []);
      } catch { setAttendanceLog([]); }

      try {
        const squad = await axios.get(`${API_BASE_URL}/athletes`, { params: { academy_id: academyId } });
        const mine = (squad.data || []).find(a => sameName(a.name, name));
        setRecord(was => mine || was || null);
      } catch { setRecord(was => was || null); }

    } catch (err) {
      console.error('Error fetching athlete details:', err);
      setError('Failed to load athlete data. Please refresh.');
    } finally {
      setLoading(false);
    }
  }, [name, academyId, isGym]);

  const handleLogInjury = async () => {
    setSavingInjury(true);
    try {
      await axios.post(`${API_BASE_URL}/injuries/`, {
        ...injuryForm,
        athlete_name: name,
        academy_id: academyId,
      });
      setShowInjuryModal(false);
      setInjuryForm({
        body_part: 'Knee', injury_type: 'Sprain', severity: 'mild',
        date_occurred: new Date().toISOString().split('T')[0],
        notes: '', status: 'active',
      });
      fetchData(true);
    } catch (err) {
      console.error('Injury log failed:', err);
    } finally { setSavingInjury(false); }
  };

  const handleUpdateInjuryStatus = async (injuryId, newStatus, notes) => {
    try {
      await axios.patch(`${API_BASE_URL}/injuries/${injuryId}`, { status: newStatus, notes });
      fetchData(true);
    } catch (err) { console.error('Status update failed:', err); }
  };

  useEffect(() => {
    fetchData();
    const interval = setInterval(() => fetchData(true), 30000);
    return () => clearInterval(interval);
  }, [fetchData]);

  // Fast retry when an AI panel fails on first open (Groq 429, stale Supabase
  // connection, cold start). Without this the coach sees a blank readiness /
  // recovery card and has to manually refresh 3-4 times. Capped at 5 attempts
  // (~15s) so a broken backend doesn't turn into a request storm — after that
  // the normal 30s polling interval takes over.
  useEffect(() => {
    if (!partialLoad) return;
    if (insight && injuryRisk) return;
    if (fetchTick > 5) return;
    if (retryTimerRef.current) clearTimeout(retryTimerRef.current);
    retryTimerRef.current = setTimeout(() => fetchData(true), 3000);
    return () => {
      if (retryTimerRef.current) clearTimeout(retryTimerRef.current);
    };
  }, [partialLoad, fetchTick, insight, injuryRisk, fetchData]);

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

  if (loading && history.length === 0) return (
    <div className="min-h-screen bg-gray-900 p-4 md:p-8">
      <div className="fade-in max-w-6xl mx-auto">
        <LoadingSkeleton type="profile" />
      </div>
    </div>
  );

  if (error) return (
    <div className="min-h-screen bg-gray-950 p-6 flex items-center justify-center">
      <div className="text-center">
        <p className="text-rose-400 font-bold mb-4">{error}</p>
        <button onClick={() => fetchData(false)} className="bg-blue-600 text-white px-6 py-3 rounded-xl font-bold text-sm">Retry</button>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-900 text-white p-4 md:p-8">
      <TopLoader loading={loading} />
      <div className="page-enter max-w-6xl mx-auto">

        {/* Header */}
        <div className="flex justify-between items-center mb-8 flex-wrap gap-4">
          <div className="flex items-center gap-6">
            <button onClick={() => navigate(coachHome())}
              className="text-gray-500 hover:text-white transition group flex items-center gap-2">
              <span className="text-xl group-hover:-translate-x-1 transition-transform">←</span>
              <span className="font-bold text-sm uppercase">Back</span>
            </button>
            <div>
              <Title className="text-3xl md:text-5xl font-black tracking-tight">{name}</Title>
              <p className="text-gray-500 font-bold uppercase text-[10px] md:text-xs mt-1">
                {isGym ? 'Member Training Profile' : 'Athlete Performance Profile'} · {history.length} Entries
              </p>
            </div>
          </div>
          <div className="flex items-center gap-3 flex-wrap">
            {insight && <RiskBadge risk={insight.risk} />}
            {injuries.filter(i => i.status === 'active').length > 0 && (
              <span className="bg-rose-500/10 border border-rose-500/30 text-rose-400 text-xs font-black px-3 py-1 rounded-full">
                🩹 {injuries.filter(i => i.status === 'active').length} Active {injuries.filter(i => i.status === 'active').length === 1 ? 'Injury' : 'Injuries'}
              </span>
            )}
            <button onClick={() => setShowWeeklyReport(true)}
              className="bg-indigo-600 hover:bg-indigo-500 text-white px-4 py-2 rounded-xl text-xs font-bold transition">
              📊 Weekly Report
            </button>
            <button onClick={() => setShowInjuryModal(true)}
              className="bg-rose-600 hover:bg-rose-500 text-white px-4 py-2 rounded-xl text-xs font-bold transition">
              🩹 Injury Log
            </button>
            <button onClick={() => setShowBulkModal(true)}
              className="bg-emerald-600 hover:bg-emerald-500 text-white px-4 py-2 rounded-xl text-xs font-bold transition">
              {isGym ? '+ Log Gym Session' : '+ Log Session'}
            </button>
            <button onClick={() => fetchData(false, true)}
              className="bg-gray-800 hover:bg-gray-700 text-white px-4 py-2 rounded-xl text-xs font-bold transition">
              Refresh Data
            </button>
          </div>
        </div>

        {/* Stat Cards — Readiness and Injury Risk show /100 */}
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
          <StatCard
            label="Ready to train"
            value={
              (insight?.metrics?.readiness ?? insight?.score) != null
                ? `${insight?.metrics?.readiness ?? insight?.score}/100`
                : '—'
            }
            color={readyText(insight?.metrics?.readiness ?? insight?.score)}
          />
          <StatCard
            label="Injury Risk"
            value={injuryRisk?.injury_risk_score != null ? `${injuryRisk.injury_risk_score}/100` : '—'}
            color={levelText(injuryRisk?.risk_level)}
          />
          {isGym ? (
            // ACWR needs dated training loads, which the gym pipeline doesn't
            // produce — show logged volume instead.
            <StatCard
              label="This Week"
              value={weeklyGymMinutes ? `${weeklyGymMinutes} min` : '—'}
              color="text-blue-400"
              sub={`${trainingLogs.length} session${trainingLogs.length === 1 ? '' : 's'} logged`}
              info="Total minutes logged for this member in the last 7 days."
            />
          ) : (
          <StatCard
            label="ACWR"
            value={injuryRisk?.acwr && injuryRisk.acwr > 0 ? injuryRisk.acwr : '—'}
            color={
              !injuryRisk?.acwr || injuryRisk.acwr === 0 ? 'text-blue-400'
              : injuryRisk.acwr > 1.5 ? 'text-rose-400'
              : injuryRisk.acwr > 1.3 ? 'text-amber-400'
              : injuryRisk.acwr < 0.8 ? 'text-amber-400'
              : 'text-emerald-400'
            }
            subtitle={
              !injuryRisk?.acwr || injuryRisk.acwr === 0 ? 'Building baseline — need sessions from earlier weeks'
              : injuryRisk.acwr > 1.5 ? 'High risk'
              : injuryRisk.acwr > 1.3 ? 'Caution'
              : injuryRisk.acwr < 0.8 ? 'Undertraining'
              : 'Optimal'
            }
            info="Acute:Chronic Workload Ratio — compares your last 7 days of training load to your 28-day average to flag injury risk from sudden spikes."
          />
          )}
          <StatCard label="Active Days" value={new Set(history.map(h => h.date)).size} color="text-white" />
        </div>

        <Performance coach academyId={academyId} name={name} className="mb-6" key={`performance-${logged}`} />

        <CoachContacts row={record} name={name} gym={isGym} onRetry={() => fetchData(true)} />

        {/* Experimental ML model — off by default, grey/monochrome so it can't
            be mistaken for a validated risk signal like the cards above. */}
        {injuryRisk?.ml_risk_score != null && (
          <div className="mb-8">
            <button
              onClick={() => setShowMlRisk(v => !v)}
              className="text-gray-500 hover:text-gray-300 text-xs font-bold flex items-center gap-1.5 transition"
            >
              <span className={`transition-transform ${showMlRisk ? 'rotate-90' : ''}`}>›</span>
              {showMlRisk ? 'Hide' : 'Show'} experimental ML model
            </button>
            {showMlRisk && (
              <div className="drop-in mt-3 bg-gray-800/50 rounded-2xl p-5 border border-dashed border-gray-700 max-w-sm">
                <div className="flex items-center justify-between mb-1">
                  <p className="text-gray-500 text-[10px] uppercase tracking-widest font-black">AI Model Risk</p>
                  <span className="text-gray-500 text-[9px] font-bold uppercase border border-gray-600 rounded px-1.5 py-0.5">Experimental</span>
                </div>
                <p className="text-3xl font-black text-gray-300">{injuryRisk.ml_risk_score}/100</p>
                <p className="text-gray-500 text-xs leading-relaxed mt-2">
                  Probability of injury within 7 days, from a machine-learning model trained on
                  workload patterns (ACWR, monotony, load spikes, wellness). Trained on
                  simulated data only, not yet validated on real outcomes. Not a substitute
                  for the Injury Risk score above.
                </p>
              </div>
            )}
          </div>
        )}

        {/* Vitals Cards — only show when vitals data exists */}
        {insight?.deviations?.hrv && (
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
            <StatCard
              label="Heart Rate"
              value={insight.deviations.heart_rate ? `${insight.deviations.heart_rate.value}` : '—'}
              sub={insight.deviations.heart_rate?.status?.toUpperCase()}
              color="text-rose-400"
              info="Resting heart rate measured via phone camera PPG. Lower resting HR generally indicates better cardiovascular fitness."
            />
            <StatCard
              label="HRV"
              value={`${insight.deviations.hrv.value}`}
              sub={insight.deviations.hrv.status?.toUpperCase()}
              color="text-indigo-400"
              info="Heart Rate Variability (RMSSD) — measures beat-to-beat variation. Higher HRV means better recovery."
            />
          </div>
        )}

        {/* Baseline Intelligence Card */}
        {insight && (
          <div className="bg-gray-800 rounded-2xl p-6 border border-gray-700 mb-8">
            <div className="flex items-center justify-between mb-4">
              <div className="flex items-center gap-3">
                <h2 className="text-sm font-black uppercase tracking-tight text-white">Baseline Intelligence</h2>
                {insight.baseline_active ? (
                  <span className="text-[10px] font-bold text-emerald-400 bg-emerald-500/10 border border-emerald-500/20 px-2.5 py-1 rounded-lg">
                    Active
                  </span>
                ) : (
                  <span className="text-[10px] font-bold text-gray-400 bg-gray-700/50 border border-gray-600 px-2.5 py-1 rounded-lg">
                    Building
                  </span>
                )}
              </div>
            </div>

            {!insight.baseline_active ? (
              /* Baseline still building — show progress bar */
              <div>
                <p className="text-gray-400 text-sm mb-3">
                  Personal baseline requires 14 days of check-in data
                </p>
                <div className="flex items-center gap-3">
                  <div className="flex-1 h-2 bg-gray-700 rounded-full overflow-hidden">
                    <div className="bar-grow h-full bg-indigo-500 rounded-full transition-all duration-700"
                      style={{ width: `${Math.min(((insight.baseline_days || 0) / 14) * 100, 95)}%` }} />
                  </div>
                  <span className="text-gray-400 text-xs font-bold">{insight.baseline_days || 0}/14 days</span>
                </div>
                <p className="text-gray-600 text-[10px] mt-2">
                  Using generic thresholds until baseline is ready. Scores will become more personalized after {Math.max(0, 14 - (insight.baseline_days || 0))} more days.
                </p>
              </div>
            ) : (
              /* Baseline active — show deviation bars + confidence */
              <div>
                <p className="text-gray-400 text-xs mb-4">
                  Personal baseline built from {insight.baseline_days} days of data
                </p>

                {/* Deviation bars */}
                {insight.deviations && Object.keys(insight.deviations).length > 0 && (
                  <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 mb-5">
                    {[
                      { key: 'energy', label: 'Energy', color: 'blue' },
                      { key: 'sleep', label: 'Sleep', color: 'indigo' },
                      { key: 'soreness', label: 'Soreness', color: 'rose' },
                      { key: 'mood', label: 'Mood', color: 'amber' },
                    ].map(({ key, label, color }) => {
                      const dev = insight.deviations[key];
                      if (!dev) return null;
                      const statusColor = dev.status === 'below' || dev.status === 'low'
                        ? 'text-amber-400'
                        : dev.status === 'above'
                          ? 'text-blue-400'
                          : 'text-emerald-400';
                      const statusIcon = dev.status === 'below'
                        ? '↓'
                        : dev.status === 'low'
                          ? '↘'
                          : dev.status === 'above'
                            ? '↑'
                            : '↔';
                      const statusLabel = dev.status === 'normal'
                        ? 'normal'
                        : dev.status === 'below'
                          ? 'below normal'
                          : dev.status === 'low'
                            ? 'slightly low'
                            : 'above normal';
                      return (
                        <div key={key} className="bg-gray-900/50 rounded-xl p-3 border border-gray-700/50">
                          <div className="flex justify-between items-center mb-1.5">
                            <span className="text-[10px] text-gray-500 font-bold uppercase">{label}</span>
                            <span className={`text-xs font-black ${statusColor}`}>{dev.value}/10</span>
                          </div>
                          <div className="w-full bg-gray-700/50 rounded-full h-1.5 overflow-hidden">
                            <div className={`bar-grow h-full rounded-full transition-all duration-700 bg-${color}-500`}
                              style={{ width: `${dev.value * 10}%` }} />
                          </div>
                          <div className="flex items-center gap-1 mt-1.5">
                            <span className={`text-[10px] font-bold ${statusColor}`}>{statusIcon} {statusLabel}</span>
                            <span className="text-gray-600 text-[9px]">(avg {dev.mean})</span>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                )}

                {/* Confidence card */}
                {insight.confidence?.enough_data && (
                  <div className={`rounded-xl p-4 border ${
                    insight.confidence.score >= 85
                      ? 'bg-emerald-500/5 border-emerald-500/20'
                      : insight.confidence.score >= 70
                        ? 'bg-blue-500/5 border-blue-500/20'
                        : 'bg-amber-500/5 border-amber-500/20'
                  }`}>
                    <div className="flex items-center justify-between mb-2">
                      <span className="text-xs font-black text-gray-300">Data Trust</span>
                      <span className={`text-sm font-black ${
                        insight.confidence.score >= 85 ? 'text-emerald-400'
                          : insight.confidence.score >= 70 ? 'text-blue-400'
                            : 'text-amber-400'
                      }`}>
                        {insight.confidence.score}% · {insight.confidence.label}
                      </span>
                    </div>
                    {/* Confidence bar */}
                    <div className="w-full bg-gray-700/50 rounded-full h-1.5 overflow-hidden mb-2">
                      <div className={`bar-grow h-full rounded-full transition-all duration-700 ${
                        insight.confidence.score >= 85 ? 'bg-emerald-500'
                          : insight.confidence.score >= 70 ? 'bg-blue-500'
                            : 'bg-amber-500'
                      }`} style={{ width: `${insight.confidence.score}%` }} />
                    </div>
                    {/* Check-in consistency */}
                    <div className="flex items-center justify-between text-[10px] text-gray-500">
                      <span>Check-in consistency: {insight.baseline_days}/14 days</span>
                    </div>
                    {/* Flags */}
                    {insight.confidence.flags?.length > 0 && (
                      <div className="mt-3 space-y-1">
                        {insight.confidence.flags.map((flag, i) => (
                          <p key={i} className="text-amber-400/80 text-[10px] flex items-start gap-1.5">
                            <span className="shrink-0 mt-0.5">⚠</span>
                            <span>{flag}</span>
                          </p>
                        ))}
                      </div>
                    )}
                  </div>
                )}
              </div>
            )}
          </div>
        )}

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div className="lg:col-span-2 space-y-6">

            {/* Wellness Trends chart */}
            <div className="bg-gray-800 rounded-2xl p-6 border border-gray-700">
              <div className="flex justify-between items-center mb-6">
                <h2 className="text-lg font-black uppercase tracking-tight">Wellness Trends</h2>
                <div className="flex bg-gray-900 rounded-lg p-1">
                  {['7D', '14D', '30D', 'All'].map(range => (
                    <button key={range} onClick={() => setTimeRange(range)}
                      className={`px-3 py-1 rounded text-[10px] font-black transition ${timeRange === range ? 'bg-blue-600 text-white' : 'text-gray-500 hover:text-gray-300'}`}>
                      {range}
                    </button>
                  ))}
                </div>
              </div>
              {filteredHistory.length === 0 ? (
                <div className="h-[300px] flex items-center justify-center">
                  <p className="text-gray-600 text-sm italic">No wellness data yet for this range.</p>
                </div>
              ) : (
                <WhenSeen height={300}>
                <ResponsiveContainer width="100%" height={300}>
                  <AreaChart data={filteredHistory}>
                    <defs>
                      <linearGradient id="colorRead" x1="0" y1="0" x2="0" y2="1">
                        <stop offset="5%" stopColor="#3b82f6" stopOpacity={0.3} />
                        <stop offset="95%" stopColor="#3b82f6" stopOpacity={0} />
                      </linearGradient>
                    </defs>
                    <CartesianGrid strokeDasharray="3 3" stroke="#374151" vertical={false} />
                    <XAxis dataKey="date" tick={{ fill: '#6b7280', fontSize: 10 }} axisLine={false} tickLine={false} />
                    <YAxis domain={[0, 10]} tick={{ fill: '#6b7280', fontSize: 10 }} axisLine={false} tickLine={false} />
                    <Tooltip contentStyle={{ backgroundColor: '#1f2937', border: '1px solid #374151', borderRadius: '12px' }} />
                    <Area type="monotone" dataKey="readiness" stroke="#3b82f6" strokeWidth={3}
                      fillOpacity={1} fill="url(#colorRead)" name="Wellness" />
                    <Line type="monotone" dataKey="energy" stroke="#3b82f660" strokeWidth={1} dot={false} />
                  </AreaChart>
                </ResponsiveContainer>
                </WhenSeen>
              )}
            </div>

            {/* Recovery Insight + Injury Prediction */}
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              <div className="bg-gray-800 rounded-2xl p-6 border border-gray-700">
                <p className="text-blue-400 text-[10px] font-black uppercase mb-3 px-1">🤖 Recovery Insight</p>
                {insight?.insight || insight?.athlete_message ? (
                  <p className="text-gray-200 text-sm leading-relaxed italic px-1">
                    "{insight.insight || insight.athlete_message}"
                  </p>
                ) : (
                  <p className="text-gray-500 text-sm italic">Gathering wellness patterns...</p>
                )}
              </div>
              <div className={`bg-gray-800 rounded-2xl p-6 border ${injuryRisk?.risk_level === 'red' ? 'border-rose-500/30' : 'border-gray-700'}`}>
                <p className="text-gray-500 text-[10px] font-black uppercase mb-3 px-1">🛡️ Injury Prediction</p>
                {injuryRisk ? (
                  <div>
                    <div className="flex justify-between items-end mb-2">
                      <p className={`text-2xl font-black ${injuryRisk.risk_level === 'red' ? 'text-rose-400' : injuryRisk.risk_level === 'yellow' ? 'text-amber-400' : 'text-emerald-400'}`}>
                        {injuryRisk.risk_level?.toUpperCase()}
                      </p>
                      <p className="text-gray-500 text-[10px] font-bold">SCORE: {injuryRisk.injury_risk_score}/100</p>
                    </div>
                    <div className="w-full bg-gray-900 rounded-full h-1.5 overflow-hidden">
                      <div className={`bar-grow h-full transition-all duration-1000 ${injuryRisk.risk_level === 'red' ? 'bg-rose-500' : injuryRisk.risk_level === 'yellow' ? 'bg-amber-500' : 'bg-emerald-500'}`}
                        style={{ width: `${injuryRisk.injury_risk_score}%` }} />
                    </div>
                    {injuryRisk.verdict && <p className="text-gray-400 text-xs mt-4 leading-relaxed">{injuryRisk.verdict}</p>}
                    {injuryRisk.deception_flag && (
                      <span className="inline-block mt-3 text-orange-400 font-bold text-[10px] bg-orange-400/10 px-2 py-0.5 rounded border border-orange-400/20">
                        ⚠️ Deception Warning
                      </span>
                    )}
                    {injuryRisk.signals?.length > 0 && (
                      <div className="mt-4 space-y-1.5">
                        <p className="text-[10px] font-black text-gray-500 uppercase">Risk Signals</p>
                        {injuryRisk.signals.map((sig, i) => (
                          <div key={i} className={`text-xs px-2.5 py-1.5 rounded-lg border ${
                            sig.startsWith('Baseline alert')
                              ? 'text-indigo-300 bg-indigo-500/10 border-indigo-500/20'
                              : 'text-gray-400 bg-gray-700/50 border-gray-700'
                          }`}>
                            {sig}
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                ) : (
                  <p className="text-gray-500 text-sm italic">Analyzing training load...</p>
                )}
              </div>
            </div>

            {/* Wellness metrics chart */}
            <div className="bg-gray-800 rounded-2xl p-6 border border-gray-700">
              <h2 className="text-xs font-black uppercase tracking-widest text-gray-500 mb-6">Recent Wellness Metrics</h2>
              {filteredHistory.length === 0 ? (
                <div className="h-[240px] flex items-center justify-center">
                  <p className="text-gray-600 text-sm italic">No data to display.</p>
                </div>
              ) : (
                <WhenSeen height={240}>
                <ResponsiveContainer width="100%" height={240}>
                  <LineChart data={filteredHistory}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#374151" vertical={false} />
                    <XAxis dataKey="date" tick={{ fill: '#6b7280', fontSize: 10 }} axisLine={false} tickLine={false} />
                    <YAxis domain={[0, 10]} tick={{ fill: '#6b7280', fontSize: 10 }} axisLine={false} tickLine={false} />
                    <Tooltip contentStyle={{ backgroundColor: '#1f2937', border: '1px solid #374151', borderRadius: '12px' }} />
                    <Legend wrapperStyle={{ fontSize: '10px', textTransform: 'uppercase', fontWeight: 900, paddingTop: '10px' }} />
                    <Line type="monotone" dataKey="energy" stroke="#3b82f6" strokeWidth={2} dot={{ r: 2 }} name="Energy" />
                    <Line type="monotone" dataKey="sleep" stroke="#6366f1" strokeWidth={2} dot={{ r: 2 }} name="Sleep" />
                    <Line type="monotone" dataKey="soreness" stroke="#f43f5e" strokeWidth={2} dot={{ r: 2 }} name="Soreness" />
                    <Line type="monotone" dataKey="mood" stroke="#f59e0b" strokeWidth={2} dot={{ r: 2 }} name="Mood" />
                  </LineChart>
                </ResponsiveContainer>
                </WhenSeen>
              )}
            </div>
          </div>

          {/* Sidebar */}
          <div className="space-y-6">
            <div className="bg-gray-800 rounded-2xl p-6 border border-gray-700">
              <h2 className="text-sm font-black uppercase tracking-tight mb-6">
                {isGym ? 'Recent Gym Sessions' : 'Recent Training Sessions'}
              </h2>
              {trainingLogs.length === 0 ? (
                <p className="text-gray-600 text-xs text-center py-10 italic">No logs on record.</p>
              ) : (
                <div className="space-y-4">
                  {trainingLogs.slice(0, 10).map((log, i) => (
                    <div key={i} className="bg-gray-900/50 rounded-xl p-4 border border-gray-700 hover:border-gray-500 transition">
                      <div className="flex justify-between items-center mb-2">
                        <span className="text-[10px] font-black text-blue-400 uppercase">{log.intensity} Intensity</span>
                        <span className="text-[10px] font-bold text-gray-600 uppercase">{new Date(log.created_at).toLocaleDateString()}</span>
                      </div>
                      {isGym ? (
                        <div>
                          <p className="text-white font-black text-sm">{log.workout_type || 'Session'}</p>
                          <p className="text-xs font-bold text-gray-400 mt-1">
                            {log.session_duration ? `${log.session_duration} mins` : '—'}
                            {log.progression ? ` · ${log.progression} weight` : ''}
                          </p>
                          {log.muscle_groups?.length > 0 && (
                            <div className="flex flex-wrap gap-1.5 mt-2">
                              {log.muscle_groups.map(mg => (
                                <span key={mg}
                                  className="text-[10px] font-bold bg-blue-500/10 text-blue-400 border border-blue-500/20 px-2 py-0.5 rounded-lg">
                                  {mg}
                                </span>
                              ))}
                            </div>
                          )}
                          {log.goal_progress && (
                            <p className={`text-[10px] font-black uppercase tracking-widest mt-2 ${
                              log.goal_progress === 'On Track' ? 'text-emerald-400'
                              : log.goal_progress === 'Progressing' ? 'text-blue-400'
                              : 'text-amber-400'
                            }`}>{log.goal_progress}</p>
                          )}
                        </div>
                      ) : (
                        <div className="flex items-center justify-between gap-4">
                          <div>
                            <p className="text-xs font-bold text-gray-400 mb-1">RPE: {log.rpe}/10</p>
                            <p className="text-white font-black text-sm">{log.duration} mins</p>
                          </div>
                        </div>
                      )}
                      {(isGym ? log.notes : log.coach_notes) && (
                        <p className="text-[11px] text-gray-500 mt-2 italic leading-relaxed pt-2 border-t border-gray-700">
                          "{isGym ? log.notes : log.coach_notes}"
                        </p>
                      )}
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        </div>

        {/* All Wellness Logs */}
        <div className="mt-10 bg-gray-800 rounded-2xl p-6 border border-gray-700">
          <h2 className="text-xs font-black uppercase tracking-widest text-gray-500 mb-8">All Wellness Logs</h2>
          {history.length === 0 ? (
            <p className="text-gray-600 text-sm italic text-center py-8">No check-ins recorded yet.</p>
          ) : (
            <div className="flex flex-col gap-4">
              {[...history].reverse().map((entry, i) => (
                <div key={i} className="flex gap-4 items-start">
                  <div className="text-gray-500 text-[10px] font-bold w-12 pt-2 uppercase">{entry.date}</div>
                  <div className="flex-1 bg-gray-900 border border-gray-700 rounded-xl p-4">
                    <div className="grid grid-cols-4 gap-4 text-center">
                      {[
                        { key: 'energy', color: 'text-blue-400', label: 'Energy' },
                        { key: 'sleep', color: 'text-indigo-400', label: 'Sleep' },
                        { key: 'soreness', color: 'text-rose-400', label: 'Soreness' },
                        { key: 'mood', color: 'text-amber-400', label: 'Mood' },
                      ].map(m => (
                        <div key={m.key}>
                          <p className={`${m.color} font-black`}>{entry[m.key]}</p>
                          <p className="text-gray-600 text-[8px] uppercase font-bold">{m.label}</p>
                        </div>
                      ))}
                    </div>
                    {entry.notes && (
                      <p className="text-gray-400 text-xs mt-3 border-t border-gray-800 pt-2 italic">"{entry.notes}"</p>
                    )}
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Attendance */}
        <div className="mt-10 bg-gray-800 rounded-2xl p-6 border border-gray-700">
          <div className="flex items-center justify-between mb-6">
            <h2 className="text-xs font-black uppercase tracking-widest text-gray-500">📅 Attendance (Last 30 Days)</h2>
            {attendanceLog.length > 0 && (
              <span className="text-xs font-black text-emerald-400">
                {Math.round((attendanceLog.filter(a => a.status === 'present').length / attendanceLog.length) * 100)}% attendance rate
              </span>
            )}
          </div>
          {attendanceLog.length === 0 ? (
            <p className="text-gray-600 text-xs text-center py-4">No attendance logged yet.</p>
          ) : (
            <div className="flex flex-wrap gap-2">
              {attendanceLog.map((a, i) => (
                <div key={i} className={`flex flex-col items-center px-3 py-2 rounded-xl border text-center ${a.status === 'present' ? 'bg-emerald-500/10 border-emerald-500/20' : 'bg-rose-500/10 border-rose-500/20'
                  }`}>
                  <span className={`text-xs font-black ${a.status === 'present' ? 'text-emerald-400' : 'text-rose-400'}`}>
                    {a.status === 'present' ? '✓' : '✗'}
                  </span>
                  <span className="text-gray-500 text-[9px] mt-0.5">
                    {new Date(a.date).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}
                  </span>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Injury History */}
        <div className="mt-10 bg-gray-800 rounded-2xl p-6 border border-gray-700 space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="text-xs font-black uppercase tracking-widest text-gray-500">🩹 Injury History</h2>
            <button onClick={() => setShowInjuryModal(true)}
              className="bg-rose-600 hover:bg-rose-500 text-white text-xs font-black px-4 py-2 rounded-xl transition">
              + Log Injury
            </button>
          </div>
          {injuries.length === 0 ? (
            <p className="text-gray-600 text-xs text-center py-4">No injuries logged yet.</p>
          ) : (
            <div className="space-y-3">
              {injuries.map(inj => (
                <div key={inj.id} className="bg-gray-900 border border-gray-700 rounded-xl p-4">
                  <div className="flex items-start justify-between gap-3 flex-wrap">
                    <div>
                      <p className="text-white font-black text-sm">{inj.body_part} — {inj.injury_type}</p>
                      <p className="text-gray-500 text-xs mt-0.5">{inj.date_occurred}</p>
                      {inj.notes && <p className="text-gray-400 text-xs mt-1 italic">"{inj.notes}"</p>}
                    </div>
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className={`text-xs font-black px-3 py-1 rounded-full border ${inj.severity === 'severe' ? 'bg-rose-500/10 border-rose-500/30 text-rose-400' :
                        inj.severity === 'moderate' ? 'bg-amber-500/10 border-amber-500/30 text-amber-400' :
                          'bg-emerald-500/10 border-emerald-500/30 text-emerald-400'
                        }`}>{inj.severity.toUpperCase()}</span>
                      <select value={inj.status}
                        onChange={e => handleUpdateInjuryStatus(inj.id, e.target.value, inj.notes)}
                        className="bg-gray-800 border border-gray-700 text-gray-300 text-xs font-bold px-2 py-1 rounded-lg focus:outline-none">
                        <option value="active">Active</option>
                        <option value="recovering">Recovering</option>
                        <option value="cleared">Cleared</option>
                      </select>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
        {record && <ResetPassword academyId={academyId} athlete={record} />}
      </div>

      {/* Log Injury Modal */}
      {showInjuryModal && (
        <div className="fixed inset-0 bg-black/80 backdrop-blur-sm z-50 flex items-center justify-center p-4"
          onClick={() => setShowInjuryModal(false)}>
          <div className="bg-gray-900 border border-gray-700 rounded-2xl w-full max-w-md p-6 space-y-4"
            onClick={e => e.stopPropagation()}>
            <div className="flex justify-between items-center">
              <h2 className="text-white font-black text-lg">Log Injury</h2>
              <button onClick={() => setShowInjuryModal(false)} className="text-gray-500 hover:text-white text-xl">✕</button>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <p className="text-gray-500 text-[10px] uppercase font-bold mb-1">Body Part</p>
                <select value={injuryForm.body_part}
                  onChange={e => setInjuryForm(f => ({ ...f, body_part: e.target.value }))}
                  className="w-full bg-gray-800 border border-gray-700 text-white text-sm px-3 py-2.5 rounded-xl focus:outline-none focus:border-rose-500">
                  {['Knee', 'Ankle', 'Shoulder', 'Hamstring', 'Back', 'Groin', 'Wrist', 'Other'].map(p => (
                    <option key={p} value={p}>{p}</option>
                  ))}
                </select>
              </div>
              <div>
                <p className="text-gray-500 text-[10px] uppercase font-bold mb-1">Injury Type</p>
                <select value={injuryForm.injury_type}
                  onChange={e => setInjuryForm(f => ({ ...f, injury_type: e.target.value }))}
                  className="w-full bg-gray-800 border border-gray-700 text-white text-sm px-3 py-2.5 rounded-xl focus:outline-none focus:border-rose-500">
                  {['Sprain', 'Strain', 'Fracture', 'Bruise', 'Overuse', 'Other'].map(t => (
                    <option key={t} value={t}>{t}</option>
                  ))}
                </select>
              </div>
            </div>
            <div>
              <p className="text-gray-500 text-[10px] uppercase font-bold mb-2">Severity</p>
              <div className="flex gap-2">
                {['mild', 'moderate', 'severe'].map(s => (
                  <button key={s} onClick={() => setInjuryForm(f => ({ ...f, severity: s }))}
                    className={`flex-1 py-2.5 rounded-xl text-xs font-black uppercase tracking-widest transition border ${injuryForm.severity === s
                      ? s === 'severe' ? 'bg-rose-600 border-rose-500 text-white'
                        : s === 'moderate' ? 'bg-amber-600 border-amber-500 text-white'
                          : 'bg-emerald-600 border-emerald-500 text-white'
                      : 'border-gray-700 text-gray-500 hover:border-gray-500'
                      }`}>{s}</button>
                ))}
              </div>
            </div>
            <div>
              <p className="text-gray-500 text-[10px] uppercase font-bold mb-1">Date Occurred</p>
              <input type="date" value={injuryForm.date_occurred}
                onChange={e => setInjuryForm(f => ({ ...f, date_occurred: e.target.value }))}
                className="w-full bg-gray-800 border border-gray-700 text-white text-sm px-3 py-2.5 rounded-xl focus:outline-none focus:border-rose-500" />
            </div>
            <div>
              <p className="text-gray-500 text-[10px] uppercase font-bold mb-1">Notes (optional)</p>
              <textarea rows={2} value={injuryForm.notes}
                onChange={e => setInjuryForm(f => ({ ...f, notes: e.target.value }))}
                placeholder="Happened during sprint drill..."
                className="w-full bg-gray-800 border border-gray-700 text-white text-sm px-3 py-2.5 rounded-xl focus:outline-none focus:border-rose-500 resize-none placeholder-gray-600" />
            </div>
            <button onClick={handleLogInjury} disabled={savingInjury}
              className="w-full bg-rose-600 hover:bg-rose-500 disabled:bg-gray-700 disabled:text-gray-500 text-white py-3 rounded-xl text-xs font-black uppercase tracking-widest transition">
              {savingInjury ? 'Saving...' : 'Log Injury →'}
            </button>
          </div>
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
    </div>
  );
}

export default AthleteProfile;