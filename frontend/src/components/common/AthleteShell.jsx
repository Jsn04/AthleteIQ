import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useLive } from '../../data';
import { athleteHome, isGymAcademy } from '../../homeRoutes';
import { leave, outside } from '../../passes';
import { checkedInToday } from '../checkin/metrics';
import usePress from '../motion/usePress';
import AthleteSidebar from './AthleteSidebar';
import ChatPanel from './ChatPanel';
import DidntLoad from './DidntLoad';
import LoadingSkeleton from './LoadingSkeleton';

/**
 * The frame round every athlete page: the menu stays where it is from page to
 * page, and is there at once while the page itself is still loading.
 * `bare` leaves the room round the page to the page.
 */
export default function AthleteShell({ current, children, wait, problem, bare }) {
    const navigate = useNavigate();
    usePress();
    const [chat, setChat] = useState(false);
    const name = localStorage.getItem('athleteName') || '';
    const academyId = localStorage.getItem('academyId') || '';
    const gym = isGymAcademy();
    const past = useLive(name && `/wellness/history/${encodeURIComponent(name)}`, { academy_id: academyId, days: 30 }, { fresh: 20000 });
    const done = checkedInToday(past.data?.history);

    const signOut = () => { leave(); navigate(outside()); };
    const items = [
        { key: 'home', label: 'Dashboard', to: athleteHome() },
        { key: 'checkin', label: done ? 'Check in again' : 'Check in', to: '/checkin', main: !!past.data && !done },
        !gym && { key: 'vitals', label: 'Vitals Scan', to: '/vitals' },
        { key: 'meditate', label: 'Meditate', to: '/meditation' },
        { key: 'messages', label: 'Messages', onClick: () => setChat(true) },
        { key: 'profile', label: 'Profile', to: '/my-profile' },
    ].filter(Boolean).map((i) => ({ ...i, current: i.key === current }));

    let page = children;
    if (wait) page = <div className="fade-in max-w-[1480px] mx-auto"><LoadingSkeleton type="profile" /></div>;
    else if (problem) page = <div className="fade-in max-w-2xl mx-auto pt-10"><DidntLoad what={problem.what} onRetry={problem.retry} /></div>;
    else if (!bare) page = <div className="page-enter max-w-[1480px] mx-auto">{children}</div>;

    return (
        <div className="front app min-h-screen bg-paper text-ink lg:flex">
            <AthleteSidebar onLogout={signOut} items={items} />
            <div className={`flex-1 min-w-0 ${bare && !wait && !problem ? '' : 'px-5 py-6 md:px-12'}`}>{page}</div>
            {chat && <ChatPanel academyId={academyId} athleteName={name} sender="athlete" onClose={() => setChat(false)} />}
        </div>
    );
}
