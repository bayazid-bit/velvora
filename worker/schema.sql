CREATE TABLE IF NOT EXISTS ev (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  t INTEGER NOT NULL,
  vid TEXT, sid TEXT,
  type TEXT NOT NULL,
  name TEXT, path TEXT, ref TEXT, utm TEXT,
  ip TEXT, country TEXT, city TEXT, asn TEXT,
  ua TEXT, browser TEXT, os TEXT, device TEXT,
  bot INTEGER DEFAULT 0,
  lang TEXT, tz TEXT, sw INTEGER, sh INTEGER, val INTEGER
);
CREATE INDEX IF NOT EXISTS ev_t ON ev(t);
