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

var JOIN_PATHS = {
  "meet.google.com": /^\/(?:[a-z]{3}-[a-z]{4}-[a-z]{3}|lookup\/[^/?#]+)\/?$/,
  "zoom.us": /^\/(?:j\/\d+|my\/[^/?#]+|wc\/\d+\/join)\/?$/,
  "teams.microsoft.com": /^\/(?:l\/meetup-join\/[^/?#]+\/\d+|meet\/\d+)\/?$/,
  "teams.live.com": /^\/meet\/\d+\/?$/,
  "webex.com": /^\/(?:meet\/[^/?#]+|join\/[^/?#]+)\/?$/,
  "meet.jit.si": /^\/[^/?#]+\/?$/,
  "whereby.com": /^\/[^/?#]+\/?$/,
};

function isMeetingUrl(url, keyword) {
  const provider = keyword.toLowerCase();
  if (!Object.prototype.hasOwnProperty.call(JOIN_PATHS, provider)) return url.includes(keyword);

  const parts = url.match(/^https?:\/\/([^/?#]+)([^?#]*)(\?[^#]*)?(?:#.*)?$/i);
  if (!parts) return false;
  const host = parts[1].toLowerCase().replace(/:\d+$/, "");
  const subdomains = provider === "zoom.us" || provider === "webex.com";
  if (host !== provider && !(subdomains && host.endsWith("." + provider))) return false;
  if (parts[1].includes("@")) return false;

  if (provider === "webex.com" && /^\/(?:[^/]+\/)?j\.php$/.test(parts[2]))
    return /[?&]MTID=[^&#]+/i.test(parts[3] || "");
  return JOIN_PATHS[provider].test(parts[2]);
}

function findLink(ev, keywords) {
  const hay = [ev.url, ev.location, ev.description].join(" ");
  const urls = hay.match(URL_RE) || [];
  for (const u of urls) {
    const url = cleanUrl(u);
    if (keywords.some((k) => isMeetingUrl(url, k))) return { url, meeting: true };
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

function upcomingEvents(events, now, settings) {
  const nowMs = now.getTime();
  const horizon = nowMs + (settings.lookaheadHours ?? 12) * 3600000;
  const titles = parseKeywords(settings.hiddenDuplicateTitles).map((s) => s.toLowerCase());
  const urls = parseKeywords(settings.hiddenDuplicateUrlKeywords).map((s) => s.toLowerCase());
  const matches = (ev) =>
    titles.includes(
      String(ev.title || "")
        .trim()
        .toLowerCase(),
    ) ||
    urls.some((s) =>
      String(ev.url || "")
        .toLowerCase()
        .includes(s),
    );
  const seen = new Set();
  const candidates = events.filter((ev) => {
    if (ev.allDay || ev.isMultiDay || ev.end.getTime() <= nowMs || ev.start.getTime() > horizon)
      return false;
    const key = occurrenceKey(ev);
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
  const represented = new Set(
    candidates
      .filter((ev) => !matches(ev))
      .map((ev) => ev.start.getTime() + "_" + ev.end.getTime()),
  );
  const visible = candidates
    .filter((ev) => !matches(ev) || !represented.has(ev.start.getTime() + "_" + ev.end.getTime()))
    .sort((a, b) => a.start.getTime() - b.start.getTime());
  const next = visible.find((ev) => ev.start.getTime() > nowMs);
  const clusterEnd = next ? next.start.getTime() + (settings.clusterMinutes ?? 15) * 60000 : nowMs;
  return visible.filter((ev) => ev.start.getTime() <= clusterEnd);
}

function countdownParts(ev, now) {
  const minutes = Math.round((ev.start.getTime() - now.getTime()) / 60000);
  if (minutes === 0) return ["now"];
  const absolute = Math.abs(minutes);
  if (absolute < 60) return [absolute + "m"];
  const parts = [Math.floor(absolute / 60) + "h"];
  if (absolute % 60) parts.push((absolute % 60) + "m");
  return parts;
}

function relativeLabel(ev, now, showAgo, style) {
  const parts = countdownParts(ev, now);
  if (parts[0] === "now") return "now";
  const expanded = style === "long" || style === "short";
  const label = expanded
    ? parts
        .map((part) => {
          const value = parseInt(part, 10);
          const unit = part.endsWith("h") ? "hour" : "minute";
          return (
            value +
            " " +
            (style === "short" ? (unit === "hour" ? "hr" : "min") : unit + (value === 1 ? "" : "s"))
          );
        })
        .join(" ")
    : parts.join(" ");
  if (ev.start.getTime() > now.getTime()) return (expanded ? "in " : "") + label;
  return label + (showAgo ? " ago" : "");
}

function occurrenceKey(ev) {
  return JSON.stringify([
    ev.id === undefined || ev.id === null ? ev.title : ev.id,
    ev.start.getTime(),
  ]);
}

function reminderJoinUrl(events, key, now, keywords) {
  const ev = events.find((event) => occurrenceKey(event) === key);
  if (!ev || ev.allDay || ev.isMultiDay || ev.end.getTime() <= now.getTime()) return "";
  const link = findLink(ev, keywords);
  return link.meeting ? link.url : "";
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
