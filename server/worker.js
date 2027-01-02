// Receives anonymous run times of TURBO GRAVEL (Cloudflare Worker with a D1 database).
// It can only take runs in. Nobody can read them from outside, see tools/online_times.py for that.
// The address of the sender is used for the rate limit in the moment of the request and is never stored.

const MAX_BYTES = 32768;
const MAX_RUNS = 30;
const MAX_PER_DAY = 5000;
const KINDS = ["rally", "cross", "hill", "desert", "city"];
const CLASSES = ["C", "B", "B+", "A", "S", "E", "W"]; // W: vehicles of the Wüstentour
const NAME = /^[a-z0-9_]{2,40}$/;

const num = (v, min, max) => typeof v === "number" && Number.isFinite(v) && v >= min && v <= max;
const int = (v, min, max) => Number.isInteger(v) && num(v, min, max);

/** The values for the table, or null if anything about the run is not plausible. */
export function check(r) {
	if (r === null || typeof r !== "object") return null;
	if (typeof r.id !== "string" || !/^[a-f0-9]{32}$/.test(r.id)) return null;
	if (!KINDS.includes(r.kind) || !CLASSES.includes(r.class)) return null;
	if (typeof r.track !== "string" || !NAME.test(r.track) || typeof r.car !== "string" || !NAME.test(r.car)) return null;
	if (!num(r.time, 10, 900)) return null;
	if (!Array.isArray(r.splits) || r.splits.length > 40) return null;
	let last = 0;
	for (const s of r.splits) {
		if (!num(s, last, r.time)) return null;
		last = s;
	}
	if (!int(r.try, 1, 100000) || !int(r.stage, 0, 20) || !int(r.place, 0, 20)) return null;
	if (typeof r.assist !== "boolean" || typeof r.touch !== "boolean") return null;
	if (typeof r.version !== "string" || !/^[0-9A-Za-z|._-]{0,40}$/.test(r.version)) return null;
	return [r.id, r.kind, r.track, r.class, r.car, Math.round(r.time * 100) / 100, JSON.stringify(r.splits), r.try, r.stage, r.place, +r.assist, +r.touch, r.version];
}

export default {
	async fetch(request, env) {
		const origin = request.headers.get("Origin");
		const known = origin === null || env.ORIGINS.split(" ").includes(origin); // the Android app has no origin
		const headers = { "Cache-Control": "no-store", "Vary": "Origin" };
		if (origin !== null && known) headers["Access-Control-Allow-Origin"] = origin;
		const answer = (status, body) => Response.json(body, { status, headers });

		if (new URL(request.url).pathname !== "/runs") return answer(404, { error: "not found" });
		if (!known) return answer(403, { error: "origin" });
		if (request.method === "OPTIONS") {
			return new Response(null, { status: 204, headers: { ...headers, "Access-Control-Allow-Methods": "POST", "Access-Control-Allow-Headers": "Content-Type", "Access-Control-Max-Age": "86400" } });
		}
		if (request.method !== "POST") return answer(405, { error: "method" });
		if (env.LIMIT) {
			const { success } = await env.LIMIT.limit({ key: request.headers.get("CF-Connecting-IP") ?? "none" });
			if (!success) return answer(429, { error: "slow down" });
		}
		if (Number(request.headers.get("Content-Length") ?? 0) > MAX_BYTES) return answer(413, { error: "too big" });
		const text = await request.text();
		if (text.length > MAX_BYTES) return answer(413, { error: "too big" });
		let runs;
		try {
			runs = JSON.parse(text).runs;
		} catch {
			return answer(400, { error: "json" });
		}
		if (!Array.isArray(runs) || runs.length < 1 || runs.length > MAX_RUNS) return answer(400, { error: "runs" });
		const good = runs.map(check).filter((r) => r !== null);
		if (good.length === 0) return answer(400, { error: "no valid run" });

		const day = new Date().toISOString().slice(0, 10);
		try {
			const today = await env.DB.prepare("INSERT INTO days (day, n) VALUES (?1, ?2) ON CONFLICT (day) DO UPDATE SET n = n + ?2 RETURNING n").bind(day, good.length).first("n");
			if (today > MAX_PER_DAY) return answer(503, { error: "full for today" });
			const insert = env.DB.prepare("INSERT OR IGNORE INTO runs (id, day, kind, track, class, car, time, splits, try, stage, place, assist, touch, version) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)");
			await env.DB.batch(good.map(([id, ...rest]) => insert.bind(id, day, ...rest)));
		} catch (e) {
			console.error("database", e.message);
			return answer(503, { error: "database" });
		}
		return answer(200, { stored: good.length });
	},
};
