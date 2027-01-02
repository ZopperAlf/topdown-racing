# Changelog

## Wüste neu gebaut, Ansagen in der Stadt, Showroom (2027-01-02)

- **Zwei Wege von Tor zu Tor:** Eine angedeutete Piste mit Fahrspuren und weißen Steinen führt außen herum, der gerade Weg geht über Dünen, Bodenwellen und Sprungkuppen mit roten Fahnen. Die gestreiften Felsen sind weg.
- **Sprünge:** Crossbike und Buggy heben deutlich weiter ab, der Truck bleibt schwer. Ab 24 m zeigt das Spiel die Weite.
- **Rutschiger Sand:** Am Dünenhang rutschen die Fahrzeuge weg und das Heck drängt nach unten. Piste, Kies und Salz halten.
- **Untergründe:** Kies mit sichtbaren Steinen, Salz in Schollen, rötliche Piste, gerippter Sand und heller, loser Sand hinter den Kämmen, jeder mit eigenem Namen in der Anzeige.
- **Wasser nur an Oasen:** Teiche mit Grün und Palmen ringsum. In Marokko führen keine Flüsse mehr unter Brücken durch.
- **Kamele** springen zur Seite und sind kein Hindernis mehr.
- **Fahrzeuge:** KOLIBRI 450 heißt jetzt Crossbike, BISON 1000 Enduro. Enduro und Truck haben neue eigene Motorklänge (`tools/make_heavy_engines.py`), der Truck fährt etwas langsamer.
- **Co-Pilot:** Feste Hindernisse werden immer angesagt und haben Vorrang vor Kurven, auch das Denkmal auf den Plätzen in Lissabon. Verkettete Ansagen brachen seit dem letzten Update ab, das ist behoben.
- **Start:** Kein Strich mehr vor der Startlinie und keine dunkle Kante dahinter.
- **Werkstatt:** Das große Auto steht mit ganzem Teller in der Mitte, die anderen kleiner links und rechts davon in einem flachen U.
- Bestzeiten und Ghosts der vier Wüstenetappen beginnen neu, Medaillen bleiben. Ihre Zielzeiten sind neu gemessen.

## Meisterschaft mit Service, Feinschliff (2027-01-02)

- **Schäden bleiben:** In allen Meisterschaften leiden Motor, Lenkung, Fahrwerk und Reifen unter harten Treffern und sehr harten Landungen, und das Auto fährt entsprechend. Leichte Rempler und umgefahrene Tonnen sind frei, die Fahrhilfe mildert Schäden. Vier kleine Balken über dem Tacho zeigen den Zustand (`scripts/car_damage.gd`).
- **Service zwischen den Etappen:** Jedes Teil lässt sich einzeln reparieren. Das kostet 1 bis 5 Sekunden auf dem Zeitkonto, die Seite zeigt Gesamtzeit und Medaillenkurs gleich mit. Ohne Schaden geht es direkt weiter. Ein Neustart stellt den Zustand vom Etappenbeginn wieder her. Die Zielzeiten der Meisterschaften sind dafür zwei Prozent großzügiger.
- **Oasennacht:** Tor 4 steht weiter entfernt, Tor 3 ist keine Haarnadel mehr. Bestzeit und Ghost dieser Etappe beginnen neu.
- **Zielzeiten** der 14 Strecken mit neuen Brücken und Dörfern neu gemessen.
- **Wüstentour freischalten:** Alle fünf Fahrzeuge stehen zusammen auf der Bühne statt nacheinander.
- **Untergrund** wird schon vor dem Start richtig angezeigt.
- **Kleinerer Download:** Automodelle ohne ungenutzte Zusatzdaten, Ansagen komprimiert.

## Wüstentour und Stadtmeisterschaft (2027-01-02)

- **Wüstentour** (20 Punkte): Dünenmeer, Salzsee, Felsental und Oasennacht sind offen. Nur die Tore zählen, der Weg dazwischen ist frei. Ein Pfeil und eine kleine Karte zeigen zum nächsten Tor.
- **Eigene Fahrzeuge:** Buggy SANDFLOH, Motorrad KOLIBRI 450 und schweres Motorrad BISON 1000, beide mit Fahrer, Geländewagen KARAWAN V8 und Truck KOLOSS 4x4, mit eigenen Modellen und Klängen.
- **Stadtmeisterschaft** (25 Punkte): fünf Etappen in Lissabon auf Asphalt zwischen Häuserzeilen, mit Straßenbahnen, Plätzen, Tejo-Ufer und steilen Gassen. Betonblöcke, Reifentore und Slaloms stehen als Hindernisse auf der Straße.
- **Musik:** zwei neue Stücke, „Karawane“ und „Alfama“. Für Lissabon neue Umgebungsklänge: Möwen, Straßenbahn, Kirchenglocken und Gitarre.
- Beide Modi haben Medaillen, Bestzeiten, Ghosts und eine Meisterschaft.

## Streckenenden, Brücken, Dörfer und erste Hinweise (2027-01-02)

- **Streckenenden:** Jede Etappe beginnt und jedes Bergrennen endet an einem Servicepark, Etappen enden in einem Dorf des jeweiligen Landes. Das Auto rollt hinter dem Ziel dort aus (`scripts/stage_end.gd`). Auch der Zufallsmodus hat diese Plätze.
- **Brücken:** Erntestraße, Hügelland, Regenpiste, Donnerwald, Salzpfanne, Schlangenschlucht und Polarnacht führen über einen Fluss oder eine Straße, ohne Seitenstreifen und zwischen engen Geländern.
- **Ortsdurchfahrten:** Mühlenwinkel, Sonnwend-Finale, Farnpfad, Schlammgraben, Dünenweg, Samum-Finale, Winterdorf und Polarnacht führen durch eine enge Gasse zwischen Häusern. Die Bestzeiten und Ghosts der geänderten Strecken beginnen neu, Medaillen bleiben.
- **Schatten:** Hänge und Asphalt im Schatten sind heller, der Asphalt ist nicht mehr fast schwarz.
- **Erste Fahrt:** Drei kurze Hinweise zu Start, Drift und Zurücksetzen, passend zu Tastatur, Controller oder Touch. Jeder erscheint nur einmal (`scripts/first_hints.gd`).
- **Deutsche Texte:** BREMSE, MUSIK, SCHUB und RÄDER DREHEN DURCH statt der englischen Reste.
- `tools/online_times.py` zählt nur Fahrten, die nach der letzten Streckenänderung entstanden sind.

## Start, Kontrast, Anzeigen und schnelleres Menü (2027-01-02)

- **Start:** Wer bei Grün das Gas einfach gedrückt hält, fährt nach gut einer Sekunde ohne Extra-Schub los. Loslassen und neu Gas geben bleibt der bessere Start.
- **Kontrast:** Fahrbahnen auf Schnee und Sand sind dunkler als ihr Rand, dunkle Beläge bekommen nachts einen kühlen Schimmer.
- **Anzeigen:** Bestzeit, Ziel, Untergrund und Drift sind am Desktop größer. Die Musikanzeige steht beim Bergrennen unter dem Höhenprofil. Die Autowerte heißen überall TEMPO, BESCHLEUNIGUNG, LENKUNG und GELÄNDE.
- **Schnelleres Menü im Browser:** Das Menü erscheint zuerst, die Landschaft dahinter wird nach und nach vorbereitet und dann eingeblendet (`scripts/soft_start.gd`). In Firefox unter Windows kommt es damit nach rund 5 statt 11 Sekunden.
- **Showroom:** Die kleinen Autos werden nach und nach aufgebaut statt jedes in einem Stück. Das Öffnen der Werkstatt ruckelt dadurch weniger.

## Showroom und Teststrecke (2027-01-02)

- **Showroom in der Werkstatt:** Das gewählte Auto steht groß vorn und zeigt seine Werte, je zwei weitere stehen links und rechts im Halbkreis. Gewechselt wird mit links/rechts, per Wischen neben dem großen Auto, durch Antippen oder über die Klasse. Das große Auto dreht sich von selbst und lässt sich mit Finger oder Maus drehen.
- **Gesperrte Autos** sind mit Preis zu sehen und lassen sich dort auch freischalten.
- **Teststrecke:** PROBEFAHRT startet jedes Auto auf einem 4,2 km langen Testgelände. Vier Spuren führen vom Startplatz zu SPEED, DRIFT, BELÄGE und WASSER mit allen zwölf Untergründen. Keine Zeiten, Medaillen oder Punkte.

## Zeiten anonym teilen (2027-01-02)

- **Nur mit Zustimmung:** Nach der ersten Zieldurchfahrt fragt das Spiel einmal pro Start, bis man sich entscheidet. In den Einstellungen lässt sich das Teilen jederzeit an- und ausschalten.
- **Was gesendet wird:** Strecke, Auto und Klasse, Zeit, Zwischenzeiten, Versuch, Etappe oder Platz, Fahrhilfe, Touch und Spielversion. Kein Name, keine Gerätekennung, keine gespeicherte IP-Adresse. Ponys und der Zufallsmodus senden nichts.
- **Ohne Netz** warten die Fahrten auf dem Gerät und werden später gesendet.
- Der Empfänger liegt in `server/` (Cloudflare Worker mit D1), `tools/online_times.py` vergleicht die Zeiten mit den Medaillen.

## Drift frei lenkbar, Medaillenzeiten nach echten Fahrten (2027-01-02)

