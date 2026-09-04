var DEFAULT_KEYWORDS =
  "meet.google.com, zoom.us, teams.microsoft.com, teams.live.com, webex.com, meet.jit.si, whereby.com";

function parseKeywords(str) {
  return String(str || "")
    .split(",")
    .map((s) => s.trim())
    .filter((s) => s.length > 0);
}

var URL_RE = /https?:\/\/[^\s"'<>\\]+/g;
var TRAILING_PUNCT_RE = /[),.;!?]+$/;

function cleanUrl(u) {
  return u.replace(TRAILING_PUNCT_RE, "");
}

function findLink(ev, keywords) {
  const hay = [ev.url, ev.location, ev.description].join(" ");
  const urls = hay.match(URL_RE) || [];
  for (const u of urls) {
    if (keywords.some((k) => u.includes(k))) return { url: cleanUrl(u), meeting: true };
  }
  return { url: urls.length > 0 ? cleanUrl(urls[0]) : "", meeting: false };
}

function normalizeColor(c) {
  const m = String(c || "").match(/^#([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$/);
  return m ? "#" + m[1] : "";
}

function browserArgs(command, url) {
  const parts = String(command || "")
    .trim()
    .split(/\s+/)
    .filter((p) => p.length > 0);
  if (parts.length === 0) parts.push("xdg-open");
  parts.push(url);
  return parts;
}

function fmtTime(d, use24h) {
  const m = d.getMinutes();
  const mm = (m < 10 ? "0" : "") + m;
  if (use24h) return d.getHours() + ":" + mm;
  const h12 = d.getHours() % 12 || 12;
  return h12 + ":" + mm + (d.getHours() < 12 ? "am" : "pm");
}

function durLabel(ev) {
  const mins = Math.round((ev.end.getTime() - ev.start.getTime()) / 60000);
  const h = Math.floor(mins / 60);
  const m = mins % 60;
  if (h === 0) return m + "m";
  return m === 0 ? h + "h" : h + "h" + m + "m";
}

function timeLabel(ev, use24h) {
  if (ev.allDay || ev.isMultiDay) return "All day";
  return fmtTime(ev.start, use24h) + " (" + durLabel(ev) + ")";
}

function agendaForDay(events, now) {
  const out = [];
  for (const ev of events) {
    if (!ev.allDay && !ev.isMultiDay && ev.end.getTime() <= now.getTime()) continue;
    out.push(ev);
  }
  out.sort((a, b) => {
    const aTimed = a.allDay || a.isMultiDay ? 0 : 1;
    const bTimed = b.allDay || b.isMultiDay ? 0 : 1;
    if (aTimed !== bTimed) return aTimed - bTimed;
    return a.start.getTime() - b.start.getTime();
  });
  return out;
}

function planCallReminders(events, now, leadMinutes, keywords, notified) {
  const due = [];
  const retained = {};
  let nextDelayMs = -1;
  const nowMs = now.getTime();

  for (const ev of events) {
    if (ev.allDay || ev.isMultiDay || !findLink(ev, keywords).meeting) continue;

    const startMs = ev.start.getTime();
    if (startMs <= nowMs) continue;

    const key = String(ev.id || ev.title) + "_" + startMs;
    if (notified[key] || retained[key]) {
      retained[key] = true;
      continue;
    }

    const delayMs = startMs - nowMs - leadMinutes * 60000;
    if (delayMs <= 0) {
      due.push(ev);
      retained[key] = true;
    } else if (nextDelayMs < 0 || delayMs < nextDelayMs) {
      nextDelayMs = delayMs;
    }
  }

  return { due, notified: retained, nextDelayMs };
}
