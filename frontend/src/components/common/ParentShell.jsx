import React from 'react';
import { useNavigate } from 'react-router-dom';
import AthleteSidebar from './AthleteSidebar';
import DidntLoad from './DidntLoad';
import LoadingSkeleton from './LoadingSkeleton';

/** The frame round the parent's pages, the same as the athlete's. */
export default function ParentShell({ current, children, wait, problem, onReport }) {
    const navigate = useNavigate();
    const leave = () => {
        localStorage.removeItem('role');
        localStorage.removeItem('parentChildName');
        navigate('/login');
    };
    const items = [
        { key: 'home', label: 'Overview', to: '/parent' },
        { key: 'report', label: 'Weekly report', onClick: onReport || (() => navigate('/parent', { state: { report: true } })) },
        { key: 'meditate', label: 'Calm and sleep', to: '/meditation' },
    ].map((i) => ({ ...i, current: i.key === current }));
    return (
        <div className="min-h-screen bg-gray-900 text-white lg:flex">
            <AthleteSidebar label="Parent pages" onLogout={leave} items={items} />
            <div className="flex-1 min-w-0 p-4 md:p-8">
                {wait ? <div className="fade-in max-w-[1480px] mx-auto"><LoadingSkeleton type="profile" /></div>
                    : problem ? <div className="fade-in max-w-2xl mx-auto pt-10"><DidntLoad what={problem.what} onRetry={problem.retry} /></div>
                        : <div className="page-enter max-w-[1480px] mx-auto">{children}</div>}
            </div>
        </div>
    );
}