- **Drift:** Während des Drifts lenkt man frei in beide Richtungen. Er endet mit dem Schub, wenn man das Gas noch einmal kurz loslässt und wieder drückt (oder `Space` / `Shift`). Langes Gaswegnehmen, Bremsen, ein harter Aufprall oder 1,5 Sekunden Geradeausfahrt beenden ihn ohne Schub.
- **Gold ist deutlich schwerer:** Die gemessenen Zeiten der Simulation waren zu langsam. Echte Bestzeiten auf 19 Etappen geben jetzt pro Strecke vor, wie schnell Gold sein muss, umgerechnet auf alle Klassen (`DRIVEN` in `scripts/rally_progress.gd`). Klasse C hat eigene Werte aus 20 lockeren Fahrten, Gold liegt dort etwa 3 % darunter (`DRIVEN_C`). Erntestraße und die vier Pässe nutzen den Durchschnitt.
- Silber erlaubt jetzt 15 % und Bronze 35 % mehr Zeit als Gold, damit der Einstieg machbar bleibt. Die Ponys behalten ihre Zeiten, verdiente Medaillen bleiben.

## Neuer Drift, Dev-Modus schreibt Zeiten mit, Bestzeiten auf null (2027-01-02)

- **Neuer Drift:** In der Kurve das Gas ganz kurz loslassen und wieder drücken. Er hält, solange Gas und Lenkung gehalten werden, der Winkel folgt der Lenkung. Damit ist der Turbo am Handy nur mit GAS und Lenkung erreichbar. Vorher endete ein Drift fast immer, bevor die erste Stufe voll war. Der Schub danach ist bewusst klein (`DRIFT_PUSH` und `DRIFT_SHARE` in `scripts/car_controller.gd`).
- **Fahrten:** Im Dev-Modus wird jede Zieldurchfahrt notiert: Strecke, Auto, Klasse, Zeit, Abstand zu Gold, Medaille, wievielter Versuch, Zwischenzeiten.
- **Alles frei:** Solange der Dev-Modus an ist, sind alle Modi, Länder, käuflichen Autos, Teile und Musikstücke benutzbar. Nichts davon wird gekauft, nach dem Ausschalten gilt wieder der alte Stand.
- **Textdatei:** ALS DATEI auf der Feedback-Seite oder F9 speichert Notizen und Fahrten in einer Datei.
- **Drift-Tasten:** Leertaste und Umschalt starten ihn sofort. Bisher taten sie nichts, obwohl die Hilfe sie nannte.
- **Bestzeiten zurückgesetzt:** Alle Etappen-, Berg- und Meisterschaftszeiten und ihre Ghosts beginnen neu. Medaillen, Punkte und Freischaltungen bleiben. Die alten Zeiten stehen noch in der Textdatei.

## Medaillenzeiten je Klasse, Dev-Modus für Feedback (2027-01-02)

- **Neue Medaillenzeiten:** Jede Klasse hat jetzt auf jeder Etappe und jedem Pass eine eigene, gemessene Zeit statt eines festen Aufschlags. In rund 9000 Simulationsfahrten suchte ein Testfahrer mit allen Autos die schnellste saubere Fahrt. Gold verlangt genau diese Zeit, Silber erlaubt 13 %, Bronze 28 % mehr. Deutlich leichter werden Hügelland, Winterdorf und Eissee, schwerer werden Nebelpass und Schlangenschlucht. Verdiente Medaillen bleiben (`scripts/rally_progress.gd`).
- **Autoseite:** Unter FREISCHALTUNGEN öffnet jedes Auto eine eigene Seite mit drehbarem 3D-Modell, sechs Werten, Vorbild, Herkunft und Bedeutung im Rallyesport (bewusst allgemein gehalten) und einer Beschreibung des Fahrverhaltens. Dort wird es gekauft oder ausgewählt (`scripts/car_page.gd`, Texte in `scripts/car_stories.gd`).
- **Zuschauer in echter Größe:** Sie waren 30 % zu groß und passen jetzt zu den Autos.
- Das „Lieblingsauto“ einer Klasse heißt jetzt **aktuelles Auto**.
- **Dev-Modus:** Der Code DEV blendet überall einen Knopf FEEDBACK ein (am PC auch F8). Er hält das Spiel an und nimmt eine Notiz mit Themen und Text auf. Strecke, Position, Auto, Wetter und Spielversion kommen automatisch dazu. KOPIEREN gibt alle Notizen als Text aus. Sie bleiben auf dem Gerät, nichts wird verschickt (`scripts/feedback_page.gd`).

## Auftritt für neue Autos, drei neue Musikstücke (2027-01-02)

- **Neues Auto freigeschaltet:** Es steht erst im Dunkeln, dann gehen die Scheinwerfer der Bühne an, der Name fällt Buchstabe für Buchstabe ins Bild und der Motor dreht einmal hoch, jedes Auto mit seinem eigenen Klang. Das gilt auch für geheime Fahrzeuge. Antippen oder eine Taste überspringt den Auftritt.
- **Drei neue Musikstücke** sind von Anfang an in allen Modi dabei: TURBOLADER (schnell, Moll, hüpfender Bass), HANDBREMSE (Funk mit Slap-Bass) und NACHBRENNER (das schnellste). Wie alle anderen Stücke laden sie erst bei Bedarf; muss das erste Rennen auf eins warten, läuft dort das Standardstück.

## Fünf weitere Autos (2027-01-02)

- **Jede Klasse hat jetzt drei Autos.** Neu sind Pixie 1300 (C, 4 Punkte), Falke GT (B, 5), Lyonne (B+, 14), Torino 37 (A, 28) und Lyonne Turbo (S, 48). Jedes hat eigenen Motorklang, eigene Hupe, vier Lackierungen und alle Werkstatt-Teile.
- Der Pixie ist deutlich kleiner als alle anderen und hat ab Werk ein helles Dach.
- **Gegner im Rallye-Cross** bremsen, wenn sie der Schub nach einem Drift nach außen trägt. In der Waldarena landeten sie dadurch oft in der Leitplanke.

## Zehn Autos, Garage und neue Auswahl (2027-01-02)

- **Neue Karosserien:** Alle Autos sind neu gebaut, mit echten Proportionen: flacheres Dach und flachere Fenster, kleinere Räder, längere Überhänge. Ab Werk sind sie seriennah, ohne große Spoiler und Zusatzlampen. Die gibt es in der Werkstatt, deren Teile neu angepasst sind. Gebaut von `tools/make_cars.py`.
- **Fünf neue Autos:** Meteora HF (C, 5 Punkte), Bavaro M (B, 6), Hayate Evo (B+, 10), Zuffen RS (A, 26) und Firth RS2 (S, 45). Jedes hat eigenen Motorklang, eigene Hupe, vier Lackierungen und alle Werkstatt-Teile. In einer Klasse sind beide Autos gleich schnell, fahren sich aber verschieden.
- **Klasse statt Auto:** Im Menü wählst du nur noch die Klasse und fährst dein Lieblingsauto daraus. Gesperrte Klassen zeigen ihren Preis und führen zu den Freischaltungen. Das Spiel merkt sich Klasse und Lieblingsautos.
- **Garage:** Eigene Seite mit allen Autos, die dir gehören. Hier legst du das Lieblingsauto fest und kommst in die Werkstatt.
- **Streckenauswahl:** Alle Strecken stehen als Kacheln mit Name, Schwierigkeit und bester Medaille nebeneinander, auch im Zufallsmodus.
- **Rallye-Cross:** Die Gegner fahren Autos aus deiner Klasse, keine zwei sehen gleich aus.

## Meisterschaft nach Gesamtzeit, Tag-Nacht-Wechsel ohne Hänger (2027-01-01)

- **Meisterschaft:** Für die Medaille zählt nur die Gesamtzeit. Nach jeder Etappe steht da, auf welche Medaille die Gesamtzeit gerade zusteuert, und im Rennen läuft die passende Zielzeit mit. Die Medaille der einzelnen Etappe zeigt nur noch die Farbe ihrer Zeile.
- **Neustarts:** Es gibt 3 für die ganze Meisterschaft, dafür keine Strafsekunden mehr. Wie viele übrig sind, steht im Pausenmenü und auf der Ergebnisseite. Ein Neustart vor dem Losfahren zählt nicht.
- **Tag und Nacht:** Der Wechsel im Menü fror in Windows-Browsern beim ersten Mal über 5 Sekunden ein. Das Scheinwerferlicht wird jetzt erst vor dem ersten Nachtrennen vorbereitet, hinter dem Ladebildschirm.
- **Jubel:** Alle Länder sind gleich laut, und in Norwegen sind Kuhglocken und Lufthupe deutlich leiser.
- **Erschrecken:** Springen Zuschauer zur Seite, rufen zwei oder drei Männer kurz „Oh!“ und „Ah!“, leiser als bisher und in sechs Varianten.
- **Werkstatt:** „Fertig“ ist auf dem Handy immer zu sehen. Im Querformat rutschte die Taste aus dem Bild, wenn mehrere Teile montiert waren oder „Felgen, Hupe“ offen war.
- **Landeswechsel:** Ein anderes Land beginnt im Menü immer mit Etappe 1.

## Echter Jubel (2027-01-01)

- Die Zuschauer jubeln, pfeifen und erschrecken jetzt mit echten Stimmen aus freien Aufnahmen (CC0, siehe `assets/sfx/QUELLEN.md`). Das gleichmäßige Rauschen an der Strecke ist weg.
- 18 kurze Ausschnitte wechseln sich ab, nie zweimal derselbe hintereinander. Dazu kommen je Land Lufthupe, Pfiffe, Trommel oder Kuhglocken. Erzeugt von `tools/make_crowd.mjs`.

## Zuschauer wie in der Gruppe B, nächste Etappe, mehr Abwechslung im Klang (2027-01-01)

