import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useLive } from '../../data';
import { isGymAcademy } from '../../homeRoutes';
import { leave, outside } from '../../passes';
import CoachPassword from '../squad/CoachPassword';
import { norm } from '../squad/squad';
import usePress from '../motion/usePress';
import AthleteSidebar from './AthleteSidebar';

// The dashboard works out how many need a look. The other pages show what it last said.
let lastLook = { academy: '', count: 0 };

/**
 * The frame round every coach and trainer page, with the same menu on each.
 * `onPassword` is for a page that shows the password form itself.
 */
export default function CoachShell({ current, attention, onPassword, children }) {
    const navigate = useNavigate();
    usePress();
    const [password, setPassword] = useState(false);
    const academyId = localStorage.getItem('academyId') || '';
    const coachSport = localStorage.getItem('coachSport') || '';
    const gym = isGymAcademy();
    const people = useLive(academyId && '/athletes', { academy_id: academyId }, { fresh: 30000 }).data || [];
    const total = people.filter((a) => !coachSport || norm(a.sport) === norm(coachSport)).length;

    if (attention != null) lastLook = { academy: academyId + coachSport, count: attention };
    const look = lastLook.academy === academyId + coachSport ? lastLook.count : 0;

    const items = (gym ? [
        { key: 'home', label: 'Dashboard', to: '/gym-dashboard' },
        { key: 'athletes', label: 'Members', to: '/athletes', badge: total },
        { key: 'log', label: 'Training log', to: '/gym-training-log' },
    ] : [
        { key: 'home', label: 'Dashboard', to: '/dashboard', badge: look, alert: true },
        { key: 'performance', label: 'Performance', to: '/dashboard?view=performance' },
        { key: 'athletes', label: 'Athletes', to: '/dashboard?view=athletes', badge: total },
        { key: 'manage', label: 'Manage athletes', to: '/athletes' },
    ]).concat([
        { key: 'planner', label: 'Session planner', to: '/session-planner' },
        { key: 'messages', label: 'Messages', to: '/messages' },
        { key: 'meditate', label: 'Meditate', to: '/meditation' },
        { key: 'academy', label: 'Academy', to: '/academy-profile' },
        { key: 'password', label: 'Password', onClick: onPassword || (() => setPassword(true)) },
    ]).map((i) => ({ ...i, current: i.key === current }));

    return (
        <div className="front app min-h-screen bg-paper text-ink lg:flex">
            <AthleteSidebar label={gym ? 'Trainer pages' : 'Coach pages'} items={items} under={localStorage.getItem('academyName') || 'Academy'}
                onLogout={() => { leave(); navigate(outside()); }} />
            <div className="flex-1 min-w-0 px-5 py-6 md:px-12">{children}</div>
            {password && (
                <CoachPassword academyId={academyId} onClose={() => setPassword(false)}
                    sports={gym ? [] : [...new Set(people.map((a) => (a.sport || '').trim()).filter(Boolean))].sort()} />
            )}
        </div>
    );
}
