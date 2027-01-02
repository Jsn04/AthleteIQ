import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import Title from '../components/motion/Title';
import { today } from '../components/squad/squad';
import CoachShell from '../components/common/CoachShell';
import axios from 'axios';
import DidntLoad from '../components/common/DidntLoad';
import { useLive, useSquad } from '../data';
import API_BASE_URL from '../config';
import { requireTrial } from '../utils/trialUtils';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import RiskBadge from '../components/common/RiskBadge';
import Stats from '../components/common/Stats';
import Chips from '../components/checkin/Chips';
import { Go, Problem } from './landing/Form';


const API = API_BASE_URL;
const getAcademyId = () => localStorage.getItem('academyId') || '';
const getAcademyType = () => localStorage.getItem('academyType') || 'sport';

const SPORTS = [
  'Skating', 'Athletics', 'Swimming', 'Badminton', 'Cricket',
  'Football', 'Basketball', 'Wrestling', 'Kabaddi', 'Tennis',
  'Volleyball', 'Boxing', 'Cycling', 'Gymnastics', 'Other'
];

const GYM_GOALS = [
  'Weight Loss', 'Muscle Gain', 'Endurance', 'General Fitness', 'Athletic Performance', 'Rehab'
];

const getCoachSport = () => localStorage.getItem('coachSport') || null;

function ConfirmModal({ name, onConfirm, onCancel, isGym }) {
  return (
    <div className="pop">
      <div className="max-w-md p-6" role="alertdialog" aria-modal="true" aria-label={`Remove ${name}?`}>
        <h2 className="t-sub">Remove {isGym ? 'member' : 'athlete'}?</h2>
        <p className="text-soft t-body mt-4 mb-6">This will permanently remove <span className="text-ink font-semibold">{name}</span> and all their wellness data.</p>
        <div className="grid grid-cols-2 gap-4">
          <button type="button" autoFocus onClick={onCancel} className="btn-line">Cancel</button>
          <button type="button" onClick={onConfirm} className="btn btn-failed">Remove</button>
        </div>
      </div>
    </div>
  );
}