- **Zuschauer auf der Strecke:** Wo die Leitplanke fehlt, stehen viel mehr Leute, ein Drittel davon auf der Fahrbahn. Die Gasse öffnet sich erst kurz vor dem Auto, und danach gehen sie zurück. Überfahren wird niemand, und um Hindernisse bleibt Platz, damit man sie gut sieht.
- **Podeste und Leitplanken:** Wer auf einem Podest oder einer Tribüne steht, bleibt oben und duckt sich, wenn ein Auto vorbeirast. Niemand springt mehr über Leitplanken, Steine, Bäume, Zäune oder andere Hindernisse.
- **Neues Land:** Wer ein Land zum ersten Mal fährt, bekommt eine Titel-Einblendung, während die Kamera die Strecke entlang zum Auto fliegt. Eine beliebige Taste überspringt sie.
- **Now playing:** Beginnt ein neues Stück, zeigt ein kleines Banner den Titel. Die beiden Standardstücke heißen jetzt SCHOTTERPISTE (Rallye) und ERSTE KURVE (Rundkurs).
- **Medaillenklänge:** Gold, Silber und Bronze haben eigene kurze Chip-Klänge im Atari-Stil, je zwei Versionen. Freischaltungen klingen passend dazu. Erzeugt von `tools/make_ui.mjs`.
- **Nächste Etappe:** Nach dem Ziel gibt es den Knopf NÄCHSTE ETAPPE, und im Menü ist sie schon ausgewählt. Nach der letzten Etappe eines Landes geht es im nächsten freien Land weiter. Im Rallye-Cross und beim Bergrennen funktioniert es genauso.
- **Menüsteuerung:** Nach oben und unten springt die Auswahl jetzt zur Zeile direkt darüber oder darunter und überspringt nichts mehr.
- **Neue Musikstücke** laufen beim Freischalten sofort an, spielen nach dem Schließen der Seite weiter und eröffnen das nächste Rennen. Online lädt das Stück schon beim ersten Drücken.
- **Mehr Abwechslung:** Jedes Tier hat drei Versionen. Landung, Wasser, Aufpralle, Sprünge und Boost klingen jedes Mal etwas anders.

## Zuschauer, Länder und neue Streckenbreiten (2027-01-01)

- **Zuschauer** stehen an offenen Stellen direkt an der Strecke, auf Podesten hinter der Leitplanke und auf Tribünen. Sie winken, schwenken Landesflaggen und fotografieren mit Blitz. Fährst du auf sie zu, springen sie zur Seite (`scripts/crowd.gd`, `scripts/spectator_kit.gd`).
- **Engstellen und breite Abschnitte:** Die Straße ist jetzt 9 bis 19,5 Meter breit statt überall gleich. Engstellen stehen in den Streckennotizen, rot-helle Leitplanken kündigen den Wechsel an. Rundkurse und leichtere Etappen werden in scharfen Kurven nicht enger.
- **Ohne Leitplanken:** Auf den meisten Strecken fehlt sie abschnittsweise. Dort markieren Pfosten oder Kegel den Rand, dahinter bremst die Wiese, und danach kommt der Graben.
- **Landschaft:** rote Holzhäuser, Elche und Maibäume in Schweden, Burgen, Steinmauern, Schafe und Telefonzellen in Wales, Lehmburgen, Palmen, Kamele und Ziegen auf Bäumen in Marokko, Stabkirchen, Fischerhütten und Rentiere in Norwegen.
- **Klänge:** Jubel, der lauter wird, je näher du kommst, in jedem Land anders, dazu Tiere und Musik der Gegend. Alles selbst erzeugt (`tools/make_ambience.mjs`).
- Computerfahrer bremsen vor Engstellen und schneiden offene Kurven nicht mehr. Die Mittellinie bleibt an Breitenwechseln gerade.
- Die Hilfe passt auf dem Handy auch im Querformat ganz ins Bild und erklärt das Driften ohne Drift-Taste.

## Neue Musikstücke laden wieder (2027-01-01)

- Behoben: Online ließen sich die freigeschalteten Stücke weder anhören noch im Rennen abspielen, weil die komprimiert ausgelieferten Dateien doppelt ausgepackt wurden.
- Unter MUSIK steht jetzt, wenn ein Stück noch lädt oder nicht geladen werden konnte.

## Aus Landschaften werden Länder (2027-01-01)

- Sonnenwald, Regenwald, Wüste und Schneeberge heißen jetzt **Schweden, Wales, Marokko und Norwegen**. Bestzeiten, Medaillen und Freischaltungen bleiben erhalten.
- Passend dazu: Aus der Monsunpiste wird die **Regenpiste**, aus dem Musikstück Monsun **Wolkenbruch**.
- In Wales sind statt Zikaden und Dschungelvögeln heimische Vögel und Schafe zu hören, nachts Eulen und Frösche.

## Freischaltungen nach Kategorien (2027-01-01)

- Die Seite FREISCHALTUNGEN hat jetzt fünf Bereiche: **MODI, STRECKEN, FAHRZEUGE, AUSSEHEN und MUSIK**, jeder mit Prozentanzeige und Balken.
- **AUSSEHEN** zeigt je Auto, wie viele Teile aus der Werkstatt du hast, und führt direkt dorthin. Unter **MUSIK** lassen sich freie Stücke anhören.
- Gezählt wird nur, was sich freischalten lässt. Was von Anfang an frei ist, zählt nicht mit.

## Marker nur im Rallye-Cross (2027-01-01)

- Der gelbe Marker über dem eigenen Auto erscheint nur noch im Rallye-Cross. In den anderen Modi fährst du allein und brauchst ihn nicht.

## Sechs neue Musikstücke (2027-01-01)

- **Härter und schneller:** BLINDFLUG, VOLLKONTAKT, GIPFELSTURM, MONSUN, SANDSTURM und BLITZEIS, eigene Kompositionen im Amiga-Stil mit verzerrten Gitarren und 148 bis 170 Schlägen pro Minute (`tools/make_music.mjs extra`).
- **Zum Freischalten:** Jeder Modus und jede Landschaft unter FREISCHALTUNGEN bringt ein Stück mit. Wer sie schon hat, bekommt die Musik sofort.
- **Auswahl:** Im Rennen laufen alle freien Stücke gemischt, das neueste zuerst. In den Einstellungen gibt es dafür den Knopf STÜCK.
- Die Stücke liegen neben dem Spiel (`export/web/music`) und werden erst beim ersten Abspielen geladen. Der Start dauert dadurch nicht länger (`scripts/jukebox.gd`, `tools/pack_music.gd`).

## Zwei neue Geheimnisse (2027-01-01)

- **Zweiter Code:** schaltet zwei kleine, dicke Shetlandponys frei, ein liebes und ein böses mit Feuerspur.
- **Für kleine Kinder gemacht:** Die Ponys laufen von allein, folgen der Straße, bremsen vor Kurven, springen über Hindernisse und stürzen nie. Man lenkt nur links und rechts, die Bremse hält an. Auf dem Handy entfällt der Gas-Knopf.
- Sie laufen außer Konkurrenz: Medaille und Jubel gibt es, aber Bestzeiten, Geist und Punkte bleiben unverändert. Im Rallye-Cross fahren die Gegner weiter Autos.
- Galopp und Hufe sind selbst gebaut und erzeugt (`tools/make_pony.py`, `tools/make_pony_sound.py`). Das Wiehern (Hupen-Taste) ist eine echte Aufnahme von craigsmith, CC0, siehe `assets/sfx/QUELLEN.md`.

## Menü und Einstellungen (2027-01-01)

- **Controller im Menü:** Ein Druck auf den Stick ist genau ein Schritt. Vorher sprang die Auswahl doppelt, bei leichtem Zittern sogar mehrfach. Gehalten geht es langsamer weiter.
- **Geist abschaltbar:** neuer Schalter in den Einstellungen. Deine beste Fahrt wird trotzdem weiter aufgezeichnet.

## Hupen (2027-01-01)

- **Hupen:** Taste `H`, R1 am Controller oder der neue Knopf über der Lenkung auf dem Handy. Halten hupt länger. Im Rallye-Cross hupen Gegner in der Nähe manchmal zurück.
- **Werkstatt:** Im Bereich FELGEN, HUPE gibt es fünf Hupen zum Probehören und Kaufen. Ab Werk klingt jedes Auto etwas anders.
- Alle Hupen sind selbst erzeugt (`tools/make_horns.py`).

## Ein Geheimnis (2027-01-01)

- **Code-Eingabe** in den Einstellungen, per Bildschirmtasten, Tastatur oder Controller. Ein Code schaltet ein verstecktes Fahrzeug frei, das vorher nirgends im Spiel auftaucht.
- Das Fahrzeug hat eine eigene Klasse mit eigenen Zielzeiten. Im Rallye-Cross fahren dann alle Gegner dasselbe.

## Unreleased (2026-12-31)

### Mehr Fahrgefühl, fordernde Pässe, Gegner in deiner Klasse (2027-01-01)
- **Autos schlittern mehr:** weniger Seitenhalt, und unter Zug kommt das Heck von selbst herum und muss abgefangen werden. FIRTH, ALPEN und MONZA am stärksten, SAPPORO und VALENZA am wenigsten; mit Fahrhilfe etwas milder (`TAIL_YAW` in `scripts/car_controller.gd`).
- **Bergrennen neu gebaut:** Kurve auf Kurve statt langer Geraden, enge Kehren zum Anbremsen, Steinschlag auf der Fahrbahn, Schotter, Pfützen und Eisplatten. Bergauf geht weniger Tempo verloren, aus Kehren zieht das Auto kräftiger heraus, die Kamera ist näher dran. Alte Bestzeiten am Berg zählen nicht mehr, Medaillen bleiben.
- **Zehn schnelle Rallye-Etappen umgebaut** (u. a. Erntestraße, Monsunpiste, Salzpfanne, Eissee und zwei Finals): Kurvenfolgen, Schikanen, Bremspunkte und mehr Hindernisse statt langer Vollgasstücke. Die Höchstgeschwindigkeit der Autos ist unverändert. Zielzeiten neu gemessen; alte Bestzeiten dort und in den Meisterschaften zählen nicht mehr, Medaillen bleiben.
- **Medaillen auf einen Blick:** Reihe aller Etappen mit der besten Medaille und Reihe aller Autos mit ihrer Medaille auf der gewählten Strecke; antippen wählt aus (`scripts/medal_strip.gd`). Medaillen werden jetzt auch pro Auto gespeichert, Münzen gibt es weiterhin einmal pro Strecke.
- **Rallye-Cross:** Die Gegner fahren in der Klasse des Spielers, mit zufälligen Modellen, Lackierungen und Teilen. Nach dem Ziel rollen alle locker weiter, und die Tabelle trägt die Zeiten der übrigen nach.

