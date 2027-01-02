class_name HelpTexts
extends RefCounted

## Pages of "SO GEHT'S" in the settings: [button, [[heading, text], ...]].
## Numbers that belong to the rules come from the code, so they never get out of date.

static func pages() -> Array:
	var v: Array[int] = Career.COIN_VALUES
	return [
		["FAHREN", [
			["Start", "Halte die Nadel vor der Ampel mit dosiertem Gas im grünen Bereich. Bei LOS kurz loslassen und neu Gas geben: Das gibt Extra-Schub. Wer nur gedrückt hält, fährt später und ohne Schub los."],
			["Drift und Turbo", "Fahre mindestens 60 km/h, lenke in die Kurve, lass GAS ganz kurz los und drücke es gleich wieder. Im Drift lenkst du frei weiter. Gelbe Funken sind Turbo Stufe 1, blaue Stufe 2. Lass GAS noch einmal kurz los und drücke es wieder: Der Drift endet mit einem kleinen Schub. Bremsen oder ein harter Aufprall löschen ihn."],
			["Untergrund", "Asphalt hat am meisten Halt, Eis und Pfützen am wenigsten. Matsch, Bäche und Verwehungen bremsen. Beim Tacho steht, worauf du gerade fährst."],
			["Ansagen", "Oben erscheint, was als Nächstes kommt: Kurven, Sprünge, Bäche und Hindernisse. Rot heißt: stark bremsen. Der Co-Pilot sagt es dir auch über Funk, abschalten kannst du ihn in den Einstellungen."],
			["Üben", "PROBEFAHRT in der Werkstatt, auch mit gesperrten Autos. Vier Spuren führen in die Bereiche. Ohne Zeiten und Punkte."],
		]],
		["STEUERUNG", [
			["Tastatur", "WASD oder Pfeile: fahren und lenken  ·  Leertaste oder Umschalt: Drift\nH: Hupe  ·  R: zurück auf die Strecke  ·  Esc: Pause"],
			["Handy", "Links lenken, du kannst den Daumen zwischen den Pfeilen schieben. Rechts GAS und BREMSE. Drift: in der Kurve GAS kurz loslassen und wieder drücken, zum Beenden genauso. Über der Lenkung sitzt die Hupe, oben rechts zurücksetzen und Pause."],
			["Fahrhilfe", "Kurzes Antippen der Lenkung richtet das Auto gerade zur Strecke aus. An und aus in den Einstellungen."],
			["Schlittern", "Unter Gas kommt das Heck in der Kurve herum. Lenke gegen oder geh kurz vom Gas. FIRTH, ALPEN und MONZA sind am wildesten, SAPPORO und VALENZA am gutmütigsten."],
			["Controller", "Gamepads funktionieren auch. Im Menü wählst du mit Steuerkreuz und A, zurück geht es mit B. Gehupt wird mit R1."],
		]],
		["RALLYE", [
			["Darum geht es", "Fahre allein von A nach B, so schnell du kannst. Es gibt vier Länder mit je fünf Etappen: Schweden, Wales, Marokko und Norwegen."],
			["Checkpoints", "An jedem Checkpoint siehst du, wie viel schneller oder langsamer du als bei deiner Bestzeit bist. Der durchsichtige Geist fährt deine beste Fahrt nach, abschalten kannst du ihn in den Einstellungen."],
			["Engstellen und offene Stellen", "Die Straße wird mal breiter, mal enger. Wo die Leitplanke fehlt, bremst dich die Wiese, und dahinter liegt der Graben. Dort stehen Zuschauer mitten auf der Strecke und springen erst kurz vor dir zur Seite."],
			["Meisterschaft", "Alle fünf Etappen eines Landes hintereinander, für die Medaille zählt nur die Gesamtzeit. Für alle Etappen zusammen hast du %d Neustarts." % RallyProgress.CHAMP_RESTARTS],
			["Service", "In der Meisterschaft bleiben Schäden an Motor, Lenkung, Fahrwerk und Reifen. Zwischen den Etappen kannst du reparieren, das kostet Zeit auf deinem Konto. Leichte Rempler und Tonnen sind frei."],
		]],
		["RALLYE-CROSS", [
			["Darum geht es", "Rundkurs gegen drei Gegner in deiner Autoklasse. Es zählt die Platzierung: Platz 1 bis 3 bringen Gold, Silber und Bronze."],
			["Joker-Runde", "Jeder Fahrer muss mindestens einmal im Rennen den längeren Umweg fahren, die Joker-Runde. Ein Schild zeigt die Abzweigung. Vergisst du sie, kostet das %d Sekunden." % int(RallyProgress.JOKER_PENALTY)],
			["Tipp", "Nimm den Joker, wenn du im Pulk steckst. Dann hast du freie Fahrt."],
		]],
		["BERGRENNEN", [
			["Darum geht es", "Vier Pässe, nur bergauf, gegen die Uhr. Kurve folgt auf Kurve, und auf der Fahrbahn liegt Steinschlag."],
			["Steigung", "Steile Rampen kosten Tempo, schwache Motoren mehr als starke. Bremse vor den Kehren an, aus ihnen heraus zieht das Auto kräftig."],
			["Höhe", "Das Höhenprofil und die Tafeln am Straßenrand zeigen, wie weit du schon oben bist. Auf dem Gletscherpass beginnt weiter oben der Schnee."],
		]],
		["WÜSTE", [
			["Darum geht es", "Vier Etappen ohne feste Straße. Fahre durch alle Tore in der richtigen Reihenfolge, den Weg dazwischen suchst du dir selbst aus. Die Piste führt außen herum, der gerade Weg geht über Dünen und Sprungkuppen."],
			["Pfeil und Karte", "Der Pfeil zeigt zum nächsten Tor, die kleine Karte alle Tore und deinen Standort. Lässt du ein Tor aus, zählt die Fahrt erst weiter, wenn du es nachholst."],
			["Fahrzeuge", "Crossbike und Buggy springen weit, Enduro und Geländewagen sind ausgewogen, der Truck pflügt durch. Sie gehören nur zur Wüstentour und sind dort etwa gleich schnell."],
			["Untergrund", "Piste, Kies und Salz sind hart und schnell. Der helle, lose Sand hinter den Dünenkämmen bremst, spring am besten darüber. Rote Fahnen zeigen die Sprungkuppen."],
		]],
		["STADT", [
			["Darum geht es", "Fünf Etappen durch Lissabon: nur Asphalt, Häuser bis an die Straße und keine Auslaufzonen. Du fährst deine Rallye-Autos."],
			["Hindernisse", "Betonblöcke stehen fest, der Co-Pilot sagt an, auf welcher Seite sie stehen. Reifen, Fässer und Hütchen fliegen weg, kosten aber Tempo."],
			["Plätze", "Auf den Plätzen steht ein Denkmal in der Mitte. Links oder rechts vorbei ist egal."],
		]],
		["ZUFALL", [
			["Darum geht es", "Jede Fahrt eine neue Strecke. Dir läuft die Zeit davon, jeder Checkpoint gibt neue Sekunden. Wie weit kommst du?"],
			["Schwierigkeit", "Leicht, Mittel und Schwer ändern Strecke und Zeit. Die Zeit wird für dein Auto berechnet, auch langsame Autos haben also eine Chance."],
			["Tagesstrecke", "Jeden Tag eine Strecke, die für alle gleich ist. Du kannst sie beliebig oft versuchen."],
		]],
		["MÜNZEN", [
			["Medaillen", "Auf Etappen und Pässen gibt es Bronze, Silber und Gold für Zielzeiten, im Rallye-Cross für die Plätze, im Zufallsmodus für die Entfernung. Während der Fahrt siehst du, welche Medaille noch drin ist. Jede Autoklasse (C, B, B+, A, S) hat auf jeder Strecke eigene Zielzeiten: Auch im FIRTH ist Gold möglich. Die Reihen im Menü zeigen die beste Medaille jeder Etappe und die Medaille jedes Autos auf der gewählten Strecke."],
			["Münzen", "Jede neue Medaille bringt ihre Münze: Bronze zählt %d, Silber %d und Gold %d Punkte. Gold auf Anhieb bringt alle drei. Meisterschaften zahlen doppelt. Danach gibt es für jede Zielankunft eine Bronzemünze." % [v[1], v[2], v[3]]],
			["Freischaltungen", "Am Anfang sind SCHWEDEN, FIRTH und VALENZA frei. Weitere Modi, Länder und Autos kaufst du im Hauptmenü unter FREISCHALTUNGEN. Jedes Auto hat dort eine Seite mit Werten und der Geschichte seines Vorbilds."],
		]],
		["EXTRAS", [
			["Musik", "Drei Stücke sind von Anfang an frei. Jeder neue Modus und jedes neue Land bringt ein Musikstück mit, das sofort läuft. Im Rennen laufen alle gemischt, in den Einstellungen kannst du dein Lieblingsstück festlegen."],
			["Autos", "Vor dem Start wählst du nur die Klasse. Du fährst dann dein aktuelles Auto dieser Klasse, das du in der GARAGE aussuchst. Autos einer Klasse sind gleich schnell, fahren sich aber verschieden."],
			["Werkstatt", "Sie liegt in der GARAGE: alle Autos mit ihren Werten, dazu Lackierungen, Felgen, Anbauteile und Hupen für deine eigenen. Anprobieren ist gratis, nichts davon macht schneller."],
			["Zeiten teilen", "Wenn du zustimmst, sendet das Spiel deine Zielzeiten anonym, damit die Medaillenzeiten besser passen. An und aus in den Einstellungen, dort steht auch, was genau gesendet wird."],
			["Speichern", "Zeiten, Punkte, Freischaltungen und Umbauten werden auf diesem Gerät gespeichert. Löschst du die Browserdaten, sind sie weg."],
		]],
	]
