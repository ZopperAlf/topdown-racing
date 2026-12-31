# BAUHAUS GP

Top-Down-3D-Renn- und Rallye-Spiel in **Godot 4.8** im ***Art of Rally*-Golden-Hour-Stil** — mit eigenen 3D-Modellen aus Blender, prozeduralem Sound und Multi-Touch-Steuerung für Web & Android.

## Spielmodi
- **Rennen · 3 KI** — 3 Runden gegen 3 KI-Fahrer auf dem GP-Rundkurs.
- **Zeitfahren** — Fahre gegen deinen gespeicherten **Ghost**.
- **Rallye · A → B** — Lange, scrollende Spezialetappe mit 6 Checkpoints, Co-Driver-Pace-Notes, wechselnden Oberflächen (**Asphalt, Kies, Sand, Erde**), **Pfützen und fließenden Bächen**.

## Steuerung
**PC:**
- `WASD` / `Pfeiltasten` — Fahren & Menü-Navigation
- `Space` / `Shift` — Drift & Drift-Boost aufladen
- `R` — Auto zurück auf die Strecke setzen
- `Esc` — Pause / Menü

**Smartphone / Touch (Web & Android):**
- Links: `◀` / `▶` (Lenken, mit Daumen-Slide)
- Rechts: `GAS`, `BRK`, `DRIFT` (Multi-Touch, manuelles Gas)
- Oben rechts: `↺` (Reset), `⏸` (Pause)

## Projekt öffnen & exportieren
1. `project.godot` in **Godot 4.8** öffnen und mit **F5** starten.
2. Für den **Web-Build**: *Projekt → Exportieren… → Web → Projekt exportieren…* (`export/web/index.html`).
3. Für **Android**: Preset `Android` ist bereits vorkonfiguriert (`arm64-v8a`, Querformat, Immersive Mode).
