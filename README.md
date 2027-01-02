# TURBO GRAVEL

Top-Down-3D-Renn- und Rallye-Spiel in **Godot 4.8** im ***Art of Rally*-Golden-Hour-Stil** — mit eigenen 3D-Modellen aus Blender, Motorklängen aus echten Aufnahmen ([Quellen](assets/sfx/QUELLEN.md)) und Multi-Touch-Steuerung für Web & Android.

## Spielmodi
- **Rallye** — vier Länder (Schweden, Wales, Marokko, Norwegen) mit je fünf Etappen von A nach B gegen die Uhr und den eigenen Geist, mit Co-Driver-Ansagen, Medaillen und einer Meisterschaft pro Land. In Meisterschaften bleiben Schäden am Auto, der Service zwischen den Etappen kostet Zeit.
- **Rallye-Cross** — vier Rundkurse gegen 3 KI-Fahrer in deiner Autoklasse, mit Sprüngen, Steilkurve, Schikanen und einer Pflicht-**Joker-Runde**.
- **Bergrennen** — vier Pässe, nur bergauf, Kurve auf Kurve mit Steinschlag, gegen die Uhr.
- **Wüstentour** — vier offene Etappen von Tor zu Tor mit freier Wegwahl, Dünen und fünf eigenen Fahrzeugen: Buggy, leichtes und schweres Motorrad, Geländewagen und Truck (`scripts/dune_track.gd`, Modelle aus `tools/make_desert.py`).
- **Stadtmeisterschaft** — fünf Etappen durch Lissabon, nur Asphalt, mit Schikanen aus Betonblöcken, Reifentoren, Slaloms und Plätzen mit Denkmal (`scripts/city_track.gd`).
- **Zufallsmodus** — neue Strecke bei jedem Start, von Checkpoint zu Checkpoint auf Zeit. Die **Tagesstrecke** ist an einem Datum für alle dieselbe.

**Strecken:** Breite und enge Abschnitte wechseln sich ab, stellenweise fehlt die Leitplanke. Dort stehen Zuschauer wie zu Zeiten der Gruppe B auf der Strecke und springen erst kurz vor dem Auto zur Seite. Brücken und enge Ortsdurchfahrten wechseln sich ab, Start und Ziel liegen an einem Servicepark oder in einem Dorf. Jedes Land hat eigene Häuser, Tiere und Klänge.

**Karriere:** Am Anfang ist die Rallye in Schweden frei. Jede neue Medaille bringt Münzen (Bronze 1, Silber 2, Gold 5 Punkte), in allen Modi. Im Menü **Freischaltungen** kaufst du damit weitere Modi, Länder und Autos (Preise in `scripts/career.gd`).

**Teststrecke:** PROBEFAHRT in der Werkstatt, mit jedem Auto, auch gesperrten. Vom Startplatz führen vier Spuren zu High-Speed, Driftkurven, allen Belägen sowie Wasser und Kuppen. Keine Zeiten, Medaillen oder Punkte (Bereiche in `scripts/test_ground.gd`).

**Werkstatt:** Showroom mit allen Autos und ihren Werten, eigene umbauen: Lackierungen mit Startnummern und erfundenen Sponsoren, Front, Haube und Dach, Seite mit Wide Body, Heck, Auspuff, Spoiler, Felgen und Hupen. Die Kamera fährt an das jeweilige Teil, Anprobieren kostet nichts. Nichts davon macht schneller, Zeiten bleiben vergleichbar (Teile und Preise in `scripts/car_parts.gd`).

**Autoklassen:** Im Menü wählst du nur die Klasse (C, B, B+, A, S) und fährst dein aktuelles Auto daraus, das du in der **Garage** festlegst. Jede Klasse hat drei gleich schnelle Autos mit eigenem Fahrverhalten (Modelle aus `tools/make_cars.py`) und auf jeder Strecke eigene, gemessene Zielzeiten (`scripts/rally_progress.gd`), Gold ist also mit jedem Auto möglich. Der **Co-Pilot** sagt Kurven und Hindernisse über Funk an (abschaltbar in den Einstellungen).

## Steuerung
**PC:**
- `WASD` / `Pfeiltasten` — Fahren & Menü-Navigation
- Gas in der Kurve ganz kurz loslassen und wieder drücken (oder `Space` / `Shift`) — Drift starten, frei weiterlenken, noch einmal genauso — Drift mit Boost beenden
- `H` — Hupe (Controller: R1)
- `R` — Auto zurück auf die Strecke setzen
- `Esc` — Pause / Menü

**Smartphone / Touch (Web & Android):**
- Links: `◀` / `▶` (Lenken, mit Daumen-Slide)
- Rechts: `GAS`, `BREMSE` (Multi-Touch, manuelles Gas; in der Kurve GAS kurz loslassen und wieder drücken = Drift)
- Über der Lenkung: Hupe
- Oben rechts: `↺` (Reset), `⏸` (Pause)

**Dev-Modus:** Der Code `DEV` (Einstellungen → Code) blendet überall den Knopf FEEDBACK ein, am PC auch `F8`. Notizen merken sich Strecke, Position und Auto. Solange er an ist, sind alle Modi, Strecken, Autos und Teile frei, und jede Zieldurchfahrt wird mit Auto, Klasse, Zeit und Abstand zu Gold notiert. ALS DATEI oder `F9` speichert alles als Textdatei.

**Zeiten teilen:** Wer zustimmt, sendet seine Zielzeiten anonym an den Empfänger in `server/`. Ausgewertet werden sie mit `python tools/online_times.py`, veröffentlicht wird der Empfänger im Ordner `server` mit `npx wrangler deploy`.

## Projekt öffnen & exportieren
1. `project.godot` in **Godot 4.8** öffnen und mit **F5** starten.
2. Für den **Web-Build**: *Projekt → Exportieren… → Web → Projekt exportieren…* (`export/web/index.html`).
3. Für **Android**: Preset `Android` ist bereits vorkonfiguriert (`arm64-v8a`, Querformat, Immersive Mode).
