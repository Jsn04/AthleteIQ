import React from 'react';
import { Link, useParams } from 'react-router-dom';
import Title from '../components/motion/Title';
import DidntLoad from '../components/common/DidntLoad';
import { useLive, useSquad } from '../data';
import Stats from '../components/common/Stats';
import { readyText } from '../components/common/risk';
import RiskBadge from '../components/common/RiskBadge';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import TopLoader from '../components/common/TopLoader';
import { today } from '../components/squad/squad';
import CoachShell from '../components/common/CoachShell';

function SportDashboard() {
  const { sport: sportName } = useParams();
  const academyId = localStorage.getItem('academyId') || '';
  const squad = useLive('/athletes', { academy_id: academyId }, { every: 60000 });
  const athletes = (squad.data || []).filter(a => (a.sport || '').toLowerCase() === (sportName || '').toLowerCase());
  const { loading } = squad;
  const { insights, risks } = useSquad(academyId, athletes.map(a => a.name));
  // The dashboard's own rule, so both pages count the same people.
  const levelOf = (name) => today({ name }, [], insights[name], risks[name]).level;

  if (loading && athletes.length === 0) return (
    <CoachShell current="athletes">
      <div className="fade-in max-w-[1480px] mx-auto"><LoadingSkeleton type="sport-dashboard" /></div>
    </CoachShell>
  );

  const sportRed = athletes.filter(a => levelOf(a.name) === 'red').length;
  const sportYellow = athletes.filter(a => levelOf(a.name) === 'yellow').length;

  return (
    <CoachShell current="athletes">
      <TopLoader loading={loading} />
      <div className="page-enter max-w-[1480px] mx-auto">

        <Title>{sportName}</Title>
        <p className="text-soft t-label mt-2 mb-6">Live wellness updates</p>
        <Stats three className="mb-6" items={[
          { label: 'Athletes', value: athletes.length },
          { label: 'At risk', value: sportRed, tone: sportRed ? 'text-rest' : '' },
          { label: 'Caution', value: sportYellow, tone: sportYellow ? 'text-easy' : '' },
        ]} />

        {squad.failed && <DidntLoad what="The squad" onRetry={squad.reload} className="mb-6" />}

        <ul className="stagger sheet grid md:grid-cols-2 xl:grid-cols-3 gap-x-6 rounded-2xl overflow-hidden ring-1 ring-line">
          {athletes.map(athlete => {
            const score = insights[athlete.name]?.score;
            return (
              <li key={athlete.id} className="relative p-4 sm:p-6 flex items-start justify-between gap-4 hover:bg-line/50 transition-colors">
                <div className="min-w-0">
                  <h2 className="t-body font-semibold truncate"><Link to={`/athlete/${encodeURIComponent(athlete.name)}`} className="after:absolute after:inset-0">{athlete.name}</Link></h2>
                  {athlete.age && <p className="text-soft t-label mt-1">{athlete.age} years old</p>}
                  <div className="mt-4"><RiskBadge risk={levelOf(athlete.name)} /></div>
                </div>
                {score != null
                  ? <p className="text-right shrink-0"><span className={`block t-title ${readyText(score)}`}>{score}</span><span className="text-soft t-label">Ready to train</span></p>
                  : <p className="text-soft t-label text-right">Waiting for check-in</p>}
              </li>
            );
          })}
        </ul>
      </div>
    </CoachShell>
  );
}

export default SportDashboard;