### Werkstatt und neue Karosserien (2027-01-01)
- **Werkstatt** im Hauptmenü (`scripts/workshop.gd`): sieben Bereiche mit elf Teilegruppen, pro Auto vier Lackierungen. Die Kamera fährt an das Teil, das gerade geändert wird; „Ganzes Auto“ zeigt alles, Ziehen dreht die Ansicht. Umschalten zwischen den eigenen Autos mit den Pfeilen, Q/E oder L1/R1.
- Teile werden mit Punkten gekauft (2 bis 8) und gelten pro Auto, Felgen für alle Autos. Serie ist immer frei. Umbauten sind im Rennen, im Menü und am Geist zu sehen, ändern aber nichts am Fahren.
- Umbauten entstehen beim Zusammensetzen des Autos zu einem Mesh (`scripts/car_parts.gd`, `scripts/car_model.gd`): weiterhin ein Draw Call pro Karosserie und kein neuer Shader. Lackierungen aus `tools/make_liveries.py`; die Schrift auf der Haube ist von vorn zu lesen, auf Dach und Heck von hinten.
- **Alle fünf Karosserien überarbeitet** (`tools/rework_cars.py`, Blender): ausgeschnittene Radhäuser mit Kotflügelverbreiterungen, Dachsäulen, Türfugen, Griffe und Scheibenwischer. Beim Monza liegen Hutze und Lüftungsschlitze jetzt auf dem Blech.
- Der Co-Pilot sagt **Steilrampen** nicht mehr an, das Schild bleibt.

### Co-Pilot, Schmutz, Autoklassen, schneller Start (2027-01-01)
- **Co-Pilot:** Deutsche Funkansagen zu Kurven, Hindernissen, Joker und letzter Runde, mit Rauschen und Knacken. Dicht aufeinanderfolgende Stellen werden zu einem Funkspruch verbunden („Scharf links, dann Sprung“). Abschaltbar in den Einstellungen (`scripts/co_pilot.gd`, Clips aus `tools/make_copilot.py`).
- **Schmutz und Schäden:** Autos werden je nach Untergrund schmutzig, bekommen Beulen und rauchen nach harten Treffern. Nur Optik, zu jedem Start ist das Auto wieder heil (`scripts/car_wear.gd`).
- **Autoklassen:** C, B, B+, A und S haben eigene Zielzeiten für Etappen, Meisterschaften und Bergrennen.
- **Schneller Start im Browser unter Windows:** Ungenutzte Shader-Varianten werden nicht mehr gebaut (`html/head_include` in `export_presets.cfg`), Strecken teilen sich ihre Shader. Erster Start in Firefox auf dem Testrechner: 10 statt 74 Sekunden.
- **Startampel:** Das Fenster bleibt immer gleich groß, egal welcher Text darin steht.
- **Keine Ruckler mehr** an der Ampel, nach dem Start und beim ersten Aufprall: Alle Effekte werden vor dem Start einmal gezeichnet (`scripts/prewarm.gd`).

### Karriere: Münzen und Freischaltungen (2027-01-01)
- Am Anfang ist nur die Rallye im **Sonnenwald** frei (fünf Etappen und Meisterschaft), mit FIRTH und VALENZA. Alles andere ist ausgegraut und zeigt seinen Preis.
- **Münzen in allen Modi:** Bronze zählt 1, Silber 2, Gold 5 Punkte auf einem gemeinsamen Konto. Jede neue Medaille zahlt einmal, Meisterschaften doppelt, jede weitere Zielankunft eine Bronzemünze. Im Zufallsmodus zählt die Entfernung; die Tagesstrecke zahlt jeden Tag neu.
- Neuer Menüpunkt **FREISCHALTUNGEN** mit drei Modi, drei Landschaften und drei Autos (`scripts/career.gd`).
- **Alle fangen neu an:** Autos und Modi sind wieder gesperrt, das Konto steht auf null. Bestzeiten und Geister bleiben.

### Echte Berge, saubere Übergänge, Fahrhilfe (2027-01-01)
- **Bergrennen:** Pässe rund 35 % höher und steiler (Rampen bis 40 %), tiefe Kamera mit Blick auf Gipfel und Tal, drei Bergketten, Täler mit Feldern und Dörfern, Wolken unterhalb der Straße (`scripts/mountain_view.gd`). Neue Zielzeiten; alte Bergzeiten bleiben gespeichert, zählen aber nicht mehr.
- **Übergänge:** Pfützen, Matsch und Eis folgen jetzt exakt der Straße und werden nicht mehr abgeschnitten. Flüsse enden an ihren Ufern statt in der Luft. Keine eckigen Kanten mehr in Asphalt, Erde und Wiese.
- **Nach dem Ziel** klingt der Motor weich aus; keine Fehlzündungen oder Rempler mehr.
- Neue Einstellung **Fahrhilfe**: Kurzes Antippen richtet das Auto gerade zur Strecke aus. Mit Touch-Steuerung von Anfang an aktiv (`scripts/drive_assist.gd`).

### Spielanleitung (2027-01-01)
- Neuer Knopf **SO GEHT'S** in den Einstellungen: sieben kurze Seiten zu Fahren, Steuerung, den vier Modi sowie Medaillen und Autos (`scripts/help_texts.gd`).

### Umgebungsgeräusche (2027-01-01)
- Leise Kulisse je Landschaft, Wetter, Tageszeit und Höhe (`tools/make_ambience.mjs`): Vögel, Specht und Kuckuck im Wald, Zikaden und Frösche im Regenwald, Wind und rieselnder Sand in der Wüste, pfeifender Wind und Raben im Schnee, Regen und Sturm, nachts Grillen und Eulen.
- Am Berg pfeift der Wind mit jedem Höhenmeter lauter.

### Aus BAUHAUS GP wird TURBO GRAVEL (2027-01-01)
- Neuer Name, neues Logo mit eigenen Buchstaben, neues Icon und eigenes Startbild statt des Godot-Logos (`tools/make_art.mjs`).
- Neuer Ladebildschirm mit Logo und Rasterbalken, auf dem Handy im Hochformat deutlich größer.
- Spielstände bleiben erhalten: Speicherordner und Dateinamen heißen absichtlich weiter wie vorher. Der alte Browser-Cache wird aufgeräumt.
- Bergrennen: Steigung ist jetzt zu sehen und zu spüren. Tiefere Kamera hinter dem Auto mit Blick bergauf, rund 30-50 % mehr Höhenmeter, echte Steilrampen und flachere Kehren, steile Stücke kosten deutlich Tempo. Dazu Höhentafeln alle 25 m, Höhenprofil im HUD und die Ansage STEILRAMPE. Zielzeiten angepasst; alte Berg-Bestzeiten und Ghosts bleiben gespeichert, zählen aber nicht mehr.
- Musik neu: drei eigene Stücke im Stil alter Amiga-500-Rennspiele, mit vier Stimmen, 8-Bit-Samples und schnellen Arpeggien (`tools/make_music.mjs`).

### Aufpralle, Wasser, Signale und Motoren am Limit (2027-01-01)
- Aufpralle aus echten Aufnahmen, je nach Hindernis (Auto, Leitplanke, Fels, Eis, Holz, Fass, Pylone, Reifen, Stroh) und Stärke, mit mehreren Varianten.
- Pfützen, Bäche und nasser Asphalt sind jetzt deutlich zu hören, mit eigenem Fahrgeräusch im Wasser.
- Motoren klingen bei Höchsttempo nicht mehr immer gleich: längerer letzter Gang, Reaktion auf Steigung, Kurven und Untergrund. Kleine Drehzahländerungen wurden vorher verschluckt.
- Valenza neu gemischt.
- Neue Klänge für Menü, Startampel, Checkpoints, Runden und Ergebnisse (Sieg, Podest, Rekord, Ziel, Niederlage).
- Zufallsmodus: dezentes Ticken in den letzten drei Sekunden.

### Echte Motorklänge (2027-01-01)
- Motoren klingen jetzt nach echten Aufnahmen statt nach künstlich erzeugten Tönen: je Auto fünf Schleifen für Leerlauf, Gas und Schiebebetrieb, nach Drehzahl und Gaspedal überblendet (`scripts/engine_sound.gd`).
- Fehlzündungen aus Aufnahmen eines Autos mit Anti-Lag; neues Rollgeräusch auf Schotter, Erde, Sand, Matsch und Schnee.
- Alle Aufnahmen sind CC0; Urheber, Links und Lizenz stehen in `assets/sfx/QUELLEN.md`, das Schneiden übernimmt `tools/make_engine.mjs`.

### Rallye-Cross: Gegner an der Joker-Strecke (2027-01-01)
- Gegner halten an Abzweigung und Einmündung der Joker-Strecke Abstand und sind langsamer, statt hineinzurutschen (vor allem Canyon-Ring).
- Auf der Joker-Strecke bremsen sie vor engen Kurven und vor der Ausfahrt und fangen das Auto danach erst ab.

### Großer Umbau: Rallye, Rallye-Cross, Bergrennen (2027-01-01)
- **Neue Modi:** Rallye, Rallye-Cross, Bergrennen und Zufallsmodus. Rennen, Zeitfahren und der alte GP-Kurs sind entfallen.
- **28 Strecken** im neuen Katalog (`scripts/track_catalog.gd`), Auswahl im Menü nach Biom:
  - **Rallye:** vier Biome mit je fünf Etappen und eigener Meisterschaft. Jedes Biom hat eine Highspeed-, eine technische und eine bergige Etappe. Die vier bisherigen Etappen sind dabei.
  - **Rallye-Cross:** vier Rundkurse gegen drei Gegner über vier Runden, mit Sprunghügeln, Bodenwellen, Wassergraben, Steilkurve und Betonblöcken. Jeder muss einmal pro Rennen die längere **Joker-Runde** fahren, sonst gibt es 15 s Strafe.
  - **Bergrennen:** vier Pässe mit 95 bis 205 m Höhenunterschied. Im Nebelpass lichtet sich der Nebel nach oben, am Gletscherpass beginnt oberhalb der Schneegrenze der Schnee.
