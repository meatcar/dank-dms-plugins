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

test("SafeLinks, nested wrappers, and HTML attributes resolve locally", () => {
  for (const description of [
    "https://nam09.safelinks.protection.outlook.com/?url=https%3A%2F%2Fmeet.google.com%2Fabq-cdef-ghi%3Fauthuser%3D1%23check-in&data=synthetic",
    "https://google.com/url?url=https%3A%2F%2Fnam09.safelinks.protection.outlook.com%2F%3Furl%3Dhttps%253A%252F%252Fmeet.google.com%252Fabq-cdef-ghi%253Fauthuser%253D1%2523check-in%26data%3Dsynthetic",
    '<a href="https://nam09.safelinks.protection.outlook.com/?data=synthetic&amp;url=https%3A%2F%2Fmeet.google.com%2Fabq-cdef-ghi%3Fauthuser%3D1%23check-in&amp;reserved=0">Synthetic planning call</a>',
  ]) {
    const result = agenda.findLink({ description }, keywords);
    assert.equal(result.url, "https://meet.google.com/abq-cdef-ghi?authuser=1#check-in");
    assert.equal(result.meeting, true);
  }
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

test("Google redirects preserve encoded Zoom passcodes and fragments", () => {
  const result = agenda.findLink(
    {
      description:
        "Join https://www.google.com/url?q=https%3A%2F%2Fus04web.zoom.us%2Fj%2F987654321%3Fpwd%3Da%252Fb%252Bc%26from%3Dinvite%23session%2F2&sa=D",
    },
    keywords,
  );
  assert.equal(
    result.url,
    "https://us04web.zoom.us/j/987654321?pwd=a%2Fb%2Bc&from=invite#session/2",
  );
  assert.equal(result.meeting, true);
});

test("a compatible password-bearing Zoom link replaces only the same meeting", () => {
  const result = agenda.findLink(
    {
      url: "https://US04WEB.ZOOM.US/j/987654321/?from=invite#session/2",
      location: "https://zoom.us/j/222333444?pwd=longer-other-room-password",
      description: "https://us04web.zoom.us/j/987654321?pwd=a%2Fb%2Bc&from=invite#session/2",
    },
    keywords,
  );
  assert.equal(
    result.url,
    "https://us04web.zoom.us/j/987654321?pwd=a%2Fb%2Bc&from=invite#session/2",
  );
  assert.equal(result.meeting, true);
});

test("URL query and fragment punctuation is data, not invitation punctuation", () => {
  for (const description of [
    "https://zoom.us/j/987654321?pwd=a+b%2Fc!.,;)",
    "https://zoom.us/j/987654321?pwd=a+b%2Fc#session!?",
    "https://zoom.us/j/987654321?pwd=a&amp;b",
  ]) {
    assert.equal(agenda.findLink({ description }, keywords).url, description);
  }
  assert.equal(
    agenda.findLink(
      {
        description:
          '<a href="https://zoom.us/j/987654321?pwd=a%2Fb&amp;from=invite#session!?">Join</a>',
      },
      keywords,
    ).url,
    "https://zoom.us/j/987654321?pwd=a%2Fb&from=invite#session!?",
  );
});

test("wrapper host boundaries reject spoofing and userinfo", () => {
  for (const url of [
    "https://google.com.example.org/url?q=https%3A%2F%2Fzoom.us%2Fj%2F987654321",
    "https://example.org/url?q=https%3A%2F%2Fzoom.us%2Fj%2F987654321",
    "https://www.google.com@evil.example/url?q=https%3A%2F%2Fzoom.us%2Fj%2F987654321",
    "https://nam09.safelinks.protection.outlook.com.example.org/?url=https%3A%2F%2Fzoom.us%2Fj%2F987654321",
    "https://alice@nam09.safelinks.protection.outlook.com/?url=https%3A%2F%2Fzoom.us%2Fj%2F987654321",
  ]) {
    const result = agenda.findLink({ url }, keywords);
    assert.equal(result.url, url);
    assert.equal(result.meeting, false);
  }
});

test("invitation scan limits skip whole candidates and preserve field priority", () => {
  const meeting = "https://meet.google.com/abc-defg-hij";
  const maxUrl = "https://zoom.us/j/987654321?pwd=" + "a".repeat(8160);
  assert.equal(maxUrl.length, 8192);
  assert.equal(agenda.findLink({ url: maxUrl }, keywords).url, maxUrl);
  assert.equal(agenda.findLink({ url: maxUrl + "a", location: meeting }, keywords).url, meeting);
  assert.equal(
    agenda.findLink({ url: " ".repeat(65536 - meeting.length) + meeting }, keywords).url,
    meeting,
  );
  assert.equal(
    agenda.findLink(
      {
        url: " ".repeat(65520) + "https://zoom.us/j/987654321?pwd=not-a-partial-link",
        location: meeting,
      },
      keywords,
    ).url,
    meeting,
  );
  assert.equal(agenda.findLink({ description: " ".repeat(65536) + meeting }, keywords).url, "");
  const ordinary = "https://example.org/details";
  assert.equal(
    agenda.findLink({ url: (ordinary + " ").repeat(127), location: meeting }, keywords).url,
    meeting,
  );
  const capped = agenda.findLink(
    { url: (ordinary + " ").repeat(128), location: meeting },
    keywords,
  );
  assert.equal(capped.url, ordinary);
  assert.equal(capped.meeting, false);
});

for (const [preferred, candidate] of [
  ["https://zoom.us/j/987654321", "https://zoom.us/j/222333444?pwd=other-room-long-password"],
  ["https://zoom.us/j/987654321", "https://us04web.zoom.us/j/987654321?pwd=different-host"],
  ["https://zoom.us/j/987654321?pwd=first", "https://zoom.us/j/987654321?pwd=conflicting-password"],
  ["https://zoom.us/j/987654321?pwd=first", "https://zoom.us/j/987654321?pwd=first&extra=longer"],
  ["https://zoom.us/j/987654321#from-invite", "https://zoom.us/j/987654321?pwd=secret#different"],
  ["https://zoom.us/j/987654321#from-invite", "https://zoom.us/j/987654321?pwd=secret"],
  ["https://zoom.us/j/987654321?from=invite", "https://zoom.us/j/987654321?pwd=secret&from=other"],
  ["https://zoom.us/j/987654321?from=invite", "https://zoom.us/j/987654321?pwd=secret"],
  [
    "https://zoom.us/j/987654321?from=invite",
    "https://zoom.us/j/987654321?from=invite&from=other&pwd=secret",
  ],
  ["https://zoom.us/j/987654321", "https://zoom.us/j/987654321?pwd=first&pwd=second"],
  ["https://zoom.us/j/987654321", "https://zoom.us/j/987654321?pwd="],
  ["https://zoom.us/j/987654321", "https://zoom.us/j/987654321?pwd"],
  ["https://zoom.us/j/987654321", "https://zoom.us/j/987654321?context=longer-without-password"],
  ["https://meet.google.com/abc-defg-hij", "https://zoom.us/j/987654321?pwd=longer"],
]) {
  test(`preferred meeting survives incompatible candidate: ${candidate}`, () => {
    const result = agenda.findLink({ url: preferred, description: candidate }, keywords);
    assert.equal(result.url, preferred);
    assert.equal(result.meeting, true);
  });
}

test("source and position order also apply to wrapped and custom links", () => {
  const wrapped =
    "https://google.com/url?q=https%3A%2F%2Fzoom.us%2Fj%2F987654321%3Fpwd%3Da%252Fb%252Bc";
  assert.equal(
    agenda.findLink(
      { description: wrapped + " https://zoom.us/j/987654321?pwd=conflict" },
      keywords,
    ).url,
    "https://zoom.us/j/987654321?pwd=a%2Fb%2Bc",
  );
  assert.equal(
    agenda.findLink({ url: "https://example.org/Room", location: wrapped }, ["/Room"]).url,
    "https://example.org/Room",
  );
  assert.equal(agenda.findLink({ url: "https://example.org/Room" }, ["/room"]).meeting, false);
  const disabled = agenda.findLink({ url: wrapped }, []);
  assert.equal(disabled.url, "https://zoom.us/j/987654321?pwd=a%2Fb%2Bc");
  assert.equal(disabled.meeting, false);
});

test("bad wrapper targets cannot block later valid candidates", () => {
  for (const invalid of [
    "https://google.com/url?q=javascript%3Aalert%281%29",
    "https://google.com/url?url=file%3A%2F%2F%2Ftmp%2Fmeeting",
    "https://google.com/url?q=%E0%A4%A",
    "https://google.com/url?q=https%3A%2F%2Fzoom.us%2Fj%2F987654321%3Fpwd%3D%25ZZ",
    "https://google.com/url?q=%252F%252Fzoom.us%252Fj%252F987654321",
    "https://google.com/url?target=https%3A%2F%2Fzoom.us%2Fj%2F987654321",
    "https://safelinks.protection.outlook.com/?q=https%3A%2F%2Fzoom.us%2Fj%2F987654321",
    "https://google.com/url?q=https%3A%2F%2Fgoogle.com%2Furl",
  ]) {
    const result = agenda.findLink(
      {
        description:
          invalid + " https://google.com/url?q=https%3A%2F%2Fmeet.google.com%2Fabc-defg-hij",
      },
      keywords,
    );
    assert.equal(result.url, "https://meet.google.com/abc-defg-hij");
    assert.equal(result.meeting, true);
  }
});

test("three wrapper layers resolve, a fourth layer is skipped", () => {
  const wrap = (target) => "https://google.com/url?q=" + encodeURIComponent(target);
  const threeLayers = wrap(wrap(wrap("https://zoom.us/j/987654321?pwd=a%2Fb%2Bc#session/2")));
  assert.equal(
    agenda.findLink({ url: threeLayers }, keywords).url,
    "https://zoom.us/j/987654321?pwd=a%2Fb%2Bc#session/2",
  );
  const tooDeep = agenda.findLink({ url: wrap(threeLayers) }, keywords);
  assert.equal(tooDeep.url, "");
  assert.equal(tooDeep.meeting, false);
});

test("wrapped ordinary destinations keep fallback and strict join-path checks", () => {
  const result = agenda.findLink(
    {
      url: "https://google.com/url?q=https%3A%2F%2Fzoom.us%2Frec%2Fshare%2Fsynthetic%23chapter",
      description: "https://example.org/later",
    },
    keywords,
  );
  assert.equal(result.url, "https://zoom.us/rec/share/synthetic#chapter");
  assert.equal(result.meeting, false);
});

test("angle-delimited plain links do not become HTML attributes", () => {
  const result = agenda.findLink(
    { description: "Join <https://zoom.us/j/987654321?pwd=a&amp;b>" },
    keywords,
  );
  assert.equal(result.url, "https://zoom.us/j/987654321?pwd=a&amp;b");
});

test("synthetic reminders and browser arguments retain normalized destinations", () => {
  const now = new Date("2026-10-05T16:00:00Z");
  const events = [
    {
      id: "synthetic-zoom",
      url: "https://zoom.us/j/987654321",
      description:
        "https://google.com/url?q=https%3A%2F%2Fzoom.us%2Fj%2F987654321%3Fpwd%3Da%252Fb%252Bc%23session%2F2",
    },
    {
      id: "synthetic-meet",
      location:
        "https://nam09.safelinks.protection.outlook.com/?url=https%3A%2F%2Fmeet.google.com%2Fabq-cdef-ghi%3Fauthuser%3D1%23check-in&data=synthetic",
    },
    {
      id: "synthetic-recording",
      url: "https://google.com/url?q=https%3A%2F%2Fzoom.us%2Frec%2Fshare%2Fsynthetic",
    },
  ].map((event) => ({
    ...event,
    start: new Date("2026-10-05T16:04:00Z"),
    end: new Date("2026-10-05T16:45:00Z"),
  }));
  const plan = agenda.planCallReminders(events, now, 5, keywords, {});
  assert.deepEqual(
    Array.from(plan.due, (ev) => ev.id),
    ["synthetic-zoom", "synthetic-meet"],
  );
  assert.deepEqual(
    Array.from(plan.due, (ev) =>
      Array.from(agenda.browserArgs("record-open --synthetic", agenda.findLink(ev, keywords).url)),
    ),
    [
      ["record-open", "--synthetic", "https://zoom.us/j/987654321?pwd=a%2Fb%2Bc#session/2"],
      ["record-open", "--synthetic", "https://meet.google.com/abq-cdef-ghi?authuser=1#check-in"],
    ],
  );
  assert.equal(agenda.planCallReminders(events, now, 5, [], {}).due.length, 0);
});
