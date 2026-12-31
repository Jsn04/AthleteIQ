import { LEVEL_NAMES, dose, lessonLink, minutesOf, picture, shows } from './lessons';

const INK = [15, 36, 56], SOFT = [79, 101, 121], LINE = [207, 219, 230], CORAL = [201, 63, 44], BLUE = [11, 95, 176];
const W = 210, H = 297, M = 14;

async function load(url) {
  try {
    const blob = await (await fetch(url)).blob();
    if (!blob.type.startsWith('image/')) return null;
    return await new Promise(done => {
      const r = new FileReader();
      r.onload = () => done(r.result);
      r.onerror = () => done(null);
      r.readAsDataURL(blob);
    });
  } catch {
    return null;
  }
}

/** All pictures the plans need, so that a missing one never stops the PDF. */
async function pictures(plans) {
  const keys = [...new Set(plans.flatMap(p => p.blocks.flatMap(b => b.drills.map(shows).filter(Boolean))))];
  return Object.fromEntries(await Promise.all(keys.map(async k => [k, await load(picture(k))])));
}

class Sheet {
  constructor(JsPDF, academy) {
    this.doc = new JsPDF({ unit: 'mm', format: 'a4' });
    this.academy = academy;
    this.y = M;
  }

  text(t, x, y, { size = 10, bold = false, ink = INK, width, align, link } = {}) {
    const { doc } = this;
    doc.setFont('helvetica', bold ? 'bold' : 'normal').setFontSize(size).setTextColor(...ink);
    // The built-in letters have no curly quotes.
    const clean = String(t).replace(/[’‘]/g, "'").replace(/[“”]/g, '"');
    const lines = width ? doc.splitTextToSize(clean, width) : [clean];
    if (link) doc.textWithLink(lines[0], x, y, { url: link });
    else doc.text(lines, x, y, { align });
    return lines.length * size * 0.42;
  }

  page() {
    this.doc.addPage();
    this.y = M;
  }

  room(mm) {
    if (this.y + mm > H - 16) this.page();
  }

  head(title, sub) {
    const { doc } = this;
    doc.setFillColor(...INK).rect(0, 0, W, 30, 'F');
    this.text(title, M, 14, { size: 17, bold: true, ink: [255, 255, 255], width: W - 2 * M });
    this.text(sub, M, 23, { size: 10.5, ink: [213, 226, 238] });
    this.y = 38;
  }

  foot() {
    const { doc } = this, n = doc.getNumberOfPages();
    for (let i = 1; i <= n; i++) {
      doc.setPage(i);
      this.text(this.academy ? `${this.academy}, made with AthleteIQ` : 'Made with AthleteIQ', M, H - 8, { size: 8.5, ink: SOFT });
      this.text(`${i} / ${n}`, W - M, H - 8, { size: 8.5, ink: SOFT, align: 'right' });
    }
  }