- **Biome unterscheiden sich deutlich:** neue Beläge Matsch, Schnee, Eis, nasser Asphalt, Sand- und Schneewehen; eigene Hindernisse, Bepflanzung und Bauten (`scripts/scenery_kit.gd`); Sandsturm in der Wüste. Die Schneenacht heißt jetzt Schneeberge.
- **Tagesstrecke** im Zufallsmodus: Datum bestimmt Strecke, Biom und Wetter, für alle gleich, mit eigenem Tagesrekord.
- **Medaillen** auf allen Strecken, im Rallye-Cross nach Platzierung. Autos: Sapporo mit 3 und Alpen mit 10 Medaillen, Monza mit einer Meisterschaft in Silber. Bereits freigeschaltete Autos sowie Bestzeiten und Geister der vier alten Etappen bleiben erhalten (`scripts/save_game.gd`).
- **Kamera:** Auf Rundkursen dreht sie sich jetzt ganz mit und bleibt hinter dem Auto. Vorher stand sie auf der Gegenrichtung davor.
- **Fehlzündungen** klingen dumpfer und voller: Druckstoß, Nachklang im Rohr und Echo statt hartem Knacken. Erzeugt von `tools/make_backfire.mjs`.
- **Gegner** bremsen früher vor engen Kurven, umfahren Betonblöcke und fahren nach einem Dreher nicht mehr rückwärts weiter.
- **Startampel** steht im Querformat neben der Straße und der Startbogen vor dem Auto, damit beide es nicht mehr verdecken.
- Checkpoint-Streifen versinken in steilen Kurven nicht mehr im Boden.

### Berg und Tal, Auspuff & Hochformat (2027-01-01)
- **Ausgeprägte Höhen je Strecke:** Nordic leicht wellig (bis 10 m), Pine zwei Pässe (bis 32 m), Amber Achterbahn mit Kuppen (41 m Höhenunterschied), Fjord ein 50-m-Pass. Auch der GP-Kurs hat bis zu 8 m Gefälle. Ausdauer-Strecken werden mit der Stufe bergiger.
- **Gelände wirkt aufs Fahren** (`scripts/car_controller.gd`): bergauf weniger, bergab mehr Tempo; auf Kuppen wird das Auto leicht und kann abheben, in Senken hat es mehr Grip. Der Tacho zeigt die Steigung, der Co-Pilot sagt Kuppen und steile Gefälle an. Auf Hügeln zeigt die Kamera mehr Umgebung.
- **Bäche liegen im Talgrund**, kreuzen die Straße an der tiefsten Stelle und fließen von dort bergab.
- Medaillenzeiten und Checkpoint-Zeiten sind an die Steigungen angepasst. Gespeicherte Bestzeiten und Geister bleiben erhalten.
- **Motoren drehen höher** (bis rund 7500–8600 U/min statt etwa 4500).
- **Fehlzündungen** (`scripts/exhaust_fx.gd`) beim Hochschalten, Gaswegnehmen und am Drehzahlbegrenzer vor dem Start. Sapporo, Alpen und Monza spucken dabei kurze Flammen aus den Endrohren.
- **Hochformat:** Die Kamera dreht sich bis 70° (vorher 34°) in Fahrtrichtung mit, das Auto sitzt tiefer im Bild.

### Musik, Motoren & Gegner (2027-01-01)
- **Musik:** drei eigene, nahtlose Stücke für Menü, Rennen/Zeitfahren und Rallye/Ausdauer, mit Überblendung und leiser in Pause und Countdown. Erzeugt von `tools/make_music.mjs`. In den Einstellungen: an, leise oder aus (wird gespeichert).
- **Jedes Auto hat seinen eigenen Motor** (`scripts/engine_sound.gd`): Zylinderzahl, Zündfolge, Auspuffklang und Turbo unterscheiden sich. Dazu hörbare Gangwechsel, bei Turbomotoren mit Abblasgeräusch.
- **Gegner mit Charakter** (`scripts/ai_style.gd`): Valtteri fährt ruhig, Michele greift an und macht öfter Fehler, Stig wird zum Ende hin schneller und verteidigt seine Linie. Unter Druck verbremsen sie sich eher.
- **Weniger Rempeleien:** Gegner scheren zum Überholen aus und lassen einander nebeneinander Platz.

### Medaillen, Meisterschaft, Geister & App (2027-01-01)
- **Geist in der Rallye:** Jede Etappe speichert die eigene Bestfahrt samt Auto. An Checkpoints steht der Vorsprung oder Rückstand.
- **Medaillen:** Bronze, Silber und Gold pro Etappe (`scripts/rally_progress.gd`), sichtbar im Menü, während der Fahrt und im Ergebnis.
- **Meisterschaft:** alle vier Etappen nacheinander mit Gesamtzeit, zu finden hinter Etappe 4 in der Etappenauswahl. Ein Neustart der laufenden Etappe kostet 10 s.
- **Freischaltbare Autos:** Sapporo B22 (Medaille auf 2 Etappen), Alpen 4S (Meisterschaft beenden), Monza B4 (Meisterschaft mit Silber). Gespeicherte Bestzeiten zählen mit.
- **Ausdauer deutlich schwerer:** Die Zeit pro Checkpoint richtet sich nach Kurven und Länge des Abschnitts, nach dem Auto und der Stufe und wird zum Ende hin knapper (`compute_endurance_times()`).
- **Hochformat:** Die Kamera dreht sich leicht in Fahrtrichtung mit. Die Zeitanzeige ragt nicht mehr über den rechten Rand.
- **Vibration** bei Unfall, Landung, Rempler und Boost auf Handy und Controller, abschaltbar (`scripts/haptics.gd`).
- **Als App installierbar** mit eigenem Symbol, Vollbild und Offline-Start. Neue Versionen werden beim Start automatisch geladen.

### Hindernisse & Pfützen (2027-01-01)
- **Hindernisse heben sich von jedem Untergrund ab** (`scripts/hazard_look.gd`): heller Körper, Signalfarbe, dunkle Kontur und leichtes Eigenleuchten. Steine auf der Strecke sind weiß mit gelb-schwarzen Warnstreifen, Reifenstapel orange-weiß und dreilagig, Fässer orange oder gelb mit weißem Band.
- **Steine** sind jetzt ungefähr so breit, wie sie kollidieren, und liegen nicht mehr halb in Pfützen, wenn die andere Straßenseite frei ist.
- **Neue Pfützen:** weiche Form, nasser Rand, helle Wasserkante und gespiegelter Himmel mit Wolken. Die Farben folgen Biom und Tageszeit, bei Regen fallen Tropfenringe.
- **Pfützen wirken nur noch dort, wo Wasser zu sehen ist**, statt in einem Kreis darum herum.

### Menü in zwei Schritten, schnellere Autos (2027-01-01)
- **Neues Startmenü:** Schritt 1 wählt den Modus (Rallye, Rennen, Zeitfahren, Ausdauer), Schritt 2 zeigt nur die passenden Optionen, das Auto und den Startknopf. Zurück per Knopf, `Esc` oder `B`. Q/E wechselt das Auto nur noch in Schritt 2.
- **Jedes Auto ist jetzt ein einziges Mesh mit einem Material** (`scripts/car_model.gd`): `75` → `12` Mesh-Teile pro Auto, im GP-Rennen `665` → `304` Zeichenaufrufe. Die GLB-Dateien bleiben unverändert; zusammengefasst wird beim ersten Laden.
- **Biomwechsel** färbt Boden und Bepflanzung sofort um (`TrackBuilder.apply_scenario_look()`), auch im GP-Rennen, beim Neustart und als Vorschau hinter dem Menü.
- Rennen und Zeitfahren starten ohne eigene Biom-Auswahl immer im Sonnenwald, statt das Biom der zuletzt gewählten Rallye-Etappe zu übernehmen.

### Oberfläche, Kamera & Nacht (2027-01-01)
- **Handy-Bedienung in echter Fingergröße:** Schrift mindestens `11 px`, Buttons mindestens `44 px` (sehr flache Browserfenster: `38 px`), berechnet aus der tatsächlichen Pixeldichte (`BauhausPalette.ui_unit()`). Das geöffnete KI-Menü blendet auf dem Handy unwichtigere Bereiche aus, damit alles auf den Bildschirm passt.
- **Gemeinsames Einstellungsmenü** für Ton, Touch-Tasten und Grafikstufe, erreichbar über Startmenü und Pause (Maus, Touch, Tastatur, Controller). Die Ton-/Touch-Knöpfe liegen nicht mehr über dem Rennen.
- **Freie Sicht:** GP-Kamera zeigt die Strecke höher im Bild, der Tacho sitzt im Touch-Querformat zwischen den Tasten. Das HUD wird auf dem Desktop nicht mehr durch die Handy-Randberechnung eingerückt.
- **Zeitfahren im Hochformat** nutzt jetzt wie das Rennen die Verfolgerkamera.
- **Hellere Nacht** und weich auslaufende Scheinwerferkegel (Shader statt Volumenkörper).
- Symbole, die im Browser als leere Kästchen erschienen (KI-Knopf, „Falsche Richtung“), durch vorhandene Zeichen ersetzt.
- Co-Driver-Anzeige wird nur noch bei einer neuen Ansage neu aufgebaut.

