import React, { useState, useEffect, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
import Title from '../components/motion/Title';
import CoachShell from '../components/common/CoachShell';
import { isGymAcademy } from '../homeRoutes';
import { useLive } from '../data';
import DidntLoad from '../components/common/DidntLoad';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import ChatPanel from '../components/common/ChatPanel';

const getAcademyId = () => localStorage.getItem('academyId') || '';

function timeAgo(iso) {
  const diffMs = Date.now() - new Date(iso).getTime();
  const mins = Math.floor(diffMs / 60000);
  if (mins < 1) return 'now';
  if (mins < 60) return `${mins}m`;
  const hrs = Math.floor(mins / 60);
  if (hrs < 24) return `${hrs}h`;
  return `${Math.floor(hrs / 24)}d`;
}

export default function MessagesInbox() {
  const navigate = useNavigate();
  const academyId = getAcademyId();

  const [openAthlete, setOpenAthlete] = useState(null);

  const people = useLive('/athletes', { academy_id: academyId });
  const talks = useLive('/messages/threads', { academy_id: academyId }, { every: 8000 });
  const loading = people.loading || talks.loading;
  const failed = people.failed || talks.failed;

  const threads = useMemo(() => {
    const byName = {};
    (talks.data?.threads || []).forEach(t => { byName[t.athlete_name] = t; });
    // Every athlete gets a row so the coach can start a conversation,
    // not just reply to ones the athlete messaged first.
    return (people.data || []).map(a => byName[a.name] || {
      athlete_name: a.name, last_text: null, last_sender: null, last_at: null, unread_count: 0,
    }).sort((a, b) => {
      if (!a.last_at && !b.last_at) return a.athlete_name.localeCompare(b.athlete_name);
      if (!a.last_at) return 1;
      if (!b.last_at) return -1;
      return new Date(b.last_at) - new Date(a.last_at);
    });
  }, [people.data, talks.data]);

  useEffect(() => { if (!academyId) navigate('/'); }, [academyId, navigate]);

  return (
    <CoachShell current="messages">
      <div className="page-enter max-w-[1480px] mx-auto">
        <header className="mb-6">
          <Title>Messages</Title>
          <p className="text-soft mt-2">Direct messages with your {isGymAcademy() ? 'members' : 'athletes'}</p>
        </header>

        {loading ? <LoadingSkeleton type="athlete-list" /> : failed ? (
          <DidntLoad what="Your messages" onRetry={() => { people.reload(); talks.reload(); }} />
        ) : threads.length === 0 ? (
          <div className="border border-line rounded-2xl p-6 sm:p-12">
            <p className="font-semibold">No conversations yet</p>
            <p className="text-soft mt-1">Messages from {isGymAcademy() ? 'members' : 'athletes'} will show up here.</p>
          </div>
        ) : (
          <ul className="stagger border-t border-line">
            {threads.map(t => (
              <li key={t.athlete_name} className="border-b border-line">
                <button type="button" onClick={() => setOpenAthlete(t.athlete_name)}
                  className="group w-full text-left grid grid-cols-[minmax(0,1fr)_auto] sm:grid-cols-[minmax(0,1fr)_minmax(0,2fr)_88px] items-center gap-x-6 gap-y-1 py-4">
                  <span className={`truncate ${t.last_at ? 'font-semibold' : ''} group-hover:text-soft`}>{t.athlete_name}</span>
                  <span className={`order-last sm:order-none col-span-2 sm:col-span-1 truncate t-label ${t.unread_count > 0 ? 'font-semibold' : 'text-soft'}`}>
                    {t.last_text ? `${t.last_sender === 'coach' ? 'You: ' : ''}${t.last_text}` : 'No messages yet, tap to start'}
                  </span>
                  <span className="flex items-center justify-end gap-4 t-label min-h-[24px]">
                    {t.unread_count > 0 && <span className="bg-accent text-on font-semibold min-w-[24px] px-2 rounded-full text-center" aria-label={`${t.unread_count} unread`}>{t.unread_count}</span>}
                    {t.last_at && <span className="text-soft">{timeAgo(t.last_at)}</span>}
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}
      </div>

      {openAthlete && (
        <ChatPanel
          academyId={academyId}
          athleteName={openAthlete}
          sender="coach"
          onClose={() => { setOpenAthlete(null); talks.reload(); }}
        />
      )}
    </CoachShell>
  );
}
