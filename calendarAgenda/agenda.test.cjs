const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const { test } = require("node:test");

const agenda = vm.createContext({});
vm.runInContext(fs.readFileSync(`${__dirname}/agenda.js`, "utf8"), agenda);
const keywords = agenda.parseKeywords(agenda.DEFAULT_KEYWORDS);

for (const url of [
  "https://support.zoom.us/article/123",
  "https://zoom.us/rec/share/abc",
  "https://zoom.us",
  "https://example.com/?ref=meet.google.com",
  "https://zoom.us.example.com/j/123456789",
  "https://zoom.us@example.com/j/123456789",
  "https://teams.microsoft.com/l/channel/abc",
  "https://teams.microsoft.com/",
  "https://meet.google.com/landing",
  "https://webex.com/downloads",
  "https://whereby.com/",
  "https://whereby.com/information/pricing",
  "https://meet.jit.si/",
]) {
  test(`ordinary link is not a call: ${url}`, () => {
    const result = agenda.findLink({ description: url }, keywords);
    assert.equal(result.meeting, false);
    assert.equal(result.url, url);
  });
}

for (const url of [
  "https://meet.google.com/abc-defg-hij?authuser=1",
  "https://meet.google.com/lookup/team",
  "https://us02web.zoom.us/j/123456789?pwd=example",
  "https://zoom.us/my/team.room",
  "https://ZOOM.US/j/123456789",
  "https://teams.microsoft.com/l/meetup-join/19%3ameeting_abc/0?context=example",
  "https://teams.microsoft.com/meet/123456789?p=example",
  "https://teams.live.com/meet/123456789?p=example",
  "https://company.webex.com/meet/person",
  "https://company.webex.com/join/person",
  "https://company.webex.com/company/j.php?MTID=m123abc",
  "https://meet.jit.si/TeamRoom",
  "https://whereby.com/team-room",
]) {
  for (const field of ["url", "location", "description"]) {
    test(`join link in ${field}: ${url}`, () => {
      const result = agenda.findLink({ [field]: `Join (${url}).` }, keywords);
      assert.equal(result.meeting, true);
      assert.equal(result.url, url);
    });
  }
}

test("join link takes priority over ordinary links", () => {
  const result = agenda.findLink(
    { url: "https://zoom.us/rec/share/abc", description: "https://meet.google.com/abc-defg-hij" },
    keywords,
  );
  assert.equal(result.url, "https://meet.google.com/abc-defg-hij");
  assert.equal(result.meeting, true);
});

test("custom keywords remain opt-in URL fragments; empty keywords disable calls", () => {
  const event = { url: "https://video.example.com/room/team" };
  assert.equal(agenda.findLink(event, ["example.com/room"]).meeting, true);
  assert.equal(agenda.findLink(event, []).meeting, false);
  assert.equal(agenda.findLink({}, keywords).url, "");
});

test("only join links produce call reminders", () => {
  const now = new Date("2026-09-07T12:00:00Z");
  const events = ["https://zoom.us/rec/share/abc", "https://zoom.us/j/123456789"].map(
    (url, id) => ({
      id,
      url,
      start: new Date("2026-09-07T12:01:00Z"),
      end: new Date("2026-09-07T12:30:00Z"),
    }),
  );
  const plan = agenda.planCallReminders(events, now, 5, keywords, {});
  assert.equal(plan.due.length, 1);
  assert.equal(plan.due[0].url, events[1].url);
});

test("notification Join resolves current occurrence data instead of the dispatched URL", () => {
  const event = {
    id: 0,
    title: "Original title",
    url: "https://zoom.us/j/123456789",
    start: new Date("2026-09-07T23:58:00Z"),
    end: new Date("2026-09-08T00:30:00Z"),
  };
  const key = agenda.occurrenceKey(event);
  const now = new Date("2026-09-08T00:05:00Z");
  const updated = {
    ...event,
    title: "Updated title",
    url: "https://meet.google.com/abc-defg-hij",
    end: new Date("2026-09-08T00:40:00Z"),
  };
  assert.equal(agenda.reminderJoinUrl([updated], key, now, keywords), updated.url);
  assert.equal(agenda.reminderJoinUrl([updated], key, event.end, keywords), updated.url);
  assert.equal(agenda.reminderJoinUrl([updated], key, now, []), "");
  assert.equal(agenda.reminderJoinUrl([], key, now, keywords), "");
  for (const change of [
    { start: new Date("2026-09-08T00:10:00Z") },
    { id: "0" },
    { end: now },
    { allDay: true },
    { isMultiDay: true },
    { url: "https://zoom.us/rec/share/recording" },
  ]) {
    assert.equal(agenda.reminderJoinUrl([{ ...updated, ...change }], key, now, keywords), "");
  }
});