### Performance & Fehlerbehebungen (2027-01-01)
- **Streckenaufbau rund 6× schneller** (`1,2–1,5 s` → `0,19–0,25 s` auf dem Entwicklungs-PC): Die Spline wird in Abschnitte mit Begrenzungsrahmen geteilt, weit entfernte Abschnitte werden bei der Abstandssuche übersprungen (`_build_spline_chunks()`). Davon profitiert auch die Streckenabfrage der Autos (`query_closest()`).
- **Ausdauer-Neustart ohne Neuaufbau:** Gleicher Seed, Schwierigkeitsgrad und Szenario verwenden die vorhandene Strecke weiter. Umgefahrene Fässer und Reifenstapel stehen nach jedem Neustart wieder (`reset_knockables()`).
- **Flüssige Bewegung auf 120/144/165-Hz-Displays:** Physik-Interpolation für Autos, Kamera und Ghost (in `main.gd` aktiviert), ohne Nachziehen bei Respawn und Start.
- **Grafikstufe in der Pause wechseln friert das Auto nicht mehr ein:** Es werden nur Gelände und Vegetation neu gebaut (`rebuild_quality_detail()`). Die gewählte Rallye-Etappe bleibt erhalten.
- **Im Menü gewähltes Wetter und Tag/Nacht** gelten jetzt auch in der Rallye, ohne dass zusätzlich das Biom gewechselt werden muss.
- **Schattenreichweite der Grafikstufen wirkt jetzt** und wird nicht mehr von der Kamera überschrieben.

### Fahrzeuge (Blender) & Auswahl
- **4 neue Rallye-Fahrzeuge** im *Art of Rally*-Stil erstellt und als GLB exportiert, plus Verfeinerung des bestehenden Modells (**markenfreie Hommage-Namen**):
  - **C — Firth MK2 1800** (`car_escort.glb`, 159 km/h) – leichter 70er-Hecktriebler, sehr driftfreudig
  - **B — Valenza HF** (`car_delta_hf.glb`, 172 km/h) – ausgewogener Gruppe-A-Allrounder
  - **B+ — Sapporo B22** (`car_impreza.glb`, 178 km/h) – starker Schotter- & Bach-Spezialist
  - **A — Alpen 4S** (`car_quattro.glb`, 192 km/h) – kurzer Radstand, hoher Schub & Topspeed
  - **S — Monza B4** (`car_body.glb`, 198 km/h) – verfeinertes Gruppe-B-Topmodell mit Side-Pods, Twin-Wing & Diffusor-Finnen
- **Echte 3D-Radhäuser auf allen 5 Fahrzeugen (Blender) & abgestimmter Lenkeinschlag:** Alle 20 Radkästen (vorn & hinten, inkl. Kotflügel, `Hull`, `Well`, `Skirt`, `SidePod`, Unterboden & Seitenstreifen) wurden per Boolean sauber ausgefräst und der visuelle Lenkeinschlag auf `0.35 rad` (`~20°`) begrenzt – **0 Überschneidungen** bei allen 5 Modellen.
- Neuer zentraler Fahrzeugkatalog (`scripts/car_catalog.gd`) mit individuellen Physik-Werten, Radpositionen, Spurweiten und Lackierungen.
- **Fahrzeugauswahl im Startmenü** mit **rotierender Live-3D-Vorschau** (`SubViewport` + eigene Mini-Beleuchtung & Drehteller, `UPDATE_WHEN_VISIBLE` für volle FPS), `<`/`>` (bzw. `Q`/`E`), Tier-Badge, `KM/H`-Anzeige und 4 Wertebalken (*Speed*, *Beschl.*, *Grip*, *Offroad*).
- **Zufällige & anpassbare KI-Gegner im Menü:** Die 3 KI-Autos werden beim Start zufällig gewählt und lassen sich über den **`ZUFALL`**-Button neu mischen oder einzeln per Tipp (`KI 1`–`KI 3`) durch alle 5 Modelle durchschalten.

### Fahrphysik & Startablauf
- **Separate Drift-/Boost-Taste entfernt:** Normales Lenken bei Tempo führt bereits zu geschmeidigen Slides; Anbremsen in Kurven baut den Drift jetzt progressiv per `drift_blend` (`0.0 → 1.0`) auf, statt das Auto sofort querzustellen.
- **Fahrzeugabhängiger Wheelspin beim Anfahren:** Durchdrehende Räder, sofortige Reifenspuren passend zur Spurweite, Rauch/Staub, leichtes Anheben der Nase, dezenter Heck-Wackler bei RWD/Turbo-Modellen und gekoppelter Motor-/Reifensound.
- **Überarbeitete 4-Stufen-Doppelampel** (`ROT → ROT → GELB → ALLE GRÜN`, `RallyStartLights` als Vektor-`_draw()`): startet erst nach beliebiger Taste / Tipp (`BEREIT` → `BELIEBIGE TASTE / TIPPEN`), gebürstetes Gehäuse mit 3 Lampenschächten, Blendschirmen, zufälliger Spannungspause (`0.40–0.95 s`), weichem Fade-Out sowie **Aufheulen/Rauch beim Gasgeben während Rot/Gelb**.
- **Fahrzeugspezifische Start-Drehzahlanzeige (`LaunchRpmGauge`):** 4 runde analoge Zifferblätter passend zur jeweiligen Ära (*Firth MK2*, *Valenza HF*, *Sapporo B22*, *Alpen 4S*) plus digitales 80er-LED-Segment-Display für das Topmodell *Monza B4* – jeweils mit eigenem Optimalbereich und **ausbalanciertem Start-Bonus** (`PERFEKT`: `1.14× / 0.45 s` + `3.2` Impuls statt altem `8.5`-Ruck).
- **Start-/Hang-Wegrollen & 4-Rad-Steigungsauflage:** Solange die Startfreigabe nicht erfolgt ist (`controls_enabled == false`, inkl. `BEREIT`, Ampel & Warten auf erneutes Gas nach Grün), bleibt das Auto fest gebremst (`velocity = 0`). Im Stillstand ohne Gas greift zudem eine sanfte Haltebremse (nur minimales Rollen an extrem steilen Passagen `> 16 %` Gefälle). Zusätzlich tastet `_sample_ground_plane()` jetzt die **exakte Höhe unter allen 4 Rädern** ab (`FL/FR/RL/RR`), neigt Karosserie & Kontaktschatten exakt nach **Steigung (`_road_pitch`) und Seitenneigung im Drift (`_road_roll`)** (inkl. sofortiger Ausrichtung bei Start & Respawn) und richtet auch Reifenspuren in `skidmark_manager.gd` 3D-parallel zur Fahrbahn aus.
- **Debugger-Fehler in der 3D-Fahrzeugvorschau behoben:** Doppelter `SubViewport`-Rebuild beim Menüstart (`set_selected_car`) übersprungen und alte Preview-Nodes vor `queue_free()` sauber ausgehängt (`remove_child`), sodass die 4 `material is null`-Fehler unter D3D12 komplett verschwinden.

### Strecke & Checkpoints
- **3 neue Rallye-Strecken (insgesamt 4 mit Schwierigkeitsstufen)** inkl. Streckenauswahl im Startmenü und separaten Bestzeiten:
  - **1. Nordic Valley** *(LEICHT)* — weites Tal, sanfte Hügel, 2 Bäche
  - **2. Pine Ridge** *(MITTEL)* — Waldgrat mit deutlicher Steigung/Gefälle (`+14 m`), Schotter-Wechsel
  - **3. Amber Canyon** *(SCHWER)* — Sand-Canyon mit Kuppen, Senken & Felsen-Schikanen
  - **4. Fjord Hairpins** *(EXPERTE)* — steiler Gebirgspass (`+22 m`) mit engen Kehren, Felsen & Tonnen
- **Natürliche 3D-Steigungen & Gefälle** (deutlich plastischer auf *Pine Ridge* `+26 m`, *Amber Canyon* `-4..+28 m` und *Fjord Hairpins* `+38 m`, echte 3D-Normalen auf Straße/Bankett, Schwerkraft-Schub bergab / Widerstand bergauf, tiefere Rallye-Kameraperspektive); **Sprungschanzen deaktiviert** (Code bleibt erhalten).
- **Grafik- & Zelt-Fixes:** Endzelt/Tribüne dynamisch außerhalb der echten Ziellinie jeder Strecke platziert (mit `15 m`-Sicherheitsabstand), Gelände tiefer unter der Fahrbahn (`-2.2 m` und Aussparung im Korridor), tief verankerte Leitmauern (`-2.6 m`), Bankette ab Fahrbahnrand (`6.58 m` ohne Zacken auf der Straße), **kartenweite mäandernde Flüsse im durchgehend ausgehobenen Talbett** (`8 m` flaches Flussbett `-1.65 m` unter Wasser, keine Hügel mehr im Fluss), **planierte Furten** (`±19 m`, `140` Segmente), **Curbs an Flussfurten sauber ausgespart**, **Checkpoints mit ≥ 18 m Abstand zu Flüssen**, **Holzpfosten exakt an den sichtbaren Flussufern** (auch bei diagonalen Querungen), **exakte Fluss-Spritzzone**, keine Pfützen an Flussufern sowie **korrekt geneigter Kontaktschatten** unter den Fahrzeugen.
- **Statische & dynamische Hindernisse:** Felsen an Streckenrändern als feste Kollision (`collision_posts`), **Reifenstapel & Ölfässer** als umfahrbare Physik-Props (`knockables`), die beim Treffer weggeschleudert werden.
- **Unveränderliche Co-Driver-Ansagen (`_build_fixed_pacenotes()`):** Kurventyp, Richtung und Hindernis (z. B. `SCHARFE RECHTS`, `LEICHTE LINKS`, `BACH`, `HINDERNIS RECHTS` / `HINDERNIS LINKS` inkl. Fahrspur-Ausweichsymbol) werden einmal fest aus der Streckengeometrie berechnet – nur die Distanz zählt herunter.
- **Rallye-Checkpoints** gehen jetzt komplett von Mauer zu Mauer (Pfosten bündig an den Außenmauern, `22.1 m` Querbalken, `21.6 m` Bodenstreifen inkl. Curb-Anpassung in Kurven).
- **Echte Kollision für Checkpoint-Pfosten** (`TrackBuilder.collision_posts` + `StaticBody3D` auf Layer 1) mit Abprall, Sound, Funken und schwerem Crash bei hohem Tempo.

