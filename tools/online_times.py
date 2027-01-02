"""Compares the shared run times with the medal times of the game.

python tools/online_times.py              asks the database (needs: npx wrangler login)
python tools/online_times.py runs.json    takes a saved answer of wrangler instead
"""
import json, math, os, re, statistics, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASSES = ["C", "B", "B+", "A", "S", "E", "P"]
TOO_FAST = 0.8  # of the gold time: nobody drives that, somebody typed it
CHANGED = dict.fromkeys(["erntestrasse", "huegelland", "muehlenwinkel", "sonnwend", "farnpfad", "monsunpiste", "schlammgraben", "donnerwald", "duenenweg",
                         "salzpfanne", "schlangenschlucht", "samum", "winterdorf", "polarnacht"], 1798895216) | dict.fromkeys(["duenenmeer", "salzsee", "felsental", "oasennacht"], 1798904067)  # course changed: older game versions do not count
FEW = 10  # below this a suggestion would be guesswork


def table(src, name):
    body = re.search(r"const %s\b[^{]*\{(.*?)\n\}" % name, src, re.S)[1]
    return {m[1]: json.loads(m[2]) for m in re.finditer(r'"(\w+)": (\[[^\]]*\]|[\d.]+)', body)}


def medals():
    src = open(os.path.join(ROOT, "scripts", "rally_progress.gd"), encoding="utf8").read()
    best, driven, driven_c, desert = (table(src, n) for n in ("BEST", "DRIVEN", "DRIVEN_C", "DESERT_BEST"))
    other = json.loads(re.search(r"const NOT_DRIVEN[^=]*= (\[[^\]]*\])", src)[1])  # stages without runs of a real player; class C
    pace = json.loads(re.search(r"const MEDAL_PACE[^=]*= (\[[^\]]*\])", src)[1])
    up = lambda x: math.ceil(x * 2) / 2

    def goals(t, c):
        if t in desert:
            return [up(desert[t] * p) for p in pace]
        if t not in best or c not in CLASSES:
            return None
        return [up(best[t][CLASSES.index(c)] * (driven_c.get(t, other[1]) if c == "C" else driven.get(t, other[0])) * p) for p in pace]
    return goals


def rows():
    if len(sys.argv) > 1:
        text = open(sys.argv[1], encoding="utf8").read()
    else:
        sql = "SELECT track, class, car, time, try, touch, assist, version FROM runs WHERE kind != 'cross'"
        cmd = ["npx.cmd" if os.name == "nt" else "npx", "wrangler", "d1", "execute", "turbo-gravel", "--remote", "--json", "--command", sql]
        text = subprocess.run(cmd, cwd=os.path.join(ROOT, "server"), capture_output=True, text=True, encoding="utf8", check=True).stdout
    return json.loads(text[text.index("["):])[0]["results"]


def built(version):
    head = str(version).split("|")[0]
    return int(head) if head.isdigit() else 0


def main():
    sys.stdout.reconfigure(encoding="utf8")
    goals, groups, odd, old = medals(), {}, 0, 0
    for r in rows():
        g = goals(r["track"], r["class"])
        if built(r.get("version")) < CHANGED.get(r["track"], 0):
            old += 1
        elif g is None or r["time"] < g[2] * TOO_FAST:
            odd += 1
        else:
            groups.setdefault((r["track"], r["class"]), []).append(r)
    print(f"{'Strecke':19}{'Kl.':4}{'n':>4}{'schnell':>9}{'Mitte':>8}{'Gold':>7}{'Gold %':>8}{'Silber %':>9}{'Bronze %':>9}")
    for (t, c), rs in sorted(groups.items()):
        g, times = goals(t, c), sorted(r["time"] for r in rs)
        share = lambda goal: 100 * sum(x <= goal for x in times) / len(times)
        fast = times[max(0, math.ceil(len(times) * 0.1) - 1)]  # the best tenth, not the single best
        print(f"{t:19}{c:4}{len(times):4}{fast:9.2f}{statistics.median(times):8.2f}{g[2]:7.1f}{share(g[2]):8.0f}{share(g[1]):9.0f}{share(g[0]):9.0f}" + ("" if len(times) >= FEW else "   wenig Daten"))
    print(f"{sum(map(len, groups.values()))} Fahrten, {odd} unglaubwürdige oder unbekannte und {old} von früheren Streckenfassungen weggelassen")


if __name__ == "__main__":
    main()
