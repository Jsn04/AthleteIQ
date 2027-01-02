import React from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import Title from '../components/motion/Title';
import DidntLoad from '../components/common/DidntLoad';
import { useLive, useSquad } from '../data';
import StatCard from '../components/common/StatCard';
import { readyText } from '../components/common/risk';
import RiskBadge from '../components/common/RiskBadge';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import TopLoader from '../components/common/TopLoader';
import { today } from '../components/squad/squad';
import CoachShell from '../components/common/CoachShell';

function SportDashboard() {
  const { sport: sportName } = useParams();
  const academyId = localStorage.getItem('academyId') || '';
  const navigate = useNavigate();
  const squad = useLive('/athletes', { academy_id: academyId }, { every: 60000 });
  const athletes = (squad.data || []).filter(a => (a.sport || '').toLowerCase() === (sportName || '').toLowerCase());
  const { loading } = squad;
  const { insights, risks } = useSquad(academyId, athletes.map(a => a.name));
  // The dashboard's own rule, so both pages count the same people.
  const levelOf = (name) => today({ name }, [], insights[name], risks[name]).level;

  if (loading && athletes.length === 0) return (
    <CoachShell current="athletes">
      <div className="fade-in max-w-6xl mx-auto"><LoadingSkeleton type="sport-dashboard" /></div>
    </CoachShell>
  );

  const sportRed = athletes.filter(a => levelOf(a.name) === 'red').length;
  const sportYellow = athletes.filter(a => levelOf(a.name) === 'yellow').length;

  return (
    <CoachShell current="athletes">
      <TopLoader loading={loading} />
      <div className="page-enter max-w-6xl mx-auto">

        {/* Header */}
        <div className="flex justify-between items-center mb-8 flex-wrap gap-4">
              <div>
                <Title className="text-3xl font-black tracking-tight">{sportName}</Title>
                <p className="text-gray-400 text-xs font-bold mt-1">Live Wellness Updates</p>
              </div>
          <div className="flex gap-2">
            {sportRed > 0 && <span className="bg-red-500 text-white px-3 py-1 rounded-full text-xs font-black">{sportRed} Critical</span>}
            {sportYellow > 0 && <span className="bg-yellow-500 text-black px-3 py-1 rounded-full text-xs font-black">{sportYellow} Caution</span>}
          </div>
        </div>

        {/* Stats */}
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
          <StatCard label="Athletes" value={athletes.length} color="text-white" />
          <StatCard label="At Risk" value={sportRed} color="text-red-400" />
          <StatCard label="Caution" value={sportYellow} color="text-yellow-400" />
          <StatCard label="Status" value="Live" color="text-green-400" />
        </div>

        {squad.failed && <DidntLoad what="The squad" onRetry={squad.reload} className="mb-6" />}

        {/* Athlete Grid */}
        <div className="stagger grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {athletes.map(athlete => (
            <div
              key={athlete.id}
              onClick={() => navigate(`/athlete/${encodeURIComponent(athlete.name)}`)}
              className="lift glow bg-gray-800 rounded-2xl p-5 border border-gray-700 hover:border-gray-500 transition cursor-pointer"
            >
              <div className="flex justify-between items-start mb-4">
                <div>
                  <h3 className="text-lg font-black text-white">{athlete.name}</h3>
                  <p className="text-gray-400 text-xs font-bold">{athlete.age} Years Old</p>
                </div>
                <RiskBadge risk={levelOf(athlete.name)} />
              </div>

              {insights[athlete.name]?.score != null ? (
                <div className="flex items-center justify-between bg-gray-900 rounded-xl p-3 border border-gray-700">
                  <span className="text-xs font-bold text-gray-400">Ready to train</span>
                  <span className={`text-2xl font-black ${readyText(insights[athlete.name].score)}`}>
                    {insights[athlete.name].score}
                  </span>
                </div>
              ) : (
                <div className="text-center py-4 bg-gray-900 rounded-xl border border-dashed border-gray-700">
                  <p className="text-gray-400 text-xs font-bold">Waiting for Check-in</p>
                </div>
              )}
            </div>
          ))}
        </div>

      </div>
    </CoachShell>
  );
}

export default SportDashboard;