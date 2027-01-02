import React, { useState, useEffect, useRef } from 'react';
import { whatsappNumber } from '../components/profile/profile';
import { isGymAcademy } from '../homeRoutes';
import api from '../api';
import Title from '../components/motion/Title';
import Close from '../components/common/Close';
import Stats from '../components/common/Stats';
import { Go, Problem, success } from './landing/Form';
import {
  LineChart, Line, XAxis, YAxis, CartesianGrid,
  Tooltip, ResponsiveContainer,
} from 'recharts';

const WHO = { coach: 'Coach to action', home: 'Parent to do at home', both: 'Coach + Parent' };

const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/** One part of the report. */
const Part = ({ title, note, children, ...rest }) => (
  <section className="pt-6 border-t border-line" {...rest}>
    <h2 className="t-sub">{title}</h2>
    {note && <p className="text-soft t-label mt-1">{note}</p>}
    <div className="mt-4">{children}</div>
  </section>
);

function WeeklyReport({ athleteName, academyId, onClose, isParentView = false }) {
  const [report, setReport] = useState(null);
  const [loading, setLoading] = useState(true);
  const [generating, setGenerating] = useState(false);
  const [coachNote, setCoachNote] = useState('');
  const [noteGo, setNoteGo] = useState('idle'); // what each button says: idle, busy, done or failed
  const [pdfGo, setPdfGo] = useState('idle');
  const [pdfUrl, setPdfUrl] = useState(null);
  const [linkCopied, setLinkCopied] = useState(false);
  const [parentPhone, setParentPhone] = useState(null);
  const reportRef = useRef(null);

  useEffect(() => {
    fetchReport();
    if (!isParentView) fetchParentPhone();
  }, []);

  const fetchParentPhone = async () => {
    try {
      const res = await api.get('/athletes', { params: { academy_id: academyId } });
      const athlete = (res.data || []).find(a => a.name === athleteName);
      // A gym member gives their own number instead of a parent's.
      const phone = athlete?.parent_phone || (isGymAcademy() && athlete?.phone);
      if (phone) setParentPhone(phone);
    } catch { }
  };

  const fetchReport = async (soFar = false) => {
    setLoading(true);
    setGenerating(soFar);
    try {
      const res = await api.get(
        `/reports/weekly/${encodeURIComponent(athleteName)}`,
        { params: { academy_id: academyId, ...(soFar && { so_far: true }) }, ...(soFar && { timeout: 90000 }) }
      );
      setReport(res.data);
      setCoachNote(res.data.coach_note || '');
      if (res.data.pdf_url) setPdfUrl(res.data.pdf_url);
      if (!res.data.already_existed) setGenerating(false);
    } catch (err) {
      console.error('Report fetch failed:', err);
    } finally {
      setLoading(false);
      setGenerating(false);
    }
  };

  const handleSaveNote = async (e) => {
    e.preventDefault();
    if (!report?.report_id || noteGo === 'busy') return;
    setNoteGo('busy');
    try {
      await api.patch(
        `/reports/weekly/${report.report_id}/note`,
        { coach_note: coachNote }
      );
      await success(setNoteGo);
      setTimeout(() => setNoteGo((now) => (now === 'done' ? 'idle' : now)), 1500);
    } catch (err) {
      console.error('Note save failed:', err);
      setNoteGo('failed');
    }
  };

  const buildWhatsAppMessage = () => {
    if (!report) return '';
    const firstName = athleteName.split(' ')[0];
    const academyName = localStorage.getItem('academyName') || 'Academy';
    const weekStart = new Date(report.week_start).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
    const weekEnd = new Date(report.week_end).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });

    let msg = `📊 *${athleteName} — Weekly Report*\n`;
    msg += `${academyName} · Week of ${weekStart} – ${weekEnd}\n\n`;

    msg += `*${report.verdict}*\n\n`;

    msg += `⚡ *Energy:* ${Math.round(report.avg_readiness * 10)}/100`;
    const delta = Math.round((report.delta || 0) * 10);
    if (delta !== 0) msg += ` (${delta >= 0 ? '+' : ''}${delta} vs last week)`;
    msg += `\n`;

    msg += `📅 *Attendance:* ${report.sessions_present}/${report.sessions_total} sessions (${report.attendance_pct}%)\n`;
    if (report.performance) msg += `⏱ *Performance:* ${report.performance}\n`;

    if (report.acwr > 0) {
      const acwrLabel = report.acwr > 1.5 ? 'Too much — rest needed'
        : report.acwr > 1.3 ? 'Getting high — ease off'
        : report.acwr < 0.8 ? 'Too little — increase load'
        : 'Good balance';
      msg += `🏋️ *Training Load:* ${acwrLabel}\n`;
    }

    const alertCount = (report.flags?.length || 0) + (report.injuries?.length || 0);
    if (alertCount > 0) {
      msg += `\n⚠️ *${alertCount} Alert${alertCount > 1 ? 's' : ''} This Week*\n`;
      report.flags?.forEach(f => {
        msg += `  • Energy drop on ${new Date(f.date).toLocaleDateString('en-IN', { weekday: 'short', day: 'numeric', month: 'short' })}\n`;
      });
      report.injuries?.forEach(inj => {
        msg += `  • ${inj.body_part} ${inj.injury_type} — ${inj.status}\n`;
      });
    }

    if (report.next_steps?.length > 0) {
      msg += `\n📋 *Focus Areas for Next Week:*\n`;
      report.next_steps.forEach((step, i) => {
        msg += `${i + 1}. ${step.title}\n`;
      });
    }

    if (coachNote) {
      msg += `\n✍️ *Coach's Note:*\n${coachNote}\n`;
    }

    msg += `\n🔗 View full report: ${window.location.origin}/login\n`;
    msg += `— ${academyName} via AthleteIQ`;

    return msg;
  };

  const handleSendWhatsApp = () => {
    if (!parentPhone) return;
    const msg = buildWhatsAppMessage();
    const url = `https://wa.me/${whatsappNumber(parentPhone)}?text=${encodeURIComponent(msg)}`;
    window.open(url, '_blank');
  };

  const handleDownloadPDF = async () => {
    if (!reportRef.current || pdfGo === 'busy') return;
    setPdfGo('busy');
    try {
      const html2pdf = (await import('html2pdf.js')).default;
      const weekLabel = report?.week_start
        ? new Date(report.week_start).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' })
        : 'Week';
      const filename = `${athleteName.replace(/\s+/g, '_')}_Report_${weekLabel}.pdf`;
      const opts = {
        margin: [10, 10, 10, 10],
        filename,
        image: { type: 'jpeg', quality: 0.98 },
        html2canvas: { scale: 2, useCORS: true, backgroundColor: '#070815' },
        jsPDF: { unit: 'mm', format: 'a4', orientation: 'portrait' },
        pagebreak: { mode: ['css', 'legacy'], avoid: ['section', 'li'] },
      };

      // Generate blob once — use it for both local download and S3 upload
      const blob = await html2pdf().set(opts).from(reportRef.current).output('blob');

      // Trigger local download
      const localUrl = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = localUrl;
      a.download = filename;
      a.click();
      URL.revokeObjectURL(localUrl);
      setPdfGo('done');
      setTimeout(() => setPdfGo('idle'), 2000);

      // Upload to S3 in the background — silently skip if endpoint returns error
      if (report?.report_id) {
        try {
          const res = await api.post(
            `/reports/weekly/${report.report_id}/pdf`,
            blob,
            { params: { academy_id: academyId }, headers: { 'Content-Type': 'application/pdf' } }
          );
          if (res.data?.pdf_url) setPdfUrl(res.data.pdf_url);
        } catch {
          // S3 not configured — local download already succeeded, no user impact
        }
      }
    } catch (err) {
      console.error('PDF failed:', err);
      setPdfGo('failed');
    }
  };

  const handleCopyLink = async () => {
    if (!pdfUrl) return;
    try {
      await navigator.clipboard.writeText(pdfUrl);
      setLinkCopied(true);
      setTimeout(() => setLinkCopied(false), 2000);
    } catch {
      window.open(pdfUrl, '_blank');
    }
  };

  // chart data — map readiness scores to 0-100 scale
  const chartData = (report?.readiness_scores || []).map((r) => ({
    day: DAYS[(new Date(`${r.date}T00:00:00`).getDay() + 6) % 7],
    score: Math.round(r.score * 10),
  }));

  // attendance dots — build from week days
  const attendanceByDay = report?.attendance_by_day || {};
  const weekDays = report?.week_start
    ? Array.from({ length: 7 }, (_, i) => {
      const d = new Date(report.week_start);
      d.setDate(d.getDate() + i);
      return d.toISOString().split('T')[0];
    })
    : [];

  const load = report?.acwr || 0;
  const [loadSays, loadTone, loadFill] = !load ? ['Not enough data yet', '', '']
    : load > 1.5 ? ['Too much, rest needed', 'text-rest', 'bg-rest']
      : load > 1.3 ? ['Getting high, ease off', 'text-easy', 'bg-easy']
        : load < 0.8 ? ['Too little, increase load', 'text-easy', 'bg-easy'] : ['Just right', 'text-go', 'bg-go'];

  if (loading || generating) {
    return (
      <div className="pop">
        <div className="max-w-md p-6 waiting" role="status">
          <p className="t-sub">{generating ? `Building ${athleteName}'s report...` : 'Loading report...'}</p>
          {generating && <p className="text-soft mt-2">Reading the check-ins and sessions. This takes about 10 seconds</p>}
        </div>
      </div>
    );
  }

  if (!report) {
    return (
      <div className="pop">
        <div className="max-w-md p-6" role="alertdialog" aria-label="Weekly report">
          <p className="t-sub">Could not load report.</p>
          <p className="text-soft mt-2 mb-6">Please try again.</p>
          <div className="flex gap-4">
            <button type="button" onClick={() => fetchReport()} className="btn">Try again</button>
            <button type="button" onClick={onClose} className="btn-line">Close</button>
          </div>
        </div>
      </div>
    );
  }

  // Mid-week: week not yet complete — show waiting screen
  if (report.week_in_progress) {
    // The server's dates have no time zone, so read them as they are written.
    const day = (iso, how) => { const d = new Date(iso); d.setMinutes(d.getMinutes() + d.getTimezoneOffset()); return d.toLocaleDateString('en-IN', how); };
    const gone = 7 - report.days_remaining;
    return (
      <div className="pop">
        <div className="max-w-md p-6" role="dialog" aria-modal="true" aria-label="Weekly report">
          <div className="flex justify-between items-start gap-4">
            <div>
              <h2 className="t-sub">Week in progress</h2>
              <p className="text-soft t-label mt-1">Week of {day(report.week_start, { day: 'numeric', month: 'short' })}</p>
            </div>
            <Close onClick={onClose} />
          </div>
          <div className="flex gap-1 mt-6" role="img" aria-label={`Day ${gone} of 7`}>
            {DAYS.map((d, i) => <span key={d} className="flex-1"><span className={`block h-2 rounded-full ${i < gone ? 'bg-accent' : 'bg-line'}`} /><span className={`block t-label mt-1 ${i < gone ? '' : 'text-soft'}`}>{d}</span></span>)}
          </div>
          <dl className="mt-6">
            {[['Check-ins logged', report.checkins_so_far], ['Sessions logged', report.sessions_so_far], ['Days remaining', report.days_remaining]].map(([label, n]) => (
              <div key={label} className="flex justify-between py-2 border-b border-line"><dt className="text-soft">{label}</dt><dd className="font-semibold tabular-nums">{n}</dd></div>
            ))}
          </dl>
          <p className="t-label mt-4 mb-6">
            The full report for {athleteName} will be generated once the week is complete. Come back on <span className="font-semibold">{day(report.week_end, { weekday: 'long', day: 'numeric', month: 'long' })}</span> for attendance, training load, injury signals, and next-week plan.
          </p>
          {report.checkins_so_far + report.sessions_so_far > 0 && <button type="button" onClick={() => fetchReport(true)} className="btn w-full mb-4">See the week so far</button>}
          <button type="button" onClick={onClose} className="btn-line w-full">Got it</button>
        </div>
      </div>
    );
  }

  const first = athleteName.split(' ')[0];
  const trainer = isGymAcademy() ? "Trainer's" : "Coach's";
  const alerts = (report.flags?.length || 0) + (report.injuries?.length || 0);
  const change = Math.round((report.delta || 0) * 10);
  const day = (iso, how) => new Date(iso).toLocaleDateString('en-IN', how);
  const energyChart = (size) => (
    <LineChart {...size} data={chartData} margin={{ top: 8, right: 16, bottom: 0, left: -16 }}>
      <CartesianGrid stroke="#2a2c48" vertical={false} />
      <XAxis dataKey="day" tick={{ fill: '#a3a5c2', fontSize: 14 }} axisLine={false} tickLine={false} padding={{ left: 16, right: 16 }} />
      <YAxis domain={[0, 100]} tick={{ fill: '#a3a5c2', fontSize: 14 }} axisLine={false} tickLine={false}
        tickFormatter={v => v === 0 ? 'Low' : v === 50 ? 'Mid' : v === 100 ? 'High' : ''}
        ticks={[0, 50, 100]} />
      <Tooltip
        contentStyle={{ backgroundColor: '#070815', border: '1px solid #555770', borderRadius: 12, fontSize: 14 }}
        itemStyle={{ color: '#eeeefa' }} formatter={v => [`${v}/100`, 'Energy']} />
      <Line type="monotone" dataKey="score" isAnimationActive={!size} stroke="#a3a5c2" strokeWidth={2}
        dot={({ cx, cy, payload }) => (
          <circle key={cx} cx={cx} cy={cy} r={6}
            fill={payload.score < 45 ? '#f43f5e' : payload.score < 60 ? '#f59e0b' : '#10b981'}
            stroke="#070815" strokeWidth={2} />
        )} />
    </LineChart>
  );
  const canSend = !isParentView && parentPhone;

  return (
    <div className="fixed inset-0 z-50 bg-paper overflow-y-auto" role="dialog" aria-modal="true" aria-label={`${athleteName}, weekly report`}>
      {/* top action bar */}
      <div className="sticky top-0 z-10 bg-paper border-b border-line px-5 py-4 flex flex-wrap items-center justify-between gap-4">
        <div>
          <p className="font-semibold">{athleteName}, weekly report</p>
          <p className="text-soft t-label" role="status">
            {pdfGo === 'failed' ? <span className="text-rest">The PDF didn't come through. Try again.</span> : report.so_far ? `The week so far, day ${report.so_far.day} of ${report.so_far.of}` : report.already_existed
              ? `Generated on ${day(report.generated_at, { weekday: 'long', day: 'numeric', month: 'short' })}`
              : 'Just generated'}
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          {canSend && <button type="button" onClick={handleSendWhatsApp} className="btn">Send to parent</button>}
          <button type="button" onClick={handleDownloadPDF} disabled={pdfGo === 'busy'} className={canSend ? 'btn-line' : 'btn'}>
            {pdfGo === 'busy' && <span className="w-4 h-4 border-2 border-current border-t-transparent rounded-full animate-spin" aria-hidden="true" />}
            {{ idle: 'PDF', busy: 'Making the PDF', done: 'PDF downloaded', failed: 'PDF, try again' }[pdfGo]}
          </button>
          {pdfUrl && <button type="button" onClick={handleCopyLink} className="btn-line">{linkCopied ? 'Copied' : 'Copy link'}</button>}
          <Close onClick={onClose} className="!m-0" />
        </div>
      </div>

      {/* report content — this div gets converted to PDF */}
      <div ref={reportRef} className="max-w-4xl mx-auto px-5 py-6 md:py-12 space-y-12" style={{ backgroundColor: '#070815', color: '#eeeefa', minHeight: '100vh' }}>

        <header>
          <Title>{athleteName}</Title>
          <p className="text-soft mt-2">
            {day(report.week_start, { day: 'numeric', month: 'short' })} – {day(report.week_end, { day: 'numeric', month: 'short', year: 'numeric' })}
            {report.so_far && `, day ${report.so_far.day} of ${report.so_far.of}`}
          </p>
          <p className={`t-sub mt-6 ${report.delta >= 1 ? 'text-go' : report.delta <= -1 ? 'text-rest' : ''}`}>{report.verdict}</p>
          <Stats className="mt-6" items={[
            { label: 'Average energy, of 100', value: Math.round(report.avg_readiness * 10), tone: report.avg_readiness >= 6 ? 'text-go' : report.avg_readiness >= 4.5 ? 'text-easy' : 'text-rest', sub: `${change >= 0 ? '+' : '−'}${Math.abs(change)} points vs last week`, subTone: 'text-soft' },
            { label: 'Sessions attended', value: `${report.sessions_present}/${report.sessions_total}`, sub: `${report.attendance_pct}% attendance rate` },
            { label: 'Training load (ACWR)', value: load || '–', tone: loadTone, sub: loadSays },
            { label: 'Alerts this week', value: alerts, tone: alerts ? 'text-easy' : '', sub: alerts ? 'See things to watch' : 'All clear', subTone: 'text-soft' },
          ]} />
        </header>

        {alerts > 0 && (
          <Part title="Things to watch">
            <ul>
              {report.flags?.map((f, i) => (
                <li key={`f${i}`} className="py-4 border-b border-line last:border-0">
                  <p className="font-semibold">Energy dropped sharply on {day(f.date, { weekday: 'long', day: 'numeric', month: 'short' })}</p>
                  <p className="text-soft t-label mt-1 max-w-[40rem]">
                    Score fell from {f.from} to {f.to}, a drop of {f.drop} points in one day.{' '}
                    {report.flag_descriptions?.[0] || 'Keep an eye on energy levels next week.'}
                  </p>
                </li>
              ))}
              {report.injuries?.map((inj, i) => (
                <li key={`i${i}`} className="py-4 border-b border-line last:border-0">
                  <p className="font-semibold">{inj.body_part} {inj.injury_type}, still {inj.status}</p>
                  <p className="text-soft t-label mt-1 max-w-[40rem]">
                    {inj.severity && `${inj.severity.charAt(0).toUpperCase()}${inj.severity.slice(1)} severity. `}Logged on {day(inj.date_occurred, { day: 'numeric', month: 'long' })}. Coach is monitoring during sessions.
                  </p>
                </li>
              ))}
            </ul>
          </Part>
        )}

        <Part title="What to focus on next week" note={`3 steps to help ${first} improve next week`}>
          <ol>
            {(report.next_steps || []).map((step, i) => (
              <li key={i} className="flex items-baseline gap-6 py-4 border-b border-line last:border-0">
                <span className="t-sub tabular-nums w-4 shrink-0">{i + 1}</span>
                <div>
                  <p className="font-semibold">{step.title}</p>
                  <p className="text-soft t-label mt-1 max-w-[40rem]">{step.description}</p>
                  <p className="t-label font-semibold mt-2">{WHO[step.tag] || WHO.both}</p>
                </div>
              </li>
            ))}
          </ol>
        </Part>

        {report.performance && <Part title="Performance over time"><p className="max-w-[40rem]">{report.performance}</p></Part>}

        <Part title="How energy changed this week">
          {chartData.length > 0 ? (
            <>
              <div className="on-screen"><ResponsiveContainer width="100%" height={200}>{energyChart()}</ResponsiveContainer></div>
              {/* The same graph, as wide as the paper. */}
              <div className="in-pdf">{energyChart({ width: 670, height: 200 })}</div>
              <p className="text-soft mt-4 max-w-[40rem]">{report.trend_summary}</p>
            </>
          ) : <p className="text-soft">No check-in data for this week yet.</p>}
        </Part>

        <div className="grid md:grid-cols-2 gap-x-12 gap-y-12">
          <Part title="Attendance this week" note={`${report.sessions_present} out of ${report.sessions_total} sessions attended`}>
            <ul className="grid grid-cols-7 gap-1">
              {weekDays.map((iso, i) => {
                const status = attendanceByDay[iso];
                return (
                  <li key={iso} className="text-center" aria-label={`${DAYS[i]}: ${status || 'nothing marked'}`}>
                    <span className={`mark block h-10 leading-10 font-semibold rounded-lg ${status === 'present' ? 'bg-go text-paper' : status === 'absent' ? 'border border-rest text-rest !leading-[38px]' : 'bg-line text-soft'}`}>
                      {status === 'present' ? '✓' : status === 'absent' ? '✗' : '–'}
                    </span>
                    <span className="block t-label text-soft mt-1">{DAYS[i]}</span>
                  </li>
                );
              })}
            </ul>
          </Part>

          <Part title="Training load check" note="Safe zone: 0.8 – 1.3 ratio">
            <dl className="t-label">
              {[["This week's effort", report.acute_load], ['Monthly average', report.chronic_load]].map(([label, n]) => (
                <div key={label} className="flex justify-between py-1"><dt className="text-soft">{label}</dt><dd className="font-semibold tabular-nums">{n} units</dd></div>
              ))}
            </dl>
            <div className="h-2 bg-line rounded-full overflow-hidden mt-2"><div className={`h-full rounded-full ${loadFill}`} style={{ width: `${Math.min(Math.round((load / 2) * 100), 100)}%` }} /></div>
            <p className={`t-label font-semibold mt-2 ${loadTone || 'text-soft'}`}>{loadSays}</p>
          </Part>
        </div>

        {/* coach note — editable for coaches, read-only for parents and in the PDF */}
        {coachNote.trim() && (
          <div className={isParentView ? '' : 'in-pdf'}><Part title={`${trainer} note`}><p className="max-w-[40rem]">{coachNote}</p></Part></div>
        )}
        {!isParentView && (
          <div className="on-screen">
            <Part title={`${trainer} personal note (optional)`} note="This note will appear at the bottom of the PDF">
              <form onSubmit={handleSaveNote}>
                <textarea rows={3} value={coachNote} onChange={e => { setCoachNote(e.target.value); if (noteGo === 'failed') setNoteGo('idle'); }}
                  aria-label={`${trainer} personal note`} placeholder={`Add a personal note for ${first}'s parent...`} className="field py-4 resize-none" />
                {noteGo === 'failed' && <div className="mt-4"><Problem>Your note didn't save. It is still here, so check your connection and try again.</Problem></div>}
                {report.report_id && <div className="mt-4 sm:w-48"><Go state={noteGo} busy="Saving..." done="Saved">Save note</Go></div>}
              </form>
            </Part>
          </div>
        )}

        <p className="text-soft t-label pt-6 border-t border-line">
          Generated by AthleteIQ, {day(report.generated_at, { day: 'numeric', month: 'long', year: 'numeric' })}.<br />
          This report is shared with {athleteName}'s parent/guardian.
        </p>
      </div>
    </div>
  );
}

export default WeeklyReport;
