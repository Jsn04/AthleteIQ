import React from 'react';
import { useNavigate } from 'react-router-dom';
import { leave, outside } from '../../passes';
import usePress from '../motion/usePress';
import AthleteSidebar from './AthleteSidebar';
import DidntLoad from './DidntLoad';
import LoadingSkeleton from './LoadingSkeleton';

/** The frame round the parent's pages, the same as the athlete's. */
export default function ParentShell({ current, children, wait, problem, onReport }) {
    const navigate = useNavigate();
    usePress();
    const signOut = () => { leave(); navigate(outside()); };
    const items = [
        { key: 'home', label: 'Overview', to: '/parent' },
        { key: 'report', label: 'Weekly report', onClick: onReport || (() => navigate('/parent', { state: { report: true } })) },
        { key: 'meditate', label: 'Calm and sleep', to: '/meditation' },
    ].map((i) => ({ ...i, current: i.key === current }));
    return (
        <div className="front app min-h-screen bg-paper text-ink lg:flex">
            <AthleteSidebar label="Parent pages" onLogout={signOut} items={items} />
            <div className="flex-1 min-w-0 px-5 py-6 md:px-12">
                {wait ? <div className="fade-in max-w-[1480px] mx-auto"><LoadingSkeleton type="profile" /></div>
                    : problem ? <div className="fade-in max-w-2xl mx-auto pt-10"><DidntLoad what={problem.what} onRetry={problem.retry} /></div>
                        : <div className="page-enter max-w-[1480px] mx-auto">{children}</div>}
            </div>
        </div>
    );
}
