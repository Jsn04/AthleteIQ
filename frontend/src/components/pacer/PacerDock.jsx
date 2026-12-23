import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useLocation } from 'react-router-dom';
import PixelSkater from './PixelSkater';
import PacerChat from './PacerChat';
import './pacer.css';

// Not on the front page, sign-in and legal pages, and not over the camera scan.
const PORTAL = /^\/(dashboard|gym-dashboard|gym-member-dashboard|gym-training-log|athletes|athlete|sport|session-planner|messages|checkin|athlete-dashboard|my-profile|parent|meditation|academy-profile)(\/|$)/;

const whoIsHere = () => {
    const get = (k) => localStorage.getItem(k) || '';
    const role = get('role');
    if (!get('academyId') || !['coach', 'athlete', 'parent'].includes(role)) return null;
    return {
        role,
        academyId: get('academyId'),
        athlete: role === 'athlete' ? get('athleteName') : role === 'parent' ? get('parentChildName') : '',
        sport: role === 'coach' ? get('coachSport') : '',
        gym: get('academyType') === 'gym',
    };
};

/**
 * Pacer in the bottom corner of every portal page: a click on the small
 * skater opens the chat in a window above him (the whole screen on a phone).
 * The conversation stays while the visitor moves from page to page, and is
 * gone as soon as someone else signs in.
 */
export default function PacerDock() {
    const { pathname } = useLocation();
    const [open, setOpen] = useState(false);
    const [used, setUsed] = useState(false);
    const [hover, setHover] = useState(false);
    const button = useRef(null);

    const me = whoIsHere();
    const shown = !!me && PORTAL.test(pathname);
    const person = me ? [me.academyId, me.role, me.athlete, me.sport].join('|') : '';

    useEffect(() => {
        document.body.classList.toggle('has-pacer', shown);
        return () => document.body.classList.remove('has-pacer');
    }, [shown]);

    useEffect(() => { setOpen(false); setUsed(false); }, [person]);

    const close = useCallback(() => {
        setOpen(false);
        button.current?.focus();
    }, []);

    if (!shown) return null;
    let about = '';
    if (me.role === 'coach' && pathname.startsWith('/athlete/')) {
        try { about = decodeURIComponent(pathname.slice(9)); } catch { /* a malformed address: no athlete */ }
    }

    return (
        <>
            {used && <PacerChat key={person} me={me} about={about} open={open} onClose={close} />}
            <button
                ref={button}
                type="button"
                className="pacer-button"
                aria-label="Ask Pacer"
                aria-expanded={open}
                onClick={() => { setUsed(true); setOpen((o) => !o); }}
                onPointerEnter={() => setHover(true)}
                onPointerLeave={() => setHover(false)}
            >
                <PixelSkater block={2} alive greet={hover} />
                <span className="pacer-bubble" aria-hidden="true"><i /><i /><i /></span>
                <span className="pacer-hint" aria-hidden="true">Ask Pacer</span>
            </button>
        </>
    );
}