test("upcoming view keeps ongoing events and the next cluster across midnight", () => {
  const now = new Date("2026-10-21T23:50:00Z");
  const event = (id, start, end, extra = {}) => ({
    id,
    title: id,
    start: new Date(start),
    end: new Date(end),
    ...extra,
  });
  const ongoing = event("ongoing", "2026-10-21T23:35:00Z", "2026-10-22T00:20:00Z");
  const next = event("next", "2026-10-21T23:59:00Z", "2026-10-22T00:30:00Z");
  const events = [
    event("outside cluster", "2026-10-22T00:15:00Z", "2026-10-22T00:45:00Z"),
    event("cluster edge", "2026-10-22T00:14:00Z", "2026-10-22T00:44:00Z"),
    event("ended", "2026-10-21T23:00:00Z", now),
    event("all day", "2026-10-21T00:00:00Z", "2026-10-22T00:00:00Z", { allDay: true }),
    { ...next, id: "busy", title: "Busy" },
    next,
    ongoing,
    ongoing,
  ];
  const result = agenda.upcomingEvents(events, now, {
    lookaheadHours: 1,
    clusterMinutes: 15,
    hiddenDuplicateTitles: "busy",
  });
  assert.deepEqual(
    Array.from(result, (ev) => ev.id),
    ["ongoing", "next", "cluster edge"],
  );
});

test("upcoming lookahead is inclusive and duplicate rules do not hide sole events", () => {
  const now = new Date("2026-10-21T12:00:00Z");
  const event = {
    id: "busy",
    title: "Busy",
    url: "https://notion.so/calendar",
    start: new Date("2026-10-21T13:00:00Z"),
    end: new Date("2026-10-21T14:00:00Z"),
  };
  const settings = { lookaheadHours: 1, hiddenDuplicateUrlKeywords: "notion.so" };
  assert.equal(agenda.upcomingEvents([event], now, settings).length, 1);
  assert.equal(
    agenda.upcomingEvents([{ ...event, start: new Date("2026-10-21T13:00:01Z") }], now, settings)
      .length,
    0,
  );
  assert.equal(agenda.upcomingEvents([], now, settings).length, 0);
  const actual = { ...event, id: "actual", url: "https://meet.google.com/abc-defg-hij" };
  assert.deepEqual(
    Array.from(agenda.upcomingEvents([event, actual], now, settings), (ev) => ev.id),
    ["actual"],
  );
});

test("countdowns retain minute precision and optionally mark ongoing events", () => {
  const now = new Date("2026-10-21T12:00:00Z");
  const ev = { start: new Date("2026-10-21T13:02:00Z") };
  assert.deepEqual(Array.from(agenda.countdownParts(ev, now)), ["1h", "2m"]);
  assert.equal(agenda.relativeLabel(ev, now, true, "long"), "in 1 hour 2 minutes");
  assert.equal(agenda.relativeLabel(ev, now, true, "short"), "in 1 hr 2 min");
  ev.start = new Date("2026-10-21T12:15:00Z");
  assert.equal(agenda.relativeLabel(ev, now, true, "long"), "in 15 minutes");
  assert.equal(agenda.relativeLabel(ev, now, true, "short"), "in 15 min");
  ev.start = new Date("2026-10-21T12:01:00Z");
  assert.equal(agenda.relativeLabel(ev, now, true, "long"), "in 1 minute");
  ev.start = new Date("2026-10-21T10:59:00Z");
  assert.equal(agenda.relativeLabel(ev, now, true), "1h 1m ago");
  assert.equal(agenda.relativeLabel(ev, now, false), "1h 1m");
  assert.equal(agenda.relativeLabel(ev, now, true, "long"), "1 hour 1 minute ago");
  assert.equal(agenda.relativeLabel(ev, now, false, "long"), "1 hour 1 minute");
  ev.start = now;
  assert.equal(agenda.relativeLabel(ev, now, true), "now");
  assert.equal(agenda.relativeLabel(ev, now, true, "long"), "now");
});