  session(plan, shots, origin) {
    const { doc } = this;
    if (plan.warning) this.y += this.text(plan.warning, M, this.y, { ink: CORAL, bold: true, width: W - 2 * M }) + 3;
    plan.blocks.forEach(b => {
      this.room(b.drills[0].sets ? 31 : 18.5);
      this.text(b.name, M, this.y + 2, { size: 13, bold: true });
      this.text(`${b.duration_min} min`, W - M, this.y + 2, { size: 11, bold: true, align: 'right' });
      this.y += 6;
      b.drills.forEach(d => {
        const shot = shows(d), x = shot ? M + 31 : M;
        const rules = d.sets ? 0 : doc.setFont('helvetica', 'normal').setFontSize(9.5).splitTextToSize(`${d.setup}${d.safety ? ` ${d.safety}` : ''}`, W - M - x).length;
        const tall = d.sets ? 24.6 : Math.max(shot ? 24.6 : 12.5, 9.5 + rules * 4);
        this.room(tall);
        const top = this.y;
        doc.setDrawColor(...LINE).setLineWidth(0.25).line(M, top, W - M, top);
        if (shot && shots[shot]) doc.addImage(shots[shot], 'JPEG', M, top + 1.2, 27, 22.5);
        this.text(d.name, x, top + 5.4, { size: 11.5, bold: true });
        this.text(`${d.duration_min} min`, W - M - 8, top + 5.4, { size: 10, ink: SOFT, align: 'right' });
        doc.setDrawColor(...SOFT).rect(W - M - 5, top + 2.4, 4.4, 4.4);
        if (d.sets) {
          this.text(dose(d), x, top + 10.4, { size: 10.5, bold: true, ink: BLUE });
          this.text(`Say: ${d.coaching_cue}`, x, top + 14.8, { size: 9, width: W - M - x });
          this.text(`Look at: ${d.look_for[0]}`, x, top + 18.8, { size: 9, ink: SOFT, width: W - M - x });
          if (d.lesson) this.text('Open this drill in 3D', x, top + 23.2, { size: 8.5, ink: BLUE, link: origin + lessonLink(d.lesson) });
        } else {
          this.text(`${d.setup}${d.safety ? ` ${d.safety}` : ''}`, x, top + 11, { size: 9.5, ink: SOFT, width: W - M - x });
        }
        this.y = top + tall;
      });
      this.y += 2.5;
    });
    if (plan.modifications?.length) {
      this.room(14 + plan.modifications.length * 5.5);
      this.text('Who does something different', M, this.y + 2, { size: 12, bold: true });
      this.y += 8;
      plan.modifications.forEach(m => {
        this.y += this.text(`${m.athlete_name}: ${m.modification}`, M, this.y, { size: 9.5, width: W - 2 * M }) + 1.6;
      });
    }
  }
}

/** One session on paper: every drill with its picture, sets, reps and rest, a box to tick and a link to the 3D. */
export async function sessionPdf(plan, { academy = '', origin = window.location.origin } = {}) {
  const { jsPDF } = await import('jspdf');
  const s = new Sheet(jsPDF, academy);
  s.head(plan.session_title, `${LEVEL_NAMES[plan.level]}  |  ${minutesOf(plan)} minutes  |  Date: ______________`);
  s.session(plan, await pictures([plan]), origin);
  s.foot();
  return s.doc;
}

/** A week on paper: one page to pin up, then every day on its own page. */
export async function weekPdf(week, { academy = '', origin = window.location.origin } = {}) {
  const { jsPDF } = await import('jspdf');
  const s = new Sheet(jsPDF, academy), { doc } = s;
  const shots = await pictures(week.days.flatMap(d => d.sessions));
  s.head('Week plan', `${LEVEL_NAMES[week.level]}  |  Week of: ______________`);
  week.days.forEach(d => {
    const top = s.y;
    doc.setDrawColor(...LINE).setLineWidth(0.25).line(M, top, W - M, top);
    s.text(d.day, M, top + 7, { size: 12.5, bold: true });
    if (d.race) s.text('Race', M, top + 12.5, { size: 10, bold: true, ink: CORAL });
    let y = top + 7;
    if (!d.sessions.length) y += s.text(d.race ? 'Race day' : 'Rest', M + 34, y, { size: 10.5, ink: SOFT });
    d.sessions.forEach(p => {
      s.text(`${minutesOf(p)} min`, W - M, y, { size: 10.5, bold: true, align: 'right' });
      y += s.text(p.session_title, M + 34, y, { size: 11, bold: true, width: W - 2 * M - 52 }) + 0.8;
      y += s.text(p.blocks.flatMap(b => b.drills.filter(shows).map(x => x.name)).join(', '), M + 34, y, { size: 9, ink: SOFT, width: W - 2 * M - 40 }) + 3;
    });
    s.y = Math.max(y + 1, top + 17);
  });
  s.y += s.text(week.note, M, s.y + 5, { size: 10, width: W - 2 * M });
  week.days.filter(d => d.sessions.length).forEach(d => {
    d.sessions.forEach((p, i) => {
      s.page();
      s.head(`${d.day}: ${p.session_title}`, `${LEVEL_NAMES[p.level]}  |  ${minutesOf(p)} minutes${d.sessions.length > 1 ? `  |  Part ${i + 1} of ${d.sessions.length}` : ''}`);
      s.session(p, shots, origin);
    });
  });
  s.foot();
  return doc;
}
