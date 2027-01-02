import React, { useState, useEffect } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import CoachShell from '../components/common/CoachShell';
import Title from '../components/motion/Title';
import api from '../api';
import { useLive } from '../data';
import DidntLoad from '../components/common/DidntLoad';
import Stats from '../components/common/Stats';
import Close from '../components/common/Close';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import Chips from '../components/checkin/Chips';
import AnswerBars from '../components/checkin/AnswerBars';
import CheckinSignals from '../components/common/CheckinSignals';
import CoachPassword, { FirstPasswordNotice, usesFirstPassword } from '../components/squad/CoachPassword';
import { Go, Problem, success } from './landing/Form';

const getAcademyId   = () => localStorage.getItem('academyId') || '';
const getAcademyName = () => localStorage.getItem('academyName') || 'Academy';
const norm = s => (s || '').toLowerCase().trim();

const LiveIndicator = () => {
  const [time, setTime] = React.useState(() => new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit', hour12: false }));
  React.useEffect(() => {
    const iv = setInterval(() => setTime(new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit', hour12: false })), 30000);
    return () => clearInterval(iv);
  }, []);
  return <span className="text-soft t-label tabular-nums">Live, {time}</span>;
};

// ── Log Session Modal ─────────────────────────────────────────────────────────

const MUSCLE_OPTIONS = ['Chest', 'Back', 'Legs', 'Shoulders', 'Arms', 'Core', 'Full Body'];
const WORKOUT_TYPES  = ['Strength', 'Cardio', 'HIIT', 'Flexibility', 'Mobility'];
const DURATIONS      = [30, 45, 60, 90];
const INTENSITIES    = ['Light', 'Moderate', 'Intense'];
const PROGRESSIONS   = ['Lighter', 'Same', 'Heavier'];
const GOAL_PROGRESS  = ['On Track', 'Progressing', 'Needs Attention'];
const GOAL_TONE      = { 'On Track': 'text-go', Progressing: '', 'Needs Attention': 'text-easy' };

const Question = ({ title, note, children }) => (
  <div><p className="font-semibold">{title}{note && <span className="font-normal text-soft t-label"> {note}</span>}</p><div className="mt-2">{children}</div></div>
);

export function GymLogModal({ member, academyId, onClose, onSaved }) {
  const [muscles, setMuscles]           = useState([]);
  const [workoutTypes, setWorkoutTypes] = useState(['Strength']);
  const [duration, setDuration]         = useState(60);
  const [intensity, setIntensity]       = useState('Moderate');
  const [progression, setProgression]   = useState('Same');
  const [goalProgress, setGoalProgress] = useState('On Track');
  const [notes, setNotes]               = useState('');
  const [go, setGo]                     = useState('idle'); // what the button says: idle, busy, done or failed
  const [saveError, setSaveError]       = useState('');

  const toggle = (set) => (o) => set(prev => prev.includes(o) ? prev.filter(x => x !== o) : [...prev, o]);

  const ready = muscles.length > 0 && workoutTypes.length > 0;
  const handleSave = async (e) => {
    e.preventDefault();
    if (!ready || go === 'busy' || go === 'done') return;
    setGo('busy');
    setSaveError('');
    try {
      await api.post(`/wellness?academy_id=${academyId}`, {
        athlete_name:  member.name,
        muscle_groups: muscles,
        workout_type:  workoutTypes.join(', '),
        session_duration: duration,
        intensity,
        progression,
        goal_progress: goalProgress,
        notes:         notes.trim() || null,
        logged_by:     'trainer',
      });
      // Wait for the dashboard to pull the new session in before closing, so the
      // trainer lands back on a list that already shows what they just logged.
      await onSaved();
      await success(setGo);
      onClose();
    } catch (err) {
      console.error('Session log failed:', err);
      setSaveError('Could not save the session. Check your connection and try again.');
      setGo('failed');
    }
  };

  return (
    <div className="pop" onClick={onClose}>
      <form className="max-w-xl p-6" role="dialog" aria-modal="true" aria-label={`Log session for ${member.name}`} onClick={e => e.stopPropagation()} onSubmit={handleSave}>
        <div className="flex justify-between items-start gap-4 mb-6">
          <div><h2 className="t-sub">Log session</h2><p className="text-soft mt-1">{member.name}</p></div>
          <Close onClick={onClose} />
        </div>

        <div className="space-y-6">
          <Question title="Body part trained" note={!muscles.length && 'Select at least one'}>
            <Chips label="Body part trained" options={MUSCLE_OPTIONS} picked={muscles} onToggle={toggle(setMuscles)} />
          </Question>
          <Question title="Workout type" note="Pick one or more">
            <Chips label="Workout type" options={WORKOUT_TYPES} picked={workoutTypes} onToggle={toggle(setWorkoutTypes)} />
          </Question>
          <div className="grid sm:grid-cols-2 gap-6">
            <Question title="Duration"><Chips label="Duration" options={DURATIONS.map(d => `${d}m`)} picked={[`${duration}m`]} onToggle={(d) => setDuration(parseInt(d, 10))} /></Question>
            <Question title="Intensity"><Chips label="Intensity" options={INTENSITIES} picked={[intensity]} onToggle={setIntensity} /></Question>
          </div>
          <Question title="Weight vs last session"><Chips label="Weight vs last session" options={PROGRESSIONS} picked={[progression]} onToggle={setProgression} /></Question>
          <Question title="Goal progress"><Chips label="Goal progress" options={GOAL_PROGRESS} picked={[goalProgress]} onToggle={setGoalProgress} /></Question>
          <Question title="Trainer notes" note="(optional)">
            <textarea value={notes} onChange={e => setNotes(e.target.value)} rows={2} aria-label="Trainer notes"
              placeholder="PB hit, form issue, injury flag, anything to remember..." className="field py-4 resize-none" />
          </Question>
          <Problem>{saveError}</Problem>
          <Go state={go} off={!ready} busy="Saving..." done="Saved">Save session</Go>
        </div>
      </form>
    </div>
  );
}

/** One member today: who, the four answers, the last session, and what the trainer can do. */
function MemberCard({ member, checkin, last, status, saving, onMark, onLog }) {
  const first = member.name.split(' ')[0];
  const mark = (key, label, tone) => (
    <button type="button" aria-pressed={status === key} disabled={saving === 'busy'} onClick={() => onMark(member, key)}
      className={`h-11 px-4 rounded-xl border t-label font-semibold ${status === key ? tone : 'border-edge text-soft hover:border-soft hover:text-ink'}`}>{label}</button>
  );
  return (
    <article className="border border-line rounded-2xl p-4 sm:p-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div className="min-w-0">
          <h3 className="t-sub"><Link to={`/athlete/${encodeURIComponent(member.name)}`} className="hover:underline underline-offset-4 decoration-2">{member.name}</Link></h3>
          <p className="text-soft t-label mt-1">{['Gym member', member.sport, member.age && `age ${member.age}`].filter(Boolean).join(', ')}</p>
        </div>
        <button type="button" onClick={() => onLog(member)} className="btn-line">+ Log session</button>
      </div>

      {checkin ? <AnswerBars checkin={checkin} /> : <p className="text-soft mt-4">No check-in today — remind {first}.</p>}
      <div className={checkin?.text_analysis ? 'mt-6' : ''}><CheckinSignals analysis={checkin?.text_analysis} /></div>

      <div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-4 mt-6 pt-4 border-t border-line">
        {last ? (
          <p className="t-label min-w-0">
            <span className="text-soft">Last session </span>
            <span className="font-semibold">{[last.workout_type, last.session_duration && `${last.session_duration} min`, last.intensity?.toLowerCase(), last.muscle_groups?.join(', ').toLowerCase()].filter(Boolean).join(', ')}</span>
            {last.goal_progress && <span className={`block font-semibold ${GOAL_TONE[last.goal_progress] || 'text-soft'}`}>{last.goal_progress}</span>}
          </p>
        ) : <p className="text-soft t-label">No session logged yet</p>}
        <div className="flex items-center gap-2" role="group" aria-label={`Attendance for ${member.name}`}>
          <span className={`t-label mr-2 ${saving === 'failed' ? 'text-rest' : 'text-soft'}`} role="status">{{ busy: 'Saving', failed: "Didn't save" }[saving] || 'Attendance'}</span>
          {mark('present', 'Present', 'border-go text-go')}
          {mark('absent', 'Absent', 'border-rest text-rest')}
        </div>
      </div>
    </article>
  );
}

// ── Main Trainer Dashboard ────────────────────────────────────────────────────

export default function GymTrainerDashboard() {
  const navigate   = useNavigate();
  const academyId  = getAcademyId();

  const [attendance, setAttendance]         = useState({});
  const [markingAtt, setMarkingAtt]         = useState({});
  const [logModal, setLogModal]             = useState(null);
  const [showPassword, setShowPassword]     = useState(false);
  const [firstPassword, setFirstPassword]   = useState(usesFirstPassword);

  const now = new Date();
  const dateLabel = now.toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' });

  const here = { academy_id: academyId };
  const squad = useLive('/athletes', here, { every: 60000 });
  const today_ = useLive('/wellness', here, { every: 30000 });
  const logs_ = useLive('/wellness/all', here, { every: 60000 });
  const marks = useLive('/attendance/today', here, { every: 60000 });
  const members = squad.data || [];
  const rows = today_.data?.checkins || today_.data || [];
  const checkins = Array.isArray(rows) ? rows : [];
  const trainerLogs = logs_.data?.checkins || logs_.data || [];
  const { loading } = squad;
  const fetchData = () => { today_.reload(); logs_.reload(); };

  // Attendance has to be read back, not just written, or marks vanish on
  // refresh and "Absent Today" stays stuck at zero.
  useEffect(() => {
    if (!marks.data) return;
    const map = {};
    marks.data.forEach(a => { map[norm(a.athlete_name)] = a.status; });
    setAttendance(map);
  }, [marks.data]);

  useEffect(() => { if (!academyId) navigate('/'); }, [academyId, navigate]);

  const markAttendance = async (member, status) => {
    const key = norm(member.name);
    setMarkingAtt(p => ({ ...p, [key]: 'busy' }));
    try {
      // academy_id goes in the body — POST /attendance reads it from the payload,
      // not the query string, so a query param silently wrote a null-academy row.
      await api.post(`/attendance`, {
        academy_id: academyId,
        athlete_name: member.name,
        status,
        date: new Date().toISOString().slice(0, 10),
      });
      setAttendance(p => ({ ...p, [key]: status }));
      setMarkingAtt(p => ({ ...p, [key]: '' }));
    } catch (err) {
      console.error('Attendance error:', err);
      setMarkingAtt(p => ({ ...p, [key]: 'failed' }));
    }
  };

  const getLatestCheckin = name => checkins.find(c => norm(c.athlete_name) === norm(name) && !c.logged_by);
  // Trainer logs come from the all-time endpoint, so the last session still shows
  // on a day the trainer hasn't logged anything yet.
  const getLastTrainerLog = name => trainerLogs.find(c => norm(c.athlete_name) === norm(name));

  const todayStr = new Date().toISOString().slice(0, 10);
  const checkedInToday   = members.filter(m => getLatestCheckin(m.name)).length;
  const absentToday      = Object.values(attendance).filter(s => s === 'absent').length;
  const sessionsLoggedToday = trainerLogs.filter(l => (l.created_at || '').slice(0, 10) === todayStr).length;

  if (loading) return (
    <CoachShell current="home" onPassword={() => setShowPassword(true)}>
      <div className="fade-in max-w-[1480px] mx-auto"><LoadingSkeleton type="profile" /></div>
    </CoachShell>
  );

  if (squad.failed) return (
    <CoachShell current="home"><DidntLoad what="Your members" onRetry={squad.reload} /></CoachShell>
  );

  return (
    <CoachShell current="home" onPassword={() => setShowPassword(true)}>
      <div className="page-enter max-w-[1480px] mx-auto">
        <header className="mb-6">
          <Title>Today</Title>
          <p className="text-soft mt-2">{dateLabel}, {getAcademyName()}</p>
          <LiveIndicator />
        </header>

        {firstPassword && <FirstPasswordNotice onChange={() => setShowPassword(true)} />}
        {showPassword && (
          <CoachPassword academyId={localStorage.getItem('academyId') || ''} onClose={() => setShowPassword(false)} onChanged={() => setFirstPassword(false)} />
        )}

        <Stats className="mb-12" items={[
          { label: 'Checked in today', value: `${checkedInToday}/${members.length}` },
          { label: 'Absent today', value: absentToday, tone: absentToday ? 'text-rest' : '' },
          { label: 'Sessions logged', value: sessionsLoggedToday },
          { label: 'Total members', value: members.length },
        ]} />

        <h2 className="t-sub mb-6">Members</h2>
        {members.length === 0 ? (
          <div className="border border-line rounded-2xl p-6 sm:p-12">
            <p className="font-semibold">No members yet</p>
            <p className="text-soft mt-1 mb-6">Add your first gym member to get started.</p>
            <Link to="/athletes" className="btn">Add members</Link>
          </div>
        ) : (
          <div className="stagger grid grid-cols-1 xl:grid-cols-2 gap-6">
            {members.map(member => (
              <MemberCard key={member.id} member={member} checkin={getLatestCheckin(member.name)} last={getLastTrainerLog(member.name)}
                status={attendance[norm(member.name)]} saving={markingAtt[norm(member.name)]} onMark={markAttendance} onLog={setLogModal} />
            ))}
          </div>
        )}
      </div>

      {/* Log Session Modal */}
      {logModal && (
        <GymLogModal
          member={logModal}
          academyId={academyId}
          onClose={() => setLogModal(null)}
          onSaved={fetchData}
        />
      )}
    </CoachShell>
  );
}
