-- CLIPER schema v1
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS sources (
  id           INTEGER PRIMARY KEY,
  path         TEXT NOT NULL UNIQUE,
  title        TEXT NOT NULL,
  series       TEXT,
  episode      INTEGER,
  duration     REAL,
  fps          REAL,
  fps_str      TEXT,
  width        INTEGER,
  height       INTEGER,
  sar          REAL DEFAULT 1.0,
  has_audio    INTEGER DEFAULT 0,
  size_bytes   INTEGER,
  mtime        REAL,
  status       TEXT NOT NULL DEFAULT 'pending',   -- pending | indexing | ready | error
  error        TEXT,
  created_at   TEXT NOT NULL DEFAULT (datetime('now')),
  indexed_at   TEXT
);
CREATE INDEX IF NOT EXISTS ix_sources_series ON sources(series, episode);

CREATE TABLE IF NOT EXISTS scenes (
  id           INTEGER PRIMARY KEY,
  source_id    INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
  idx          INTEGER NOT NULL,
  start_frame  INTEGER NOT NULL,
  end_frame    INTEGER NOT NULL,            -- exclusive
  start        REAL NOT NULL,
  end          REAL NOT NULL,
  duration     REAL NOT NULL,
  motion       REAL NOT NULL DEFAULT 0,     -- mean abs frame diff, 0..1
  motion_pct   REAL NOT NULL DEFAULT 0,     -- percentile of motion inside its source, 0..1
  brightness   REAL NOT NULL DEFAULT 0,     -- 0..1
  audio_db     REAL,                        -- RMS dBFS of source audio
  focus_x      REAL NOT NULL DEFAULT 0.5,   -- mean horizontal interest center, 0..1
  samples      TEXT NOT NULL DEFAULT '[]',  -- JSON [[t_abs, focus_x, motion], ...]
  thumb        TEXT,
  tags         TEXT NOT NULL DEFAULT '',
  rating       INTEGER NOT NULL DEFAULT 0,
  UNIQUE(source_id, idx)
);
CREATE INDEX IF NOT EXISTS ix_scenes_source ON scenes(source_id, start);
CREATE INDEX IF NOT EXISTS ix_scenes_motion ON scenes(motion_pct);

CREATE TABLE IF NOT EXISTS tracks (
  id           INTEGER PRIMARY KEY,
  path         TEXT NOT NULL UNIQUE,
  title        TEXT NOT NULL,
  duration     REAL,
  tempo        REAL,
  beats        TEXT,                        -- JSON [t, ...]
  downbeats    TEXT,                        -- JSON [t, ...]
  energy       TEXT,                        -- JSON [e, ...] sampled every energy_hop seconds, 0..1
  energy_hop   REAL DEFAULT 0.05,
  size_bytes   INTEGER,
  mtime        REAL,
  status       TEXT NOT NULL DEFAULT 'pending',
  error        TEXT,
  created_at   TEXT NOT NULL DEFAULT (datetime('now')),
  analyzed_at  TEXT
);

-- Transcripts for either a source (dialogue) or a track (lyrics).
CREATE TABLE IF NOT EXISTS transcripts (
  id           INTEGER PRIMARY KEY,
  owner_kind   TEXT NOT NULL CHECK (owner_kind IN ('source','track')),
  owner_id     INTEGER NOT NULL,
  start        REAL NOT NULL,
  end          REAL NOT NULL,
  text         TEXT NOT NULL,
  words        TEXT NOT NULL DEFAULT '[]',  -- JSON [[start, end, word], ...]
  lang         TEXT
);
CREATE INDEX IF NOT EXISTS ix_transcripts_owner ON transcripts(owner_kind, owner_id, start);
CREATE VIRTUAL TABLE IF NOT EXISTS transcripts_fts USING fts5(text, content='transcripts', content_rowid='id');
CREATE TRIGGER IF NOT EXISTS transcripts_ai AFTER INSERT ON transcripts BEGIN
  INSERT INTO transcripts_fts(rowid, text) VALUES (new.id, new.text);
END;
CREATE TRIGGER IF NOT EXISTS transcripts_ad AFTER DELETE ON transcripts BEGIN
  INSERT INTO transcripts_fts(transcripts_fts, rowid, text) VALUES ('delete', old.id, old.text);
END;

-- User-marked ranges (in/out) on a source.
CREATE TABLE IF NOT EXISTS marks (
  id           INTEGER PRIMARY KEY,
  source_id    INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
  start        REAL NOT NULL,
  end          REAL NOT NULL,
  label        TEXT NOT NULL DEFAULT '',
  created_at   TEXT NOT NULL DEFAULT (datetime('now')),
  CHECK (end > start)
);

CREATE TABLE IF NOT EXISTS projects (
  id           INTEGER PRIMARY KEY,
  name         TEXT NOT NULL,
  track_id     INTEGER REFERENCES tracks(id) ON DELETE SET NULL,
  settings     TEXT NOT NULL DEFAULT '{}',  -- JSON, see montage.DEFAULT_SETTINGS
  created_at   TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at   TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS project_items (
  id           INTEGER PRIMARY KEY,
  project_id   INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  position     INTEGER NOT NULL,
  source_id    INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
  scene_id     INTEGER REFERENCES scenes(id) ON DELETE SET NULL,
  mark_id      INTEGER REFERENCES marks(id) ON DELETE SET NULL,
  start        REAL NOT NULL,
  end          REAL NOT NULL,
  CHECK (end > start)
);
CREATE INDEX IF NOT EXISTS ix_items_project ON project_items(project_id, position);

CREATE TABLE IF NOT EXISTS jobs (
  id           INTEGER PRIMARY KEY,
  kind         TEXT NOT NULL,               -- index_source | analyze_track | transcribe | render
  payload      TEXT NOT NULL DEFAULT '{}',
  dedupe_key   TEXT,
  priority     INTEGER NOT NULL DEFAULT 0,
  status       TEXT NOT NULL DEFAULT 'queued', -- queued | running | done | error | canceled
  progress     REAL NOT NULL DEFAULT 0,
  message      TEXT NOT NULL DEFAULT '',
  result       TEXT,
  error        TEXT,
  cancel       INTEGER NOT NULL DEFAULT 0,
  attempts     INTEGER NOT NULL DEFAULT 0,
  created_at   TEXT NOT NULL DEFAULT (datetime('now')),
  started_at   TEXT,
  finished_at  TEXT
);
CREATE INDEX IF NOT EXISTS ix_jobs_status ON jobs(status, priority DESC, id);
CREATE UNIQUE INDEX IF NOT EXISTS ux_jobs_dedupe ON jobs(dedupe_key) WHERE status IN ('queued','running');

CREATE TABLE IF NOT EXISTS renders (
  id           INTEGER PRIMARY KEY,
  project_id   INTEGER REFERENCES projects(id) ON DELETE SET NULL,
  job_id       INTEGER REFERENCES jobs(id) ON DELETE SET NULL,
  aspect       TEXT NOT NULL,
  path         TEXT NOT NULL,
  duration     REAL,
  width        INTEGER,
  height       INTEGER,
  plan         TEXT,                        -- JSON of the edit decision list
  created_at   TEXT NOT NULL DEFAULT (datetime('now'))
);

PRAGMA user_version = 1;
