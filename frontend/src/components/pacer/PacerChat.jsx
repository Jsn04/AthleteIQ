import React, { useEffect, useRef, useState } from 'react';
import api, { warmup } from '../../api';
import PixelSkater from './PixelSkater';

const SUPPORT = 'support@athleteiq.in';

const copy = (me, about) => {
    const first = (n) => (n || '').trim().split(/\s+/)[0];
    if (me.role === 'athlete') {
        return {
            sub: me.gym ? 'Your training assistant' : 'Your training and recovery assistant',
            hello: `Hi ${first(me.athlete)}, I'm Pacer. Ask me how you're doing, how hard to go today, or what any number here means.`,
            chips: ['How am I doing today?', 'How hard should I train today?', 'What does ACWR mean?', 'How can I recover better?'],
            note: `AI answer from your own check-ins. For pain or an injury, tell your ${me.gym ? 'trainer' : 'coach'}.`,
        };
    }
    if (me.role === 'parent') {
        return {
            sub: "Help with your child's page",
            hello: `Hi, I'm Pacer. Ask me how ${first(me.athlete)} is doing, or what any number on this page means.`,
            chips: ['Is my child ready to train?', 'How can we help recovery at home?', 'What is the ready to train score?', 'Where is the weekly report?'],
            note: "AI answer from your child's check-ins. It doesn't replace their coach or a doctor.",
        };
    }
    const them = me.gym ? 'members' : 'athletes';
    return {
        sub: me.gym ? 'Your gym assistant' : 'Your squad assistant',
        hello: `Hi, I'm Pacer. Ask me who needs attention, how someone is doing, or how to do something in AthleteIQ.`,
        chips: [
            ...(about ? [`How is ${first(about)} doing?`] : []),
            `Which ${them} need attention today?`, `Who hasn't checked in today?`, 'How do I log a session?', 'What does ACWR mean?',
        ].slice(0, 4),
        note: 'AI answer from the data on your dashboard.',
    };
};

const SORRY = {
    limit: "That's all the questions I can take today. I'll be back tomorrow.",
    busy: "I'm getting a lot of questions right now. Give me a minute and try again.",
    error: 'Something went wrong on my side. Try again in a moment.',
    offline: "I couldn't reach the server. Check your connection and try again.",
    unknown_athlete: "I can't find that athlete's record, so I can't answer about them.",
    unsure: "I'm not sure about that one.",
};

const Avatar = ({ size = 28 }) => (
    <span className="shrink-0 rounded-full bg-[#0b1020] border-2 border-indigo-500 flex items-center justify-center" style={{ width: size, height: size }}>
        <PixelSkater head block={size / 19} />
    </span>
);

/** An answer whose words come up one after another, quickly. */
const Spoken = ({ text }) => {
    const words = text.split(' ');
    const step = Math.min(38, 1700 / words.length);
    return (
        <>
            {words.map((w, i) => (
                <React.Fragment key={i}>
                    <span className="pacer-word" style={{ animationDelay: `${Math.round(120 + i * step)}ms` }}>{w}</span>{' '}
                </React.Fragment>
            ))}
        </>
    );
};

