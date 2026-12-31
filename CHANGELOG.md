# Changelog

## Unreleased (2026-12-31)

### Fahrzeuge (Blender) & Auswahl
- **4 neue Rallye-Fahrzeuge** im *Art of Rally*-Stil erstellt und als GLB exportiert, plus Verfeinerung des bestehenden Modells:
  - **C — Ford Escort RS1800** (`car_escort.glb`, 159 km/h) – leichter 70er-Hecktriebler, sehr driftfreudig
  - **B — Lancia Delta HF Integrale** (`car_delta_hf.glb`, 172 km/h) – ausgewogener Gruppe-A-Allrounder
  - **B+ — Subaru Impreza 22B** (`car_impreza.glb`, 178 km/h) – starker Schotter- & Bach-Spezialist
  - **A — Audi Sport quattro S1 E2** (`car_quattro.glb`, 192 km/h) – kurzer Radstand, hoher Schub & Topspeed
  - **S — Lancia Delta S4** (`car_body.glb`, 198 km/h) – verfeinertes Gruppe-B-Topmodell mit Side-Pods, Twin-Wing & Diffusor-Finnen
- Neuer zentraler Fahrzeugkatalog (`scripts/car_catalog.gd`) mit individuellen Physik-Werten, Radpositionen, Spurweiten und Lackierungen.
- **Fahrzeugauswahl im Startmenü** mit **rotierender Live-3D-Vorschau** (`SubViewport` + eigene Mini-Beleuchtung & Drehteller, `UPDATE_WHEN_VISIBLE` für volle FPS), `<`/`>` (bzw. `Q`/`E`), Tier-Badge, `KM/H`-Anzeige und 4 Wertebalken (*Speed*, *Beschl.*, *Grip*, *Offroad*).
- **Zufällige & anpassbare KI-Gegner im Menü:** Die 3 KI-Autos werden beim Start zufällig gewählt und lassen sich über den **`ZUFALL`**-Button neu mischen oder einzeln per Tipp (`KI 1`–`KI 3`) durch alle 5 Modelle durchschalten.

### Fahrphysik & Startablauf
- **Separate Drift-/Boost-Taste entfernt:** Normales Lenken bei Tempo führt bereits zu geschmeidigen Slides; Anbremsen in Kurven baut den Drift jetzt progressiv per `drift_blend` (`0.0 → 1.0`) auf, statt das Auto sofort querzustellen.
- **Fahrzeugabhängiger Wheelspin beim Anfahren:** Durchdrehende Räder, sofortige Reifenspuren passend zur Spurweite, Rauch/Staub, leichtes Anheben der Nase, dezenter Heck-Wackler bei RWD/Turbo-Modellen und gekoppelter Motor-/Reifensound.
- **Überarbeitete 5-Spalten-Doppelampel** (`RallyStartLights` als Vektor-`_draw()`): gebürstetes Gehäuse mit separaten Lampenschächten, Blendschirmen, roten Linsen oben und grünen Linsen unten, zufälliger Spannungspause (`0.45–1.15 s`), weichem Fade-Out sowie **Aufheulen/Rauch beim Gasgeben während Rot** und **Perfekt-Start-Boost** bei gutem Timing.

### Strecke & Checkpoints
- **Rallye-Checkpoints** gehen jetzt komplett von Mauer zu Mauer (Pfosten bündig an den Außenmauern, `22.1 m` Querbalken, `21.6 m` Bodenstreifen inkl. Curb-Anpassung in Kurven).
- **Echte Kollision für Checkpoint-Pfosten** (`TrackBuilder.collision_posts` + `StaticBody3D` auf Layer 1) mit Abprall, Sound, Funken und schwerem Crash bei hohem Tempo.

### Mobile, UI & Kamera
- **Deutlich größere UI-Schrift auf dem Handy** über responsives `_apply_responsive_layout()` in `scripts/hud_manager.gd` (separate Profile für Desktop, Handy-Querformat und Hochformat).
- **Aufgeräumte Touch-Steuerung:** `DRIFT`-Button entfernt – im Hochformat jetzt eine große, klare Reihe (`[ ◀ ] [ ▶ ]  [ BRK ] [ GAS ]`), Utility-Buttons sauber unter der Zeitanzeige.
- **Portrait-Verfolgungskamera im KI-Rennen** mit weichem, minimalem Geschwindigkeits-Zoom-Out (`+14%`, konstanter `FOV` ohne Verzerrung).
