-- One row per finished run. Nothing in here points to a person or a device: no name, no address, only the day.
CREATE TABLE IF NOT EXISTS runs (
	id TEXT PRIMARY KEY,      -- random per run, so that a run sent twice counts once
	day TEXT NOT NULL,
	kind TEXT NOT NULL,
	track TEXT NOT NULL,
	class TEXT NOT NULL,
	car TEXT NOT NULL,
	time REAL NOT NULL,
	splits TEXT NOT NULL,     -- JSON list of seconds
	try INTEGER NOT NULL,     -- how many starts on this track so far
	stage INTEGER NOT NULL,   -- stage of a championship, 0 = single run
	place INTEGER NOT NULL,   -- rally cross only, else 0
	assist INTEGER NOT NULL,
	touch INTEGER NOT NULL,
	version TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS runs_by_track ON runs (track, class);
-- Runs per day, to stop a flood before it fills the database.
CREATE TABLE IF NOT EXISTS days (day TEXT PRIMARY KEY, n INTEGER NOT NULL);
