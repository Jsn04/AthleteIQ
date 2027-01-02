import React, { useState, useEffect, useMemo } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { useLive } from '../data';
import CoachShell from '../components/common/CoachShell';
import Title from '../components/motion/Title';
import DidntLoad from '../components/common/DidntLoad';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import Chips from '../components/checkin/Chips';
import { shortNames } from '../components/squad/standing';

const getAcademyId = () => localStorage.getItem('academyId') || '';

const GOAL_TONE = { 'On Track': 'text-go', 'Needs Attention': 'text-easy' };

function formatDate(iso) {
  return new Date(iso).toLocaleDateString('en-IN', {
    day: 'numeric', month: 'short', year: 'numeric',
  });
}

export default function GymTrainingLog() {
  const navigate  = useNavigate();
  const academyId = getAcademyId();

  const [filter, setFilter]       = useState('all');

  const squad = useLive('/athletes', { academy_id: academyId });
  const all = useLive('/wellness/all', { academy_id: academyId });
  const members = squad.data || [];
  const loading = all.loading;
  const logs = useMemo(() => (all.data?.checkins || (Array.isArray(all.data) ? all.data : []))
    .filter(c => c.logged_by === 'trainer')
    .sort((a, b) => new Date(b.created_at) - new Date(a.created_at)), [all.data]);

  useEffect(() => { if (!academyId) navigate('/'); }, [academyId, navigate]);

  const filtered = filter === 'all'
    ? logs
    : logs.filter(l => (l.athlete_name || '').toLowerCase() === filter.toLowerCase());

  const ALL = 'All members';
  const short = shortNames(members.map(m => m.name));
  const fullName = (label) => members.find(m => short[m.name] === label)?.name || 'all';

  if (all.failed) return <CoachShell current="log"><DidntLoad what="The training log" onRetry={all.reload} /></CoachShell>;
  return (
    <CoachShell current="log">
      <div className="page-enter max-w-[1480px] mx-auto">
        <header className="mb-6">
          <Title>Training log</Title>
          <p className="text-soft mt-2">{logs.length} session{logs.length === 1 ? '' : 's'} logged</p>
        </header>

        {members.length > 0 && (
          <div className="mb-6">
            <Chips label="Whose sessions" options={[ALL, ...new Set(members.map(m => short[m.name]))]} picked={[filter === 'all' ? ALL : short[filter]]} onToggle={(o) => setFilter(o === ALL ? 'all' : fullName(o))} />
          </div>
        )}

        {loading ? <LoadingSkeleton type="athlete-list" /> : filtered.length === 0 ? (
          <div className="border border-line rounded-2xl p-6 sm:p-12">
            <p className="font-semibold">No sessions logged yet</p>
            <p className="text-soft mt-1 mb-6">Use the "+ Log session" button on a member card to log your first session.</p>
            <Link to="/gym-dashboard" className="btn">Go to dashboard</Link>
          </div>
        ) : (
          <ul className="stagger border-t border-line" key={filter}>
            {filtered.map((log, i) => (
              <li key={log.id || i} className="grid lg:grid-cols-12 gap-x-6 gap-y-4 py-6 border-b border-line">
                <div className="lg:col-span-3">
                  <h2 className="font-semibold">{log.athlete_name}</h2>
                  <p className="text-soft t-label mt-1">{formatDate(log.created_at)}</p>
                </div>
                <div className="lg:col-span-5">
                  <p className="font-semibold">{[log.workout_type, log.session_duration && `${log.session_duration} min`].filter(Boolean).join(', ')}</p>
                  {log.muscle_groups?.length > 0 && <p className="text-soft t-label mt-1">Body part trained: {log.muscle_groups.join(', ').toLowerCase()}</p>}
                  {log.notes && <p className="mt-2 max-w-[36rem]">“{log.notes}”</p>}
                </div>
                <dl className="lg:col-span-4 grid grid-cols-3 gap-x-6 t-label">
                  {[['Intensity', log.intensity], ['Weight', log.progression], ['Goal progress', log.goal_progress, GOAL_TONE[log.goal_progress]]].map(([label, value, tone = '']) => value && (
                    <div key={label}><dt className="text-soft">{label}</dt><dd className={`font-semibold mt-1 ${tone}`}>{value}</dd></div>
                  ))}
                </dl>
              </li>
            ))}
          </ul>
        )}
      </div>
    </CoachShell>
  );
}