function AthleteList() {
  const isGym = getAcademyType() === 'gym';
  const OPTIONS = isGym ? GYM_GOALS : SPORTS;
  const label = isGym ? 'member' : 'athlete';
  const Label = isGym ? 'Member' : 'Athlete';

  // Gyms let a member carry more than one goal, so they are held as a list and
  // stored comma-joined in the same `sport` column a sport academy uses.
  const [form, setForm] = useState({ name: '', sport: OPTIONS[0], age: '', goals: [] });
  const [adding, setAdding] = useState('idle');
  const [addError, setAddError] = useState('');
  const [showAdd, setShowAdd] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(null);
  const [deletingId, setDeletingId] = useState(null);
  const [searchQuery, setSearchQuery] = useState('');
  const [filterSport, setFilterSport] = useState('All');
  const coachSport = getCoachSport();
  const academyId = getAcademyId();

  useEffect(() => {
    if (coachSport) {
      setForm(f => ({ ...f, sport: coachSport }));
      setFilterSport(coachSport);
    }
  }, [coachSport]);

  const squad = useLive('/athletes', { academy_id: academyId });
  const athletes = squad.data || [];
  const { loading } = squad;
  const { insights, risks: riskMap } = useSquad(academyId, athletes.map(a => a.name));
  // The dashboard's own rule, so both pages count the same people.
  const levelOf = (name) => today({ name }, [], insights[name], riskMap[name]).level;
  const fetchAthletes = squad.reload;
  // Nobody here yet: adding someone is the only thing to do.
  const addOpen = showAdd || (squad.data && athletes.length === 0);
  const todays = useLive('/wellness', { academy_id: academyId }, { every: 30000 });
  const here = new Set((Array.isArray(todays.data) ? todays.data : todays.data?.checkins || []).filter(c => !c.logged_by).map(c => (c.athlete_name || '').trim().toLowerCase()));


  const change = (more) => { setForm((f) => ({ ...f, ...more })); setAddError(''); if (adding !== 'busy') setAdding('idle'); };
  const handleChange = (e) => change({ [e.target.name]: e.target.value });

  const handleAdd = async (e) => {
    e?.preventDefault();
    if (adding === 'busy') return;
    if (!requireTrial()) return;
    const sportValue = isGym ? form.goals.join(', ') : form.sport.trim();
    if (!form.name.trim() || !sportValue) return;
    setAdding('busy');
    setAddError('');
    try {
      await axios.post(`${API}/athletes?academy_id=${academyId}`, {
        name: form.name.trim(),
        sport: sportValue,
        age: form.age ? parseInt(form.age) : null,
      });
      setForm({ name: '', sport: coachSport || OPTIONS[0], age: '', goals: [] });
      await fetchAthletes();
      setAdding('done');
      setTimeout(() => setAdding((a) => (a === 'done' ? 'idle' : a)), 1400);
    } catch (err) {
      setAdding('failed');
      console.error('Error adding athlete:', err);
      const why = err.response?.data?.detail;
      setAddError(typeof why === 'string' ? why : 'That did not save. Check your connection and try again.');
    }
  };

  const handleDeleteConfirmed = async () => {
    if (!confirmDelete) return;
    setDeletingId(confirmDelete.id);
    setConfirmDelete(null);
    try {
      await axios.delete(`${API}/athletes/${confirmDelete.id}?academy_id=${academyId}`);
      await fetchAthletes();
    } catch (err) {
      console.error('Error deleting athlete:', err);
    } finally {
      setDeletingId(null);
    }
  };

  const norm = (s) => (s || '').trim().toLowerCase();
  const visibleAthletes = coachSport
    ? athletes.filter(a => norm(a.sport) === norm(coachSport))
    : athletes;

  const sportOptions = coachSport
    ? [coachSport]
    : ['All', ...Array.from(new Set(athletes.map(a => a.sport).filter(Boolean)))];

  const filtered = visibleAthletes.filter(a => {
    const matchSearch = a.name.toLowerCase().includes(searchQuery.toLowerCase());
    const matchSport = coachSport ? true : (filterSport === 'All' || a.sport === filterSport);
    return matchSearch && matchSport;
  });

  const checkedInCount = visibleAthletes.filter(a => here.has(norm(a.name))).length;
  const highRiskCount = visibleAthletes.filter(a => levelOf(a.name) === 'red').length;
  const cautionCount = visibleAthletes.filter(a => levelOf(a.name) === 'yellow').length;

  const ready = form.name.trim() && (!isGym || form.goals.length > 0);

  return (
    <CoachShell current={isGym ? 'athletes' : 'manage'}>
      <div className="page-enter max-w-[1480px] mx-auto">
        <header className="flex flex-wrap justify-between items-end gap-6 mb-6">
          <div>
            <div className="flex items-baseline gap-4 flex-wrap">
              <Title>Manage {isGym ? 'Members' : 'Athletes'}</Title>
              {coachSport && <span className="text-soft t-label font-semibold">{coachSport} only</span>}
            </div>
            <p className="text-soft t-label mt-2">{visibleAthletes.length} {label}s{todays.data && `, ${checkedInCount} checked in today`}</p>
          </div>
          <button type="button" onClick={() => setShowAdd(v => !v)} aria-expanded={!!addOpen} className={addOpen ? 'btn-line' : 'btn'}>{addOpen ? 'Close' : `+ Add ${label}`}</button>
        </header>

        {addOpen && (
          <form onSubmit={handleAdd} className="drop-in rounded-2xl p-4 sm:p-6 border border-line mb-6">
            <h2 className="t-sub mb-6">Add new {label}</h2>
            <div className={`grid gap-4 mb-6 ${isGym ? 'sm:grid-cols-2' : 'sm:grid-cols-3'}`}>
              <input type="text" name="name" value={form.name} onChange={handleChange} placeholder="Full name" aria-label="Full name" autoFocus={showAdd} className="field" />
              {!isGym && (
                <select name="sport" aria-label="Sport" value={form.sport} onChange={handleChange} disabled={!!coachSport} className="field disabled:opacity-60">
                  {(coachSport ? [coachSport] : OPTIONS).map(s => <option key={s} value={s}>{s}</option>)}
                </select>
              )}
              <input type="number" name="age" value={form.age} onChange={handleChange} placeholder="Age (optional)" aria-label="Age" className="field" />
            </div>
            {isGym && (
              <div className="mb-6">
                <p className="text-soft t-label mb-2"><span className="font-semibold">Goals</span>, pick one or more</p>
                <Chips label="Goals" options={OPTIONS} picked={form.goals} onToggle={(g) => change({ goals: form.goals.includes(g) ? form.goals.filter(x => x !== g) : [...form.goals, g] })} />
              </div>
            )}
            {addError && <div className="mb-4"><Problem>{addError}</Problem></div>}
            <div className="sm:max-w-xs"><Go state={adding} busy="Adding..." done="Added" off={!ready && adding === 'idle'}>Add {label}</Go></div>
          </form>
        )}

        {visibleAthletes.length > 0 && (
          <>
            <Stats three className="mb-6" items={[
              { label: coachSport || 'Total', value: visibleAthletes.length },
              { label: 'High risk', value: highRiskCount, tone: highRiskCount ? 'text-rest' : '' },
              { label: 'Caution', value: cautionCount, tone: cautionCount ? 'text-easy' : '' },
            ]} />
            <div className="flex flex-wrap items-center gap-4 mb-4">
              <input type="search" value={searchQuery} onChange={e => setSearchQuery(e.target.value)} placeholder={`Search ${label}s`} aria-label={`Search ${label}s`} className="field flex-1 min-w-[200px]" />
              {!coachSport && (
                <select value={filterSport} onChange={e => setFilterSport(e.target.value)} aria-label="Show a sport" className="field !w-auto">
                  {sportOptions.map(s => <option key={s} value={s}>{s}</option>)}
                </select>
              )}
              {(searchQuery || (!coachSport && filterSport !== 'All')) && (
                <p className="flex items-center gap-4 t-label text-soft">{filtered.length} shown
                  <button type="button" onClick={() => { setSearchQuery(''); if (!coachSport) setFilterSport('All'); }} className="hover:text-ink font-semibold underline underline-offset-4">Clear filters</button>
                </p>
              )}
            </div>
          </>
        )}

        {loading ? <LoadingSkeleton type="athlete-list" />
          : squad.failed ? <DidntLoad what="The list" onRetry={squad.reload} />
            : filtered.length === 0 ? (
              <p className="text-soft t-body border border-line rounded-2xl p-6">
                {visibleAthletes.length === 0
                  ? isGym ? 'No members added yet.' : coachSport ? `No ${coachSport} athletes added yet.` : 'No athletes added yet.'
                  : `No ${label}s match your search.`}
              </p>
            ) : (
              <ul className="border border-line rounded-2xl divide-y divide-line overflow-hidden">
                {filtered.map(athlete => {
                  const risk = riskMap[athlete.name];
                  const inToday = here.has(norm(athlete.name));
                  const came = <span className={inToday ? 'text-go' : 'text-soft'}>{inToday ? 'Checked in' : 'No check-in today'}</span>;
                  return (
                    <li key={athlete.id} className="relative flex items-center gap-4 sm:gap-6 px-4 sm:px-6 py-4 hover:bg-line/50 transition-colors">
                      <div className="flex-1 min-w-0">
                        <Link to={`/athlete/${encodeURIComponent(athlete.name)}`} className="block t-body font-semibold truncate after:absolute after:inset-0">{athlete.name}</Link>
                        <p className="text-soft t-label mt-1">{athlete.sport}{athlete.age ? `, age ${athlete.age}` : ''}</p>
                        {todays.data && <p className="t-label sm:hidden">{came}</p>}
                      </div>
                      {todays.data && <span className="hidden sm:block w-36 t-label">{came}</span>}
                      {!isGym && <span className="hidden md:block w-32 t-label text-soft">{risk?.injury_risk_score != null && `Injury risk ${risk.injury_risk_score}`}</span>}
                      <div className="flex flex-col sm:flex-row items-end sm:items-center sm:justify-end gap-2 sm:gap-4 shrink-0 sm:w-60">
                        {levelOf(athlete.name) !== 'unknown' && <RiskBadge risk={levelOf(athlete.name)} />}
                        <button type="button" onClick={() => setConfirmDelete({ id: athlete.id, name: athlete.name })} disabled={deletingId === athlete.id} aria-label={`Remove ${athlete.name}`}
                          className="relative z-10 h-11 px-2 text-soft hover:text-rest t-label font-semibold">{deletingId === athlete.id ? 'Removing' : 'Remove'}</button>
                      </div>
                    </li>
                  );
                })}
              </ul>
            )}

        {confirmDelete && <ConfirmModal name={confirmDelete.name} isGym={isGym} onConfirm={handleDeleteConfirmed} onCancel={() => setConfirmDelete(null)} />}
      </div>
    </CoachShell>
  );
}

export default AthleteList;