### Mobile, UI & Kamera
- **Startmenü komplett überarbeitet (Desktop, Mobile-Quer- & Hochformat) mit Rallye-Priorität:**
  - **2-Spalten-Editorial-Layout** auf Desktop (`52 %` Höhe) und Mobile-Landscape (`60 %` Höhe) sowie kompaktes **1-Spalten-Bottom-Sheet** im Mobile-Portrait (`36 %` Höhe, `46 %` mit geöffnetem KI-Menü).
  - **Rallye als Hero-Hauptmodus:** Etappenauswahl (`<` / `>`) und großer goldener **`RALLYE STARTEN`**-Button als erster/fokussierter CTA; Kicker auf `NORDIC GOLDEN HOUR · RALLYE` aktualisiert.
  - **`RENNEN · 3 KI` & `ZEITFAHREN`** als kompakte Sekundär-Reihe darunter; **KI-Gegner-Auswahl (`KI ▾` / `KI ▲`)** platzsparend einklappbar (standardmäßig geschlossen, für Mobile deutlich aufgeräumter).
  - **Eigene 3D-Fahrzeug-Showcase-Karte** rechts (Desktop/Landscape) bzw. darunter (Portrait) mit rotierendem Drehteller, `<`/`>`, `KM/H` und 2×2-Wertebalken.
- **Vollständige Controller-Menüsteuerung (bekanntes Rennspiel-Schema):**
  - **2D-Navigation über alle sichtbaren Buttons** (Etappe, `RALLYE STARTEN`, Sekundär-Buttons, `KI`-Drawer & Auto-Auswahl) per **D-Pad**, **linkem Stick** (Deadzone + Repeat), **Pfeiltasten** und **WASD**.
  - **Bestätigen** mit **`A` / PlayStation-`✕`** oder **Gas-Trigger (`R2 / RT`, mit Flankenerkennung & Start-Guard)**; **Zurück** mit **`B` / Kreis** (schließt `KI`-Menü / setzt Pause fort / zurück ins Menü); **Auto-Schnellwechsel** mit **`L1 / R1`** (wie `Q / E`).
- **Mobile-/Web-Audio-Aussetzer behoben (`sound_manager.gd`, `export_presets.cfg`):**
  - Automatisches **`AudioContext.resume()`** per `html/head_include` (bleibt bei jedem Web-Export erhalten) bei `visibilitychange`, `pageshow`, `focus`, `touchstart`/`touchend`, `pointerdown` & `keydown`.
  - Sauberes App-/Tab-Lifecycle-Handling (`FOCUS_OUT`/`PAUSED` → `stream_paused = true`, `FOCUS_IN`/`RESUMED` → `start_loops()` + automatischer Loop-Neustart bei hängendem Playback).
  - Echte Pause in `stop_loops()`, freier Slot + `stop()` vor `stream`-Wechsel im 8er-SFX-Pool, `is_finite()`-Selbstheilung gegen `NaN`-Vergiftung und gedrosselte `volume_db`/`pitch_scale`-Updates.
- **Deutlich größere UI-Schrift auf dem Handy** über responsives `_apply_responsive_layout()` in `scripts/hud_manager.gd` (separate Profile für Desktop, Handy-Querformat und Hochformat).
- **Aufgeräumte Touch-Steuerung:** `DRIFT`-Button entfernt – im Hochformat jetzt eine große, klare Reihe (`[ ◀ ] [ ▶ ]  [ BRK ] [ GAS ]`), Utility-Buttons sauber unter der Zeitanzeige.
- **Portrait-Verfolgungskamera im KI-Rennen** mit weichem, minimalem Geschwindigkeits-Zoom-Out (`+14%`, konstanter `FOV` ohne Verzerrung).

### Tuning-Ressourcen & Dev-Modus (nur Debug-Builds)
- **Auslagerung in eigene Godot-Resource-Klassen (`.tres`):**
  - `CarTuning` (`scripts/car_tuning.gd`) mit 5 deutlich unterschiedlichen Fahrzeugprofilen in `resources/cars/` (*Firth MK2 1800* verspielter RWD-Drifter, *Valenza HF* präziser Allrounder, *Sapporo B22* Offroad-/Bach-Spezialist, *Alpen 4S* brachialer Turbo-Schub, *Monza B4* schnellstes & schärfstes Topmodell).
  - `SurfaceTuning` (`scripts/surface_tuning.gd`) + `SurfaceCatalog` (`scripts/surface_catalog.gd`) mit 6 Untergrundprofilen in `resources/surfaces/` (`asphalt`, `kies`, `sand`, `erde`, `pfuetze`, `bach`).
  - `CarCatalog` und `CarController` nutzen die `.tres`-Dateien live für Physik, Staub, Reifenspuren und Wheelspin (`apply_tuning()`, `teleport_to_s()`).