export default function PacerChat({ me, about, open, onClose }) {
    const [lines, setLines] = useState([]);
    const [text, setText] = useState('');
    const [thinking, setThinking] = useState(false);
    const end = useRef(null);
    const input = useRef(null);
    const talk = copy(me, about);
    const coach = me.gym ? 'trainer' : 'coach';

    // The server may be asleep; wake it while the question is being typed.
    useEffect(() => { warmup(); }, []);
    useEffect(() => {
        if (!open) return undefined;
        // On a phone the keyboard would cover the suggested questions.
        if (window.innerWidth >= 640) input.current?.focus({ preventScroll: true });
        const esc = (e) => { if (e.key === 'Escape') onClose(); };
        window.addEventListener('keydown', esc);
        return () => window.removeEventListener('keydown', esc);
    }, [open, onClose]);
    useEffect(() => {
        const list = end.current;
        if (list) list.scrollTo({ top: list.scrollHeight, behavior: 'smooth' });
    }, [lines, thinking]);

    const add = (line) => setLines((l) => [...l, line]);
    const patch = (i, more) => setLines((l) => l.map((x, j) => (j === i ? { ...x, ...more } : x)));

    const ask = async (raw) => {
        const question = raw.trim().slice(0, 500);
        if (!question || thinking) return;
        setText('');
        const history = lines
            .filter((l) => l.text && !l.failed)
            .slice(-6)
            .map((l) => ({ role: l.mine ? 'user' : 'assistant', text: l.text }));
        add({ mine: true, text: question });
        setThinking(true);
        let reply;
        try {
            const res = await api.post('/assistant/ask', {
                question, history, about, role: me.role, athlete_name: me.athlete, coach_sport: me.sport, gym: me.gym,
            }, { params: { academy_id: me.academyId }, timeout: 45000 });
            reply = res.data;
        } catch (e) {
            const status = e?.response?.status;
            reply = { handoff: true, reason: status === 429 ? 'busy' : status ? 'error' : 'offline' };
        }
        setThinking(false);
        if (!reply.handoff && reply.answer) add({ text: reply.answer, note: talk.note, question });
        else add({ text: SORRY[reply.reason] || SORRY.unsure, failed: true, question, offer: !['error', 'offline', 'busy'].includes(reply.reason) });
    };

    const sendToCoach = async (i) => {
        const line = lines[i];
        if (line.sending || line.sent) return;
        patch(i, { sending: true, sendFailed: false });
        try {
            await api.post('/messages', { athlete_name: me.athlete, sender: 'athlete', text: line.question }, { params: { academy_id: me.academyId } });
            patch(i, { sending: false, sent: true });
        } catch {
            patch(i, { sending: false, sendFailed: true });
        }
    };

    const small = 'text-indigo-300 hover:text-indigo-200 text-xs font-bold transition';
    const person = (line, i) => {
        if (line.failed && !line.offer) {
            return <button type="button" onClick={() => ask(line.question)} disabled={thinking} className={`${small} mt-2 block`}>Try again</button>;
        }
        if (me.role === 'athlete') {
            if (line.sent) return <p className="text-emerald-400 text-xs font-bold mt-2">✓ Sent to your {coach}. The reply comes in Messages.</p>;
            return (
                <button type="button" onClick={() => sendToCoach(i)} disabled={line.sending} className={`${small} mt-2 block`}>
                    {line.sending ? 'Sending...' : line.sendFailed ? "That didn't send. Try again" : `Send this question to my ${coach} →`}
                </button>
            );
        }
        if (!line.offer) return null;
        if (me.role === 'parent') return <p className="text-gray-400 text-xs mt-2">Your child's coach is the best person to ask.</p>;
        return <a href={`mailto:${SUPPORT}?subject=${encodeURIComponent('A question about AthleteIQ')}&body=${encodeURIComponent(line.question)}`} className={`${small} mt-2 inline-block`}>Email AthleteIQ support →</a>;
    };

    return (
        <section className="pacer-window" hidden={!open} role="dialog" aria-label="Pacer, the AthleteIQ assistant">
            <header className="flex items-center gap-3 px-4 py-3 bg-[#0b1020] border-b border-gray-700 shrink-0">
                <Avatar size={40} />
                <div className="flex-1 min-w-0">
                    <p className="font-black text-white leading-tight">Pacer</p>
                    <p className="text-gray-400 text-xs truncate">{talk.sub}</p>
                </div>
                <button type="button" onClick={onClose} aria-label="Close" className="text-gray-400 hover:text-white text-lg w-9 h-9 rounded-xl hover:bg-white/5 transition">✕</button>
            </header>

            <div ref={end} className="flex-1 overflow-y-auto px-4 py-4 space-y-3" aria-live="polite">
                {[{ text: talk.hello, hello: true }, ...lines].map((line, n) => {
                    const i = n - 1;
                    return line.mine ? (
                        <div key={n} className="pacer-said flex justify-end" style={{ '--side': '26px' }}>
                            <p className="max-w-[82%] bg-indigo-600 text-white text-sm leading-relaxed px-3.5 py-2.5 rounded-2xl rounded-br-md break-words">{line.text}</p>
                        </div>
                    ) : (
                        <div key={n} className="pacer-said flex items-end gap-2" style={{ '--side': '-26px' }}>
                            <Avatar />
                            <div className="max-w-[82%] bg-gray-800 border border-gray-700 px-3.5 py-2.5 rounded-2xl rounded-bl-md">
                                <p className="text-gray-100 text-sm leading-relaxed break-words"><Spoken text={line.text} /></p>
                                {line.note && <p className="text-gray-400 text-[11px] leading-snug mt-1.5">{line.note}</p>}
                                {!line.hello && person(line, i)}
                            </div>
                        </div>
                    );
                })}
                {thinking && (
                    <div className="pacer-said flex items-end gap-2" style={{ '--side': '-26px' }}>
                        <Avatar />
                        <div className="bg-gray-800 border border-gray-700 px-4 py-3.5 rounded-2xl rounded-bl-md flex gap-1.5" role="status" aria-label="Pacer is finding the answer">
                            {[0, 1, 2].map((d) => <span key={d} className="pacer-dot w-1.5 h-1.5 rounded-full bg-indigo-300" style={{ animationDelay: `${d * 140}ms` }} />)}
                        </div>
                    </div>
                )}
            </div>

            <div className="border-t border-gray-700 p-3 shrink-0 bg-gray-900">
                {lines.length === 0 && (
                    <div className="flex flex-wrap gap-2 mb-3">
                        {talk.chips.map((c) => (
                            <button key={c} type="button" onClick={() => ask(c)} disabled={thinking}
                                className="bg-indigo-500/10 hover:bg-indigo-500/20 border border-indigo-500/30 text-indigo-200 text-xs font-bold px-3 py-2 rounded-full transition text-left">
                                {c}
                            </button>
                        ))}
                    </div>
                )}
                <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); ask(text); }}>
                    <input ref={input} value={text} onChange={(e) => setText(e.target.value)} maxLength={500}
                        placeholder="Ask Pacer..." aria-label="Your question"
                        className="flex-1 min-w-0 bg-gray-800 border border-gray-700 rounded-xl px-3.5 py-2.5 text-white placeholder-gray-500 text-base sm:text-sm focus:outline-none focus:border-indigo-500" />
                    <button type="submit" disabled={!text.trim() || thinking}
                        className="bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 disabled:text-gray-500 text-white px-4 rounded-xl text-sm font-bold transition">Ask</button>
                </form>
            </div>
        </section>
    );
}
