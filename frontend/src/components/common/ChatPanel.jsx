import React, { useState, useEffect, useRef, useCallback } from 'react';
import api from '../../api';
import Close from './Close';

const POLL_MS = 4000;

export default function ChatPanel({ academyId, athleteName, sender, onClose }) {
  const [messages, setMessages] = useState([]);
  const [text, setText] = useState('');
  const [sending, setSending] = useState(false);
  const [sendError, setSendError] = useState('');
  const bottomRef = useRef(null);

  const fetchThread = useCallback(async () => {
    try {
      const res = await api.get(`/messages/${encodeURIComponent(athleteName)}`, { params: { academy_id: academyId } });
      setMessages(res.data?.messages || []);
      api.post(`/messages/read?academy_id=${academyId}`, { athlete_name: athleteName, reader: sender }).catch(() => {});
    } catch { /* silent, poll will retry */ }
  }, [academyId, athleteName, sender]);

  useEffect(() => {
    fetchThread();
    const iv = setInterval(fetchThread, POLL_MS);
    return () => clearInterval(iv);
  }, [fetchThread]);

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages]);

  const handleSend = async () => {
    const body = text.trim();
    if (!body || sending) return;
    setSending(true);
    setSendError('');
    setText('');
    try {
      await api.post(`/messages?academy_id=${academyId}`, { athlete_name: athleteName, sender, text: body });
      fetchThread();
    } catch {
      setText(body);
      setSendError('Message failed to send. Try again.');
    } finally {
      setSending(false);
    }
  };

  return (
    <div className="pop"
      onClick={onClose}>
      <div className="max-w-lg h-[min(600px,calc(100dvh-32px))] flex flex-col" role="dialog" aria-modal="true" aria-label="Messages"
        onClick={e => e.stopPropagation()}>

        <div className="flex justify-between items-center pl-6 pr-4 py-4 border-b border-line shrink-0">
          <div>
            <p className="t-sub">
              {sender === 'coach' ? athleteName : 'Coach'}
            </p>
            <p className="text-soft t-label">Messages</p>
          </div>
          <Close onClick={onClose} />
        </div>

        <div className="flex-1 overflow-y-auto p-6 space-y-2">
          {messages.length === 0 ? (
            <p className="text-soft t-body">No messages yet. Say hello.</p>
          ) : (
            messages.map(m => {
              const mine = m.sender === sender;
              return (
                <div key={m.id} className={`flex ${mine ? 'justify-end' : 'justify-start'}`}>
                  <div className={`max-w-[75%] px-4 py-2 rounded-2xl t-body ${
                    mine ? 'bg-accent text-on rounded-br-sm' : 'bg-line text-ink rounded-bl-sm'
                  }`}>
                    {m.text}
                  </div>
                </div>
              );
            })
          )}
          <div ref={bottomRef} />
        </div>

        {sendError && (
          <p className="text-rest t-label px-6 pb-2 shrink-0" role="alert">{sendError}</p>
        )}
        <div className="p-4 border-t border-line shrink-0 flex gap-2">
          <input
            value={text}
            onChange={e => setText(e.target.value)}
            onKeyDown={e => e.key === 'Enter' && handleSend()}
            placeholder="Type a message..." aria-label="Message"
            className="flex-1 min-w-0 bg-transparent border border-soft/60 hover:border-soft focus:border-ink rounded-xl px-4 h-12 placeholder-soft t-body"
          />
          <button type="button" onClick={handleSend} disabled={!text.trim() || sending}
            className="btn px-6 rounded-xl t-body font-semibold">
            {sending ? 'Sending' : 'Send'}
          </button>
        </div>
      </div>
    </div>
  );
}