- **Touch-bedienbares Dev-Overlay (`scripts/dev_overlay.gd`, `F1` / `` ` `` / `DEV`-Button):**
  - Live-Anzeige für **FPS**, **Draw Calls** und **RAM (MB)** (alle `0.25 s`).
  - **Schieberegler** für aktives Auto, jeden Untergrund (`speed_mult`, `grip_mult`, `drag_add`, `accel_mult`) und Kamera (`FOV`, `Höhe Y`, `Abstand Z`, `Speed-Zoom`).
  - Umschalten von **Szenario** (`GP-KURS` / `RALLYE`), **Tageszeit** (`MORGEN`, `TAG`, `SUNSET`, `NACHT`) und **Wetter** (`KLAR`, `NEBEL`, `REGEN` inkl. Regenpartikeln).
  - Direkt-Sprung zu **Etappe `E1–E4`** sowie **`START`**, **`CP1–CP6`** und **`ZIEL`**.
  - **Speichern** (`user://bauhaus_gp_dev_tuning.json`) und **Zurücksetzen** auf die Original-`.tres`-Werte.
  - **Im Release-Build strikt deaktiviert** (`OS.is_debug_build()`-Guard in `main.gd` und `dev_overlay.gd`).

### Mobile-Optimierung, MultiMesh, Grafikstufen & Ladebildschirm
- **Vegetation per `MultiMeshInstance3D` gebatcht (`track_builder.gd`):** Kiefern, Birken und Hügelfelsen werden einmalig als Mesh-Teile gecacht (`_get_mesh_parts`) und als **MultiMesh-Batches** gerendert → **1.752 → 486 `MeshInstance3D` (−72 %)**, **2.447 → 926 Nodes (−62 %)** und **1.643 → 376 Schatten-Meshes (−77 %)**.
- **Deutlich kürzere Ladezeiten:** Spatial-Hash-Grid (`16 m` Zellen) über die Spline-Segmente, kein doppeltes `_closest_track_dist_y()` mehr pro Terrain-Vertex sowie statischer `.glb`-Szenen-Cache → **Rally Stage 0: `3.604 ms → 1.529 ms` (`HOCH`, −58 %), `1.052 ms` (`MITTEL`, −71 %), `599 ms` (`NIEDRIG`, −83 %)**.
- **3 Grafikstufen (`NIEDRIG`, `MITTEL`, `HOCH`, `scripts/graphics_settings.gd`):** Dauerhaft gespeichert in `user://bauhaus_gp_settings.json`, umschaltbar im **Pausenmenü** und im **Dev-Overlay** (steuert Schatten, Schatten-Distanz, Terrain-Auflösung, Vegetationsdichte, Partikel, Post-Processing und `scaling_3d_scale`). Standard auf Web/Mobile: **`MITTEL`**.
- **Ladebildschirm mit Fortschrittsbalken (`hud_manager.gd`, `main.gd`):** Kurzer, responsiver Bauhaus-Ladebildschirm (`0 % → 100 %`) beim Wechsel **Menü → Strecke** und **Strecke → Menü**. Da der Web-Export ohne Threads läuft (`variant/thread_support=false` für GitHub Pages ohne COOP/COEP-Header), wird der Streckenaufbau **frame-weise progressiv in 8 Stufen** (`build_begin()` / `build_step()`) abgearbeitet – ohne Einfrieren und Web-sicher.

### Eigene Menü-Layouts (Safe Areas) & Web-Vollbild
- **3 eigenständige Menü-Profile mit Live-Wechsel beim Drehen (`hud_manager.gd`):**
  - **`desktop` (PC):** kompaktes 2-Spalten-Editorial-Menü unten links (`rally_h=58 px`), Tastatur-/Controller-Hinweis.
  - **`mobile_landscape` (Mobile quer):** flaches 2-Spalten-Layout über volle Breite innerhalb der linken/rechten/unteren **Safe Areas** (`rally_h=82 px`, gut erreichbare Touch-Flächen).
  - **`mobile_portrait` (Mobile hochkant):** 1-spaltiges Bottom-Sheet innerhalb der **Safe Areas** mit großen Touch-Buttons (`rally_h=134 px`).
  - Safe-Area-Abstände (`DisplayServer.get_display_safe_area()`) werden auch auf das Renn-HUD (oben links/rechts, unten links/rechts & Touch-Abstand) angewendet.
- **Web-Vollbild-Button im Startmenü:** Prüft im Browser `document.fullscreenEnabled || document.webkitFullscreenEnabled`, schaltet zwischen **`VOLLBILD`** und **`FENSTER`** um (inkl. `Esc`-Polling). Wo der Browser kein Vollbild erlaubt (z. B. iOS Safari), wird der Button ausgeblendet und der Hinweis **„Vollbild hier nicht verfügbar · Tipp: Zum Home-Bildschirm“** angezeigt.

### Neuer Modus: Ausdauer
- **Extra-lange Ausdauer-Etappe (`track_builder.gd`):** `1154,8 m` (**1,91×** so lang wie Rallye Stage 0) mit **10 Checkpoints**, 2 Flussfurten, Steigungen/Gefällen und Hindernissen (`ENDURANCE_STAGE_INDEX = 99`).
- **Countdown & Checkpoint-Zeitbonus (`main.gd`):** Start mit **`30,0 s`**, jeder Checkpoint addiert **`+14,0 s`** (`+14 SEKUNDEN!`-Banner). Bei **`0,0 s`** endet das Rennen sofort (`ZEIT ABGELAUFEN` / `NEUER REKORD!`).
- **Deutliche Restzeit-Anzeige & Bestdistanz (`hud_manager.gd`):** Restzeit oben rechts wechselt von Grün → Gelb (`≤ 10 s`) → pulsierendes Rot (`≤ 5 s`); weiteste Distanz wird dauerhaft in `user://bauhaus_gp_endurance.json` gespeichert.
- **Startmenü-Button `AUSDAUER`** direkt in der sekundären Modus-Reihe (responsiv auf PC, Mobile quer & hochkant).
- **Prozeduraler Ausdauer-Randomizer in 3 Schwierigkeitsgraden (`track_builder.gd`, `main.gd`, `hud_manager.gd`):**
  - Neuer Umschalt-Button **`LEICHT` / `MITTEL` / `SCHWER`** direkt neben `AUSDAUER`. Jeder neue Lauf würfelt einen zufälligen Seed (`#1000–#9999`), angezeigt im Ladebildschirm und HUD.
  - **`LEICHT`:** Start `35 s`, Bonus `+16 s`, `~987–1045 m`, `7–8` Checkpoints, 1 Bach, sanfte Kurven & Hügel.
  - **`MITTEL`:** Start `30 s`, Bonus `+14 s`, `~1198–1271 m`, `9–10` Checkpoints, 2 Bäche, ausgewogene Kurven.
  - **`SCHWER`:** Start `26 s`, Bonus `+12 s`, `~1499–1533 m`, `12–13` Checkpoints, 2 Bäche, enge Kehren & mehr Hindernisse.
  - Streng monotones `-Z`-Layout (0 Selbstüberschneidungen in 15 getesteten Seeds), dynamischer Checkpoint-Abstand, Flüsse nur auf Nord–Süd-Abschnitten und getrennte Bestdistanz pro Schwierigkeitsgrad (`best_by_diff`).

### Audio, Pfützen & Wasserspritzer
- **Natürliche, leisere Wassergeräusche mit Variation (`sound_manager.gd`):** Alle drei Wasser-SFX (`play_splash`, `play_water_enter`, `play_water_exit`) sind weicher doppelt gefiltert, spürbar leiser (`−8 dB` gegenüber vorher) und variieren leicht in Tonhöhe und Lautstärke.
- **Betontes Hochdrehen vor dem Start (`sound_manager.gd`, `main.gd`):** `update_car_audio(..., revving_at_line=true)` hebt Lautstärke und Drehzahl-Pitch während der Startampel und beim Warten auf erneutes Gas deutlich an.
- **Abwechslungsreiche Pfützen (`track_builder.gd`):** 8 unterschiedliche Pfützengrößen und organische Formen (längliche Spurrillen, breite Lachen, gedrehte Flecken) mit eigenem `shape_seed`-Shaderparameter (`radii=[2.24, 2.75, 3.93, 2.23, 3.19, 2.8, 3.17, 1.55]`).
- **Tempoabhängige seitliche Wasserspritzer (`car_controller.gd`):** Bei allen Wasserdurchfahrten (Pfützen **und** Bäche) spritzen die Partikel nach außen zur Seite weg – Stärke, Richtung und Tropfengröße skalieren dynamisch mit der Geschwindigkeit (`vel=1.97` langsam → `vel=7.88` schnell).

### Biom-Szenarien (`.tres`), Nacht-Scheinwerfer, Unwetter & GPU-Staub
- **Neue `ScenarioTuning`-Resource (`scripts/scenario_tuning.gd`) + `ScenarioCatalog` (`scripts/scenario_catalog.gd`)** mit 4 Szenarien in `resources/scenarios/`:
  - **Sonnenwald** (`sunset`, erlaubt: `clear`, `fog`, `rain`)
  - **Regenwald** (`day`, erlaubt: `rain`, `storm`, `fog`)
  - **Wüste** (`day`, erlaubt: `clear`, `fog` — kein Regen/Schnee)
  - **Schneenacht** (`night`, erlaubt: `snow`, `clear`, `fog`, `storm`, **Scheinwerfer an**)
- **Steuert pro Etappe** Licht, `WorldEnvironment`, Himmel, Nebel, Terrain-Farbpalette (`meadow_olive`, `meadow_gold`, `moss_deep`, `ridge_rock`), Vegetations-Mix/Dichte (`birch_ratio`, `tree_density_mult`, `rock_density_mult`) sowie erlaubte Wetterarten.
- **Nachtmodus mit Scheinwerfern (`car_controller.gd`):** Doppel-`SpotLight3D` (ohne Schatten für Web/Mobile-Speed) plus leuchtende Scheinwerfer-Linsen und additive Lichtkegel.
- **Schnee & Unwetter mit Blitz und Donner (`main.gd`, `sound_manager.gd`):** Kamera-gekoppelter Schneefall, periodische Himmels-Blitze (`key_sun` + `ambient_light` Puls) und synthetisiertes Donnergrollen (`play_thunder()`).
- **Staub mit `GPUParticles3D` (+ sparsamer Fallback):** Auf Desktop (`Forward+`) aktive `GPUParticles3D`-Staubwolken (`ParticleProcessMaterial`); auf Web/Mobile (`gl_compatibility`) automatischer Fallback auf leichtgewichtige `CPUParticles3D`.
- **Dev-Overlay erweitert:** Biom-Szenario-Umschalter (`Sonnenwald`, `Regenwald`, `Wüste`, `Schneenacht`) sowie `UNWETTER` & `SCHNEE` – nicht erlaubte Wetterarten werden automatisch ausgegraut & gesperrt.
- **Startmenü angepasst (`hud_manager.gd`, `main.gd`):**
  - Neue **`BIOM`**- und **`WETTER`**-Buttons direkt in der Rallye-Karte (schaltet Live im Hintergrund um; Wetter zeigt nur die für das gewählte Biom erlaubten Arten).
  - Eigene **`AUSDAUER · ZUFALL`**-Reihe mit 3 direkten Schwierigkeits-Buttons (**`LEICHT`**, **`MITTEL`**, **`SCHWER`**) – touch-groß auf Mobile quer & hochkant und voll per Controller navigierbar.
- **Nacht-Scheinwerfer gefixt & `TAG`/`NACHT`-Schalter ergänzt (`car_controller.gd`, `main.gd`, `hud_manager.gd`):**
  - **Fix:** Die Lichtkegel-`CylinderMesh` standen vorher um `180°` verkehrt herum (`-90°` statt `+90°` X-Rotation); jetzt sitzt die schmale Spitze direkt am Scheinwerfer und der Kegel fächert `13,5 m` nach vorn auf.
  - Deutlich kräftigere `SpotLight3D` (`light_energy=14.0`, `spot_range=44.0`, `spot_angle=36.0`), dunklerer echter Nachthimmel für starken Kontrast und rote **Rücklichter**.
  - Neuer **`TAG`/`NACHT`**-Toggle direkt im Startmenü (kombinierbar mit jedem Biom), Beschriftungen gekürzt (`SONNENWALD`, `KLAR`, `TAG`/`NACHT`) und überflüssige Hinweiszeile im Hochformat ausgeblendet.
- **Natürliche Belichtung & satter Kontrast statt ausgewaschenem Look (`main.gd`, `graphics_settings.gd`, `resources/scenarios/*.tres`):**
  - `ambient_light_sky_contribution` (`0.40 → 0.18`) und `fog_light_energy` (`0.85 → 0.42`) deutlich abgesenkt, sodass Schatten nicht mehr milchig aufhellen.
  - `tonemap_exposure`, `sun_energy`, `ambient_energy` und `bounce_energy` über alle 4 Biom-Szenarien und 3 Grafikstufen harmonisch gedrosselt (*Sonnenwald* `exp=0.76`, *Regenwald* `exp=0.78`, *Wüste* `exp=0.72`, *Schneenacht* `exp=0.90`), Terrain-Paletten spürbar tiefer & natürlicher abgestimmt.
- **Zufalls-Ausdauer (`ENDURANCE`) spürbar schwerer & fahrzeugabhängig berechnet (`track_builder.gd`, `main.gd`, `hud_manager.gd`):**
  - `compute_endurance_timers()` skaliert Startzeit und Checkpoint-Bonus exakt nach `max_speed` & `accel` des gewählten Autos (`Firth MK2` bis `Monza B4`).
  - Auf **`SCHWER`** liegt der Zeitbonus jetzt knapp unter der normalen Schnittzeit (`0.98×`), sodass jeder Checkpoint nur mit sauberer Linie gerade noch erreichbar ist (z. B. *Monza B4*: `start=8.9 s`, `+5.7 s` pro `145 m`-Abschnitt; *Firth MK2*: `start=13.2 s`, `+8.9 s`).
  - Strecken selbst anspruchsvoller: größere Kurvenamplitude (`x_amp=38/52/66`), kürzere Segmentabstände (`z=32..40 m` auf `SCHWER`), mehr Felsen & Tonnen (`boulders=5/10/16`, `props=16/24/32`) und größere CP-Abstände (`135/140/145 m`).
  - Zeitbonus-Banner zeigt jetzt Zehntelsekunden (`+5.7 SEKUNDEN!`).
