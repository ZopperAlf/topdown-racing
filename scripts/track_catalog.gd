class_name TrackCatalog
extends RefCounted

## All tracks as plain data; TrackBuilder turns one entry into a drivable track.
##
## path:    course from start to finish: ["S", metres] straight, ["L"/"R", degrees, radius] bend. North is ahead.
## pts:     alternative to path: control points of a curve [x, y, z] (closed loop for Rallye-Cross)
## h:       height profile [share of the length, metres]; max_slope limits it
## surf:    road surface from a share of the length on: A asphalt, W wet asphalt, K gravel, E earth, M mud,
##          S sand, N snow, I ice
## crests:  short jump crests [share, metres]      streams: fords (share), moved to the valley floor nearby
## puddles, boulders, props, patches: number of puddles, solid obstacles, movable obstacles, soft spots
## villages: shares where the road squeezes between houses; bridges: [share, "river" or "lane" below]; both look for a
##          good spot nearby and are left out if there is none
## time / weather: conditions; the biome's own ones if missing
## rev:     raised when the course changes: old times and ghosts no longer count, medals stay
## legacy:  number of the stage before 2027-01: keeps its saved times and ghost

const DIFF_COLORS := { "LEICHT": Color("#38A882"), "MITTEL": Color("#4A85B5"), "SCHWER": Color("#E09F26"), "EXPERTE": Color("#D9422C") }

## Shown as Schweden, Wales, Marokko and Norwegen; the ids stay, saved results use them.
const BIOMES: Array[String] = ["sonnenwald", "regenwald", "wueste", "schneenacht"]

const RALLY: Array[Dictionary] = [
	# --- SCHWEDEN ---
	{
		"id": "nordic_valley", "name": "Nordic Valley", "biome": "sonnenwald", "difficulty": "LEICHT", "legacy": 0,
		"desc": "Weites Tal · sanfte Hügel · 2 Bäche",
		"pts": [[-6, 0, 72], [-6, 2, 38], [22, 7, 14], [6, 10, -16], [-34, 8.5, -26], [-42, 5, -56], [4, 2.5, -66], [42, -0.5, -84], [36, 0.5, -122], [-14, 7, -138], [-48, 6, -168], [-22, -2, -206], [28, 4, -222], [38, 9.5, -258], [4, 7, -296]],
		"surf": [[0, "A"], [0.16, "K"], [0.34, "E"], [0.56, "K"], [0.87, "A"]],
		"max_slope": 0.19, "crests": [], "streams": [0.47, 0.74], "puddles": 4, "boulders": 2, "props": 10, "patches": 0,
	},
	{
		"id": "erntestrasse", "rev": 3, "name": "Erntestraße", "biome": "sonnenwald", "difficulty": "LEICHT",
		"desc": "Feldwege · rechtwinklige Abzweige und Schikanen",
		"path": [["S", 90], ["R", 62, 36], ["S", 50], ["L", 88, 26], ["S", 80], ["R", 40, 44], ["S", 20], ["L", 58, 30], ["S", 90], ["R", 90, 24], ["S", 34], ["L", 86, 26], ["S", 100], ["R", 30, 50], ["S", 16], ["L", 44, 34], ["S", 60], ["R", 76, 28], ["S", 80]],
		"h": [[0, 0], [0.12, 4], [0.28, 11], [0.4, 5], [0.55, 9], [0.68, 15], [0.82, 6], [1, 3]],
		"surf": [[0, "A"], [0.3, "K"], [0.62, "A"]],
		"max_slope": 0.16, "crests": [[0.454, 1.1], [0.676, 1.2]], "streams": [], "puddles": 2, "boulders": 4, "props": 16, "patches": 0, "bridges": [[0.42, "lane"]],
	},
	{
		"id": "muehlenwinkel", "rev": 2, "name": "Mühlenwinkel", "biome": "sonnenwald", "difficulty": "MITTEL",
		"desc": "Eng und technisch · Furt an der Mühle", "time": "morning", "weather": "fog",
		"path": [["S", 50], ["R", 44, 30], ["S", 30], ["R", 40, 26], ["S", 40], ["L", 164, 24], ["S", 100], ["R", 86, 26], ["S", 50], ["R", 70, 24], ["S", 66], ["L", 120, 22], ["S", 24], ["L", 36, 40], ["S", 60], ["R", 80, 28], ["S", 70]],
		"h": [[0, 3], [0.15, 8], [0.3, 13], [0.5, 1], [0.66, 9], [0.82, 15], [1, 11]],
		"surf": [[0, "A"], [0.1, "K"], [0.45, "E"], [0.7, "K"]],
		"max_slope": 0.21, "crests": [], "streams": [0.5], "puddles": 5, "boulders": 6, "props": 16, "patches": 1, "villages": [0.25],
	},
	{
		"id": "huegelland", "rev": 3, "name": "Hügelland", "biome": "sonnenwald", "difficulty": "SCHWER",
		"desc": "Auf und ab · fünf Sprungkuppen", "time": "day",
		"path": [["S", 90], ["L", 56, 34], ["S", 40], ["R", 88, 28], ["S", 60], ["L", 70, 30], ["S", 24], ["R", 44, 36], ["S", 60], ["L", 92, 26], ["S", 36], ["R", 104, 26], ["S", 50], ["L", 58, 32], ["S", 20], ["R", 46, 32], ["S", 80]],
		"h": [[0, 0], [0.1, 14], [0.2, 4], [0.32, 24], [0.44, 7], [0.55, 27], [0.66, 9], [0.78, 31], [0.9, 12], [1, 10]],
		"surf": [[0, "K"], [0.55, "E"], [0.75, "K"]],
		"max_slope": 0.32, "crests": [[0.054, 1.3], [0.312, 1.4], [0.51, 1.4], [0.752, 1.5], [0.941, 1.2]], "streams": [], "puddles": 2, "boulders": 7, "props": 18, "patches": 0, "bridges": [[0.6, "river"]],
	},
	{
		"id": "sonnwend", "rev": 3, "name": "Sonnwend-Finale", "biome": "sonnenwald", "difficulty": "EXPERTE",
		"desc": "Langes Finale · alles auf einer Strecke", "weather": "rain",
		"path": [["S", 80], ["R", 50, 44], ["S", 24], ["L", 84, 30], ["S", 40], ["R", 95, 28], ["S", 20], ["L", 100, 25], ["S", 50], ["R", 62, 32], ["S", 16], ["L", 44, 34], ["S", 80], ["R", 88, 26], ["S", 24], ["L", 92, 26], ["S", 36], ["R", 98, 26], ["S", 30], ["L", 62, 32], ["S", 14], ["R", 48, 32], ["S", 90]],
		"h": [[0, 0], [0.1, 9], [0.22, 2], [0.36, 20], [0.48, 28], [0.58, 10], [0.68, 1], [0.8, 17], [0.9, 24], [1, 18]],
		"surf": [[0, "W"], [0.2, "K"], [0.45, "E"], [0.6, "W"], [0.74, "K"]],
		"max_slope": 0.27, "crests": [[0.221, 1.2], [0.54, 1.3], [0.946, 1.2]], "streams": [0.22, 0.68], "puddles": 8, "boulders": 10, "props": 24, "patches": 2, "villages": [0.42],
	},
	# --- WALES ---
	{
		"id": "farnpfad", "rev": 3, "name": "Farnpfad", "biome": "regenwald", "difficulty": "LEICHT",
		"desc": "Kurvenfolgen durch dichtes Grün · 2 Bäche",
		"path": [["S", 60], ["L", 48, 36], ["S", 24], ["R", 70, 32], ["S", 40], ["R", 68, 34], ["S", 50], ["L", 116, 28], ["S", 36], ["R", 56, 34], ["S", 16], ["L", 62, 30], ["S", 60], ["R", 96, 28], ["S", 30], ["L", 70, 34], ["S", 70]],
		"h": [[0, 4], [0.14, 9], [0.32, 0], [0.5, 12], [0.7, 1], [0.86, 9], [1, 7]],
		"surf": [[0, "E"], [0.3, "M"], [0.45, "E"], [0.8, "K"]],
		"max_slope": 0.2, "crests": [], "streams": [0.32, 0.7], "puddles": 6, "boulders": 4, "props": 10, "patches": 2, "villages": [0.52],
	},
	{
		"id": "monsunpiste", "rev": 3, "name": "Regenpiste", "biome": "regenwald", "difficulty": "MITTEL",
		"desc": "Nasser Asphalt · Kurvenfolgen mit Aquaplaning", "weather": "rain",
		"path": [["S", 110], ["L", 56, 40], ["S", 24], ["R", 94, 28], ["S", 80], ["L", 40, 50], ["S", 16], ["R", 62, 32], ["S", 90], ["L", 110, 25], ["S", 40], ["R", 76, 28], ["S", 20], ["L", 48, 36], ["S", 100], ["R", 84, 28], ["S", 30], ["L", 62, 34], ["S", 80]],
		"h": [[0, 0], [0.2, 10], [0.36, 2], [0.55, 14], [0.72, 3], [0.88, 11], [1, 8]],
		"surf": [[0, "W"], [0.42, "K"], [0.58, "W"]],
		"max_slope": 0.17, "crests": [[0.272, 1.1]], "streams": [0.72], "puddles": 8, "boulders": 6, "props": 14, "patches": 0, "bridges": [[0.45, "river"]],
	},
	{
		"id": "schlammgraben", "rev": 2, "name": "Schlammgraben", "biome": "regenwald", "difficulty": "SCHWER",
		"desc": "Tiefer Matsch · enge Kehren · umgestürzte Bäume", "weather": "storm",
		"path": [["S", 46], ["L", 84, 26], ["S", 56], ["R", 84, 24], ["S", 34], ["R", 76, 26], ["S", 90], ["L", 156, 24], ["S", 70], ["R", 80, 24], ["S", 60], ["L", 50, 30], ["S", 24], ["R", 128, 24], ["S", 40], ["L", 78, 34], ["S", 60]],
		"h": [[0, 8], [0.16, 14], [0.34, 2], [0.52, 11], [0.7, 0], [0.85, 10], [1, 12]],
		"surf": [[0, "E"], [0.14, "M"], [0.5, "E"], [0.62, "M"], [0.9, "E"]],
		"max_slope": 0.23, "crests": [], "streams": [0.34, 0.7], "puddles": 7, "boulders": 8, "props": 14, "patches": 4, "villages": [0.5],
	},
	{
		"id": "pine_ridge", "name": "Pine Ridge", "biome": "regenwald", "difficulty": "SCHWER", "legacy": 1,
		"desc": "Zwei Pässe · steil hinauf und hinab",
		"pts": [[-4, 0, 78], [-4, 4, 40], [24, 13, 12], [36, 23, -22], [6, 30, -42], [-28, 32, -68], [-42, 21, -104], [-12, 8, -128], [28, 0.5, -148], [46, 6, -184], [14, 15, -214], [-24, 25, -238], [-30, 31, -278], [4, 19, -316], [22, 9, -346]],
		"surf": [[0, "A"], [0.16, "K"], [0.34, "E"], [0.56, "M"], [0.7, "K"], [0.87, "A"]],
		"max_slope": 0.30, "crests": [[0.85, 1.1]], "streams": [0.55], "puddles": 5, "boulders": 5, "props": 16, "patches": 0,
	},
	{
		"id": "donnerwald", "rev": 2, "name": "Donnerwald", "biome": "regenwald", "difficulty": "EXPERTE",
		"desc": "Langes Finale · Gewitter bei Nacht", "time": "night", "weather": "storm",
		"path": [["S", 90], ["L", 50, 60], ["S", 60], ["R", 96, 36], ["S", 50], ["L", 110, 26], ["S", 36], ["R", 84, 32], ["S", 110], ["L", 40, 90], ["S", 90], ["R", 78, 40], ["S", 30], ["L", 104, 26], ["S", 44], ["R", 92, 30], ["S", 60], ["L", 46, 70], ["S", 110]],
		"h": [[0, 0], [0.12, 13], [0.26, 3], [0.4, 22], [0.5, 27], [0.64, 1], [0.78, 20], [0.9, 29], [1, 22]],
		"surf": [[0, "W"], [0.18, "M"], [0.36, "E"], [0.5, "K"], [0.66, "M"], [0.82, "W"]],
		"max_slope": 0.28, "crests": [[0.45, 1.2], [0.92, 1.3]], "streams": [0.26, 0.64], "puddles": 8, "boulders": 9, "props": 20, "patches": 4, "bridges": [[0.5, "lane"]],
	},
	# --- WÜSTE ---
	{
		"id": "duenenweg", "rev": 3, "name": "Dünenweg", "biome": "wueste", "difficulty": "LEICHT",
		"desc": "Kurven und weiche Wellen über die Dünen",
		"path": [["S", 70], ["R", 50, 36], ["S", 24], ["L", 66, 32], ["S", 50], ["R", 92, 28], ["S", 60], ["L", 104, 30], ["S", 40], ["R", 64, 32], ["S", 20], ["L", 40, 40], ["S", 70], ["R", 76, 30], ["S", 30], ["L", 58, 34], ["S", 70]],
		"h": [[0, 0], [0.12, 7], [0.22, 2], [0.34, 10], [0.46, 3], [0.58, 12], [0.7, 4], [0.84, 11], [1, 5]],
		"surf": [[0, "S"], [0.35, "K"], [0.6, "S"]],
		"max_slope": 0.2, "crests": [[0.527, 1.1]], "streams": [], "puddles": 0, "boulders": 4, "props": 12, "patches": 2, "villages": [0.72],
	},
	{
		"id": "salzpfanne", "rev": 3, "name": "Salzpfanne", "biome": "wueste", "difficulty": "MITTEL",
		"desc": "Vollgas, dann hart bremsen · Schikanen im Salz", "time": "day",
		"path": [["S", 150], ["L", 40, 60], ["S", 18], ["R", 72, 30], ["S", 18], ["L", 44, 36], ["S", 140], ["R", 96, 26], ["S", 60], ["L", 58, 40], ["S", 120], ["R", 34, 50], ["S", 14], ["L", 66, 28], ["S", 14], ["R", 40, 40], ["S", 130], ["L", 84, 28], ["S", 30], ["R", 62, 34], ["S", 110]],
		"h": [[0, 0], [0.25, 3], [0.5, 0], [0.72, 5], [1, 1]],
		"surf": [[0, "A"], [0.12, "K"], [0.5, "A"], [0.66, "K"]],
		"max_slope": 0.12, "crests": [[0.306, 1.2], [0.751, 1.3]], "streams": [], "puddles": 0, "boulders": 7, "props": 22, "patches": 2, "bridges": [[0.5, "lane"]],
	},
	{
		"id": "schlangenschlucht", "rev": 2, "name": "Schlangenschlucht", "biome": "wueste", "difficulty": "SCHWER",
		"desc": "Enge Schlucht · Felsen auf der Straße", "time": "sunset",
		"path": [["S", 44], ["R", 60, 24], ["S", 14], ["L", 112, 22], ["S", 16], ["R", 104, 22], ["S", 14], ["L", 100, 22], ["S", 18], ["R", 132, 23], ["S", 80], ["L", 88, 24], ["S", 40], ["L", 72, 24], ["S", 70], ["R", 120, 22], ["S", 18], ["L", 96, 22], ["S", 20], ["R", 52, 30], ["S", 70]],
		"h": [[0, 6], [0.2, 16], [0.38, 2], [0.56, 12], [0.72, 22], [0.88, 8], [1, 6]],
		"surf": [[0, "K"], [0.25, "S"], [0.5, "K"], [0.75, "S"]],
		"max_slope": 0.25, "crests": [], "streams": [], "puddles": 0, "boulders": 11, "props": 16, "patches": 3, "bridges": [[0.5, "river"]],
	},
	{
		"id": "amber_canyon", "name": "Amber Canyon", "biome": "wueste", "difficulty": "SCHWER", "legacy": 2,
		"desc": "Achterbahn im Sand · Kuppen und Felsen",
		"pts": [[0, 0, 84], [0, 6, 44], [34, 18, 16], [52, 27, -20], [22, 11, -54], [-26, -6, -72], [-56, 4, -106], [-36, 19, -146], [18, 31, -162], [56, 36, -196], [40, 20, -236], [-16, 4, -256], [-48, -6, -288], [-24, 7, -326], [18, 19, -360], [8, 15, -396]],
		"surf": [[0, "A"], [0.16, "K"], [0.34, "E"], [0.56, "S"], [0.74, "K"], [0.87, "A"]],
		"max_slope": 0.36, "crests": [[0.24, 1.3], [0.58, 1.4], [0.90, 1.3]], "streams": [], "puddles": 0, "boulders": 9, "props": 20, "patches": 0,
	},
	{
		"id": "samum", "rev": 3, "name": "Samum-Finale", "biome": "wueste", "difficulty": "EXPERTE",
		"desc": "Langes Finale mitten im Sandsturm", "weather": "sand",
		"path": [["S", 110], ["R", 44, 50], ["S", 20], ["L", 90, 30], ["S", 50], ["R", 108, 28], ["S", 24], ["L", 94, 26], ["S", 90], ["R", 62, 34], ["S", 14], ["L", 58, 34], ["S", 80], ["R", 96, 26], ["S", 24], ["L", 102, 25], ["S", 36], ["R", 66, 30], ["S", 14], ["L", 52, 34], ["S", 90], ["R", 58, 40], ["S", 90]],
		"h": [[0, 0], [0.12, 8], [0.24, 0], [0.38, 24], [0.48, 33], [0.6, 12], [0.7, 4], [0.82, 22], [0.92, 30], [1, 24]],
		"surf": [[0, "A"], [0.15, "S"], [0.42, "K"], [0.56, "A"], [0.72, "S"], [0.9, "K"]],
		"max_slope": 0.3, "crests": [[0.219, 1.3], [0.548, 1.4], [0.955, 1.3]], "streams": [], "puddles": 0, "boulders": 12, "props": 26, "patches": 5, "villages": [0.35],
	},
	# --- NORWEGEN ---
	{
		"id": "winterdorf", "rev": 3, "name": "Winterdorf", "biome": "schneenacht", "difficulty": "LEICHT",
		"desc": "Geräumte Straße durch das verschneite Dorf", "time": "day",
		"path": [["S", 60], ["L", 52, 34], ["S", 22], ["R", 84, 30], ["S", 46], ["L", 72, 30], ["S", 18], ["R", 50, 34], ["S", 56], ["L", 80, 28], ["S", 30], ["R", 88, 28], ["S", 40], ["L", 40, 44], ["S", 70]],
		"h": [[0, 0], [0.18, 9], [0.36, 2], [0.55, 12], [0.74, 4], [0.88, 10], [1, 8]],
		"surf": [[0, "A"], [0.18, "N"], [0.55, "A"], [0.7, "N"]],
		"max_slope": 0.17, "crests": [], "streams": [0.36], "puddles": 0, "boulders": 4, "props": 12, "patches": 2, "villages": [0.6],
	},
	{
		"id": "eissee", "rev": 2, "name": "Gefrorener See", "biome": "schneenacht", "difficulty": "MITTEL",
		"desc": "Rutschpartie auf blankem Eis", "time": "morning", "weather": "clear",
		"path": [["S", 100], ["R", 48, 60], ["S", 40], ["L", 84, 40], ["S", 60], ["R", 66, 46], ["S", 24], ["L", 70, 44], ["S", 80], ["R", 96, 38], ["S", 40], ["L", 60, 50], ["S", 20], ["R", 54, 46], ["S", 70], ["L", 48, 60], ["S", 70]],
		"h": [[0, 6], [0.16, 8], [0.3, 0], [0.66, 0], [0.84, 9], [1, 7]],
		"surf": [[0, "N"], [0.28, "I"], [0.44, "N"], [0.5, "I"], [0.68, "N"]],
		"max_slope": 0.13, "crests": [[0.181, 1.1]], "streams": [], "puddles": 0, "boulders": 5, "props": 18, "patches": 2,
	},
	{
		"id": "eislabyrinth", "name": "Eislabyrinth", "biome": "schneenacht", "difficulty": "SCHWER",
		"desc": "Enge Kehren · Eisplatten in jeder zweiten Kurve", "time": "day", "weather": "snow",
		"path": [["S", 50], ["L", 82, 27], ["S", 70], ["R", 162, 25], ["S", 120], ["L", 162, 25], ["S", 110], ["R", 82, 28], ["S", 60], ["L", 60, 26], ["S", 24], ["R", 120, 25], ["S", 50], ["L", 60, 40], ["S", 60]],
		"h": [[0, 0], [0.2, 12], [0.4, 4], [0.6, 18], [0.8, 8], [1, 16]],
		"surf": [[0, "N"], [0.2, "I"], [0.28, "N"], [0.46, "I"], [0.53, "N"], [0.72, "I"], [0.8, "N"]],
		"max_slope": 0.21, "crests": [], "streams": [], "puddles": 0, "boulders": 7, "props": 16, "patches": 3,
	},
	{
		"id": "fjord_hairpins", "name": "Fjord Hairpins", "biome": "schneenacht", "difficulty": "EXPERTE", "legacy": 3,
		"desc": "50-m-Pass bei Nacht · Kehren · Bach im Talgrund",
		"pts": [[0, 0, 88], [0, 5, 50], [34, 14, 28], [48, 23, -4], [2, 31, -18], [-44, 38, -38], [-38, 44, -78], [12, 48, -92], [50, 50, -124], [18, 39, -152], [-34, 27, -168], [-54, 16, -206], [-10, 8, -226], [42, 1.5, -248], [48, 9, -288], [4, 20, -312], [-30, 30, -346], [2, 27, -384]],
		"surf": [[0, "A"], [0.16, "K"], [0.34, "N"], [0.74, "K"], [0.87, "A"]],
		"max_slope": 0.33, "crests": [[0.50, 1.2]], "streams": [0.77], "puddles": 0, "boulders": 11, "props": 24, "patches": 1,
	},
	{
		"id": "polarnacht", "rev": 2, "name": "Polarnacht", "biome": "schneenacht", "difficulty": "EXPERTE",
		"desc": "Langes Finale · Schneesturm im Scheinwerferlicht", "weather": "snow",
		"path": [["S", 110], ["R", 46, 70], ["S", 90], ["L", 92, 40], ["S", 40], ["R", 104, 28], ["S", 34], ["L", 86, 32], ["S", 120], ["R", 44, 90], ["S", 110], ["L", 84, 40], ["S", 30], ["R", 100, 27], ["S", 40], ["L", 88, 32], ["S", 50], ["R", 64, 56], ["S", 110]],
		"h": [[0, 0], [0.12, 12], [0.24, 3], [0.38, 26], [0.5, 36], [0.62, 16], [0.72, 6], [0.84, 24], [0.94, 32], [1, 30]],
		"surf": [[0, "A"], [0.12, "N"], [0.3, "I"], [0.36, "N"], [0.52, "A"], [0.64, "N"], [0.76, "I"], [0.82, "N"]],
		"max_slope": 0.28, "crests": [[0.13, 1.2], [0.54, 1.3], [0.93, 1.2]], "streams": [0.24], "puddles": 0, "boulders": 9, "props": 24, "patches": 5, "bridges": [[0.6, "river"]], "villages": [0.42],
	},
]

## Uphill only: bends follow each other closely, rocks lie on the road. cliff: side on which the mountain drops away (-1 west, 1 east).
const HILL: Array[Dictionary] = [
	{
		"id": "waldpass", "name": "Waldpass", "biome": "sonnenwald", "difficulty": "LEICHT",
		"desc": "+190 m · Kurve auf Kurve durch den Wald",
		"path": [["S", 70], ["R", 64, 34], ["S", 26], ["L", 82, 28], ["S", 18], ["R", 70, 30], ["S", 60], ["L", 112, 24], ["S", 34], ["R", 58, 32], ["S", 16], ["R", 48, 22], ["S", 50], ["L", 88, 28], ["S", 20], ["R", 92, 26], ["S", 70], ["L", 60, 34], ["S", 14], ["R", 62, 28], ["S", 30], ["L", 74, 26], ["S", 40], ["R", 40, 50], ["S", 70]],
		"h": [[0, 0], [0.05, 1], [0.97, 190], [1, 192]],
		"surf": [[0, "A"]], "cliff": 1,
		"max_slope": 0.30, "crests": [[0.5, 1.0]], "streams": [], "puddles": 2, "boulders": 4, "props": 8, "patches": 0,
	},
	{
		"id": "nebelpass", "name": "Nebelpass", "biome": "regenwald", "difficulty": "MITTEL",
		"desc": "+190 m · enge Kehren, nasser Asphalt, Steinschlag", "weather": "fog",
		"path": [["S", 50], ["R", 74, 26], ["S", 20], ["L", 150, 20], ["S", 56], ["R", 64, 24], ["S", 14], ["R", 84, 20], ["S", 50], ["L", 140, 20], ["S", 26], ["L", 30, 40], ["S", 36], ["R", 160, 20], ["S", 60], ["L", 70, 24], ["S", 12], ["R", 56, 24], ["S", 16], ["L", 138, 20], ["S", 44], ["R", 60, 26], ["S", 14], ["R", 86, 20], ["S", 36], ["L", 78, 26], ["S", 60]],
		"h": [[0, 0], [0.05, 1], [0.97, 190], [1, 192]],
		"surf": [[0, "W"]], "cliff": -1,
		"max_slope": 0.32, "crests": [], "streams": [], "puddles": 4, "boulders": 6, "props": 8, "patches": 1,
	},
	{
		"id": "canyon_aufstieg", "name": "Canyon-Aufstieg", "biome": "wueste", "difficulty": "SCHWER",
		"desc": "+270 m · schnell, dann hart bremsen, Schotter am Abgrund", "time": "sunset",
		"path": [["S", 120], ["L", 70, 36], ["S", 30], ["R", 96, 26], ["S", 90], ["L", 54, 60], ["S", 24], ["R", 84, 24], ["S", 18], ["L", 88, 24], ["S", 120], ["R", 124, 24], ["S", 44], ["L", 66, 34], ["S", 16], ["R", 58, 30], ["S", 80], ["L", 106, 24], ["S", 20], ["R", 72, 28], ["S", 100], ["L", 64, 40], ["S", 20], ["R", 88, 26], ["S", 14], ["L", 60, 30], ["S", 90]],
		"h": [[0, 0], [0.05, 1], [0.97, 270], [1, 272]],
		"surf": [[0, "A"], [0.3, "K"], [0.52, "A"], [0.7, "K"]], "cliff": 1,
		"max_slope": 0.32, "crests": [[0.3, 1.2], [0.72, 1.2]], "streams": [], "puddles": 0, "boulders": 9, "props": 12, "patches": 3,
	},
	{
		"id": "gletscherpass", "name": "Gletscherpass", "biome": "schneenacht", "difficulty": "EXPERTE",
		"desc": "+280 m · unten Asphalt, oben Schnee und Eis", "time": "day", "weather": "clear",
		"path": [["S", 100], ["R", 66, 34], ["S", 24], ["L", 136, 22], ["S", 60], ["R", 72, 28], ["S", 14], ["L", 50, 28], ["S", 18], ["R", 124, 21], ["S", 80], ["L", 86, 26], ["S", 16], ["R", 90, 24], ["S", 16], ["L", 92, 24], ["S", 100], ["R", 60, 40], ["S", 30], ["L", 100, 26], ["S", 40], ["R", 146, 22], ["S", 50], ["L", 62, 30], ["S", 14], ["R", 58, 28], ["S", 20], ["L", 110, 24], ["S", 70], ["R", 52, 36], ["S", 80]],
		"h": [[0, 0], [0.04, 1], [0.97, 280], [1, 282]],
		"surf": [[0, "A"], [0.5, "N"], [0.72, "I"], [0.77, "N"]], "cliff": -1, "snow_line": 120.0,
		"max_slope": 0.32, "crests": [], "streams": [], "puddles": 0, "boulders": 10, "props": 12, "patches": 4,
	},
]

## Closed circuits against rivals. bumps: [share, height, half length in m] artificial jumps and waves across the road,
## bank: [from, to, slope] banked bend, ditch: water across the road (share), blocks: concrete chicanes [share, side],
## joker: detour between two shares of the lap that everybody has to take once per race.
const CROSS: Array[Dictionary] = [
	{
		"id": "waldarena", "name": "Waldarena", "biome": "sonnenwald", "difficulty": "LEICHT", "laps": 4,
		"desc": "Sprunghügel und Reifenstapel",
		"pts": [[0, 0, 46], [42, 0, 46], [80, 0, 36], [92, 2, 4], [70, 5, -26], [34, 5, -30], [0, 2, -12], [-34, 2, -26], [-70, 3, -30], [-94, 2, -4], [-82, 0, 34], [-42, 0, 46]],
		"surf": [[0, "A"], [0.2, "K"], [0.62, "E"], [0.8, "A"]],
		"bumps": [[0.335, 1.5, 9]], "bank": [], "ditch": [], "blocks": [],
		"joker": { "from": 0.56, "to": 0.79, "pts": [[-60, -64], [-104, -62], [-132, -26], [-120, 20]] },
		"max_slope": 0.2, "crests": [], "streams": [], "puddles": 0, "boulders": 0, "props": 14, "patches": 0,
	},
	{
		"id": "schlammkessel", "name": "Schlammkessel", "biome": "regenwald", "difficulty": "MITTEL", "laps": 4,
		"desc": "Bodenwellen und Wassergraben",
		"pts": [[0, 0, 52], [44, 0, 52], [82, 0, 40], [92, 2, 6], [98, 4, -30], [78, 6, -58], [46, 6, -54], [24, 3, -26], [-10, 1, -18], [-38, 1, -46], [-76, 1, -52], [-102, 1, -20], [-94, 0, 20], [-76, 0, 46], [-40, 0, 52]],
		"surf": [[0, "A"], [0.14, "E"], [0.3, "M"], [0.66, "E"], [0.86, "A"]],
		"bumps": [[0.20, 0.55, 4.5], [0.217, 0.6, 4.5], [0.234, 0.55, 4.5]], "bank": [], "ditch": [0.50], "blocks": [],
		"joker": { "from": 0.545, "to": 0.76, "pts": [[-46, -84], [-96, -90], [-136, -52], [-130, -6]] },
		"max_slope": 0.2, "crests": [], "streams": [], "puddles": 2, "boulders": 0, "props": 12, "patches": 2,
	},
	{
		"id": "canyon_ring", "name": "Canyon-Ring", "biome": "wueste", "difficulty": "SCHWER", "laps": 4,
		"desc": "Vollgasgerade, Tischsprung und Steilkurve", "time": "day",
		"pts": [[0, 0, 50], [60, 0, 50], [108, 0, 40], [126, 0, 4], [104, 0, -32], [62, 2, -34], [30, 5, -10], [-10, 7, -4], [-36, 5, -32], [-74, 2, -40], [-112, 0, -24], [-124, 0, 14], [-104, 0, 44], [-60, 0, 50]],
		"surf": [[0, "A"], [0.3, "S"], [0.52, "K"], [0.82, "A"]],
		"bumps": [[0.065, 1.7, 12]], "bank": [[0.12, 0.27, 0.15]], "ditch": [], "blocks": [],
		"joker": { "from": 0.60, "to": 0.80, "pts": [[-70, -78], [-126, -76], [-162, -36], [-158, 16]] },
		"max_slope": 0.2, "crests": [], "streams": [], "puddles": 0, "boulders": 0, "props": 16, "patches": 2,
	},
	{
		"id": "eisring", "name": "Eisring", "biome": "schneenacht", "difficulty": "EXPERTE", "laps": 4,
		"desc": "Betonblöcke, Schikanen und Flutlicht", "time": "night", "weather": "snow",
		"pts": [[0, 0, 50], [44, 0, 50], [82, 0, 36], [82, 1, 2], [50, 3, -16], [40, 4, -46], [66, 4, -74], [48, 4, -106], [8, 3, -104], [-14, 2, -66], [-54, 1, -46], [-92, 0, -22], [-94, 0, 22], [-50, 0, 48]],
		"surf": [[0, "A"], [0.16, "N"], [0.4, "I"], [0.5, "N"], [0.84, "A"]],
		"bumps": [[0.31, 1.0, 8]], "bank": [], "ditch": [], "blocks": [[0.045, -1], [0.085, 1], [0.545, -1], [0.925, -1]],
		"joker": { "from": 0.655, "to": 0.855, "pts": [[-96, -78], [-136, -40], [-136, 14], [-106, 44]] },
		"max_slope": 0.2, "crests": [], "streams": [], "puddles": 0, "boulders": 0, "props": 12, "patches": 0,
	},
]

## Wüstentour: no road, only gates [x, z]. See DuneTrack for the rest.
const DESERT: Array[Dictionary] = [
	{
		"id": "duenenmeer", "name": "Dünenmeer", "biome": "wueste", "difficulty": "LEICHT",
		"desc": "Hohe Dünen, weite Sprünge, 6 Tore", "time": "day",
		"gates": [[0, 0], [60, -190], [-70, -390], [40, -600], [190, -760], [80, -960], [-60, -1130]],
		"dune": { "h": 11.0, "len": 92.0, "dir": 12.0 }, "plains": [[70, -420, 52], [-40, -230, 40], [190, -900, 60]], "salt": [], "soft": 9, "rocks": 5,
		"mesas": [[-90, -560, 3, 26], [250, -620, 4, 34]], "palms": [[-90, -290, 12, 26], [100, -1060, 10, 24]], "camps": [[-130, -330]],
	},
	{
		"id": "salzsee", "name": "Salzsee", "biome": "wueste", "difficulty": "MITTEL",
		"desc": "Vollgas über das Salz, Dünen dazwischen, 7 Tore",
		"gates": [[0, 0], [-120, -210], [-60, -470], [170, -620], [230, -880], [20, -1040], [-200, -1180], [-160, -1400]],
		"dune": { "h": 9.5, "len": 78.0, "dir": -30.0 }, "plains": [[-40, -110, 48], [90, -1010, 52]], "salt": [[-110, -350, 110], [220, -760, 105], [-130, -1260, 90]], "soft": 15, "rocks": 9,
		"mesas": [[40, -400, 5, 38], [110, -850, 5, 36], [-90, -980, 4, 30]], "palms": [[30, -250, 12, 28], [-60, -1090, 9, 20]], "camps": [[70, -290]],
	},
	{
		"id": "felsental", "name": "Felsental", "biome": "wueste", "difficulty": "SCHWER",
		"desc": "Felstürme und Geröll, 9 Tore", "time": "day",
		"gates": [[0, 0], [110, -160], [20, -340], [-170, -420], [-230, -620], [-60, -760], [130, -720], [230, -900], [90, -1060], [60, -1250]],
		"dune": { "h": 8.0, "len": 64.0, "dir": 48.0 }, "plains": [[70, -250, 62], [-190, -520, 66], [30, -790, 54], [200, -1010, 50]], "salt": [], "soft": 17, "rocks": 26,
		"mesas": [[60, -80, 4, 22], [-60, -330, 7, 34], [-110, -640, 8, 40], [40, -660, 5, 26], [140, -830, 6, 30], [170, -1110, 5, 28], [0, -1130, 5, 28]], "palms": [[-250, -500, 10, 22]], "camps": [[150, -330]],
	},
	{
		"id": "oasennacht", "name": "Oasennacht", "biome": "wueste", "difficulty": "EXPERTE", "rev": 2,
		"desc": "Bei Nacht von Oase zu Oase, 10 Tore", "time": "night",
		"gates": [[0, 0], [-130, -150], [60, -290], [230, -430], [125, -610], [-150, -660], [-240, -870], [-30, -960], [170, -1020], [110, -1230], [-40, -1400]],
		"dune": { "h": 12.0, "len": 84.0, "dir": -8.0 }, "plains": [[-40, -210, 46], [150, -500, 48], [-210, -770, 52], [150, -1130, 44]], "salt": [[60, -990, 62]], "soft": 22, "rocks": 20,
		"mesas": [[-60, -420, 6, 34], [-20, -760, 6, 36], [20, -1150, 5, 30]], "palms": [[-150, -230, 14, 26], [250, -350, 14, 28], [-60, -610, 12, 24], [-270, -780, 12, 22], [70, -1320, 14, 28]], "camps": [[190, -560], [-110, -1020]],
	},
]

## Stadtmeisterschaft in Lissabon: asphalt and houses, see CityTrack for squares, obstacles, lanes and river.
const CITY: Array[Dictionary] = [
	{
		"id": "baixa", "name": "Baixa", "difficulty": "LEICHT",
		"desc": "Rechte Winkel, breite Straßen, zwei Plätze",
		"path": [["S", 90], ["R", 90, 22], ["S", 64], ["L", 90, 22], ["S", 110], ["L", 90, 22], ["S", 74], ["R", 90, 22], ["S", 120], ["R", 90, 20], ["S", 84], ["L", 90, 22], ["S", 70], ["L", 90, 22], ["S", 60], ["R", 90, 22], ["S", 110]],
		"h": [[0, 2], [0.2, 4], [0.45, 2], [0.7, 6], [1, 5]], "max_slope": 0.10, "crests": [],
		"squares": [0.27, 0.56], "obstacles": 6, "lanes": 6.2,
	},
	{
		"id": "uferstrasse", "name": "Uferstraße", "difficulty": "MITTEL", "time": "sunset",
		"desc": "Schnell am Tejo entlang, Schikanen bremsen dich",
		"path": [["S", 130], ["R", 90, 24], ["S", 50], ["L", 90, 24], ["S", 160], ["L", 50, 40], ["S", 40], ["R", 50, 40], ["S", 140], ["R", 44, 50], ["S", 30], ["L", 44, 50], ["S", 170], ["L", 90, 22], ["S", 70], ["R", 90, 22], ["S", 110]],
		"h": [[0, 3], [0.2, 2], [0.5, 2], [0.8, 3], [1, 8]], "max_slope": 0.12, "crests": [],
		"squares": [0.9], "obstacles": 9, "lanes": 6.0, "river": true,
	},
	{
		"id": "alfama", "name": "Alfama", "difficulty": "SCHWER",
		"desc": "Steile, enge Gassen und Kehren hinauf zur Burg",
		"path": [["S", 90], ["L", 70, 22], ["S", 50], ["R", 110, 18], ["S", 60], ["L", 90, 17], ["S", 50], ["R", 160, 19], ["S", 70], ["L", 165, 19], ["S", 84], ["R", 95, 18], ["S", 60], ["L", 60, 24], ["S", 40], ["R", 90, 18], ["S", 60], ["L", 75, 20], ["S", 90]],
		"h": [[0, 0], [0.14, 10], [0.26, 7], [0.5, 30], [0.62, 26], [0.84, 46], [1, 52]], "max_slope": 0.23, "crests": [[0.27, 1.1]],
		"squares": [], "obstacles": 7, "lanes": 5.0,
	},
	{
		"id": "sieben_huegel", "name": "Sieben Hügel", "difficulty": "SCHWER", "time": "morning",
		"desc": "Hinauf, hinunter und über jede Kuppe",
		"path": [["S", 100], ["R", 45, 38], ["S", 60], ["L", 90, 22], ["S", 70], ["R", 90, 22], ["S", 100], ["L", 45, 38], ["S", 90], ["R", 90, 20], ["S", 60], ["L", 90, 20], ["S", 110], ["L", 50, 34], ["S", 40], ["R", 50, 34], ["S", 110]],
		"h": [[0, 0], [0.08, 11], [0.16, 2], [0.24, 16], [0.33, 4], [0.42, 19], [0.52, 6], [0.61, 22], [0.7, 8], [0.79, 24], [0.88, 10], [0.95, 17], [1, 14]], "max_slope": 0.23, "crests": [[0.085, 1.7], [0.42, 1.9], [0.79, 1.9]],
		"squares": [0.52], "obstacles": 6, "lanes": 5.6,
	},
	{
		"id": "lichternacht", "name": "Lichternacht", "difficulty": "EXPERTE", "time": "night",
		"desc": "Das lange Finale durch die ganze Altstadt",
		"path": [["S", 90], ["R", 90, 18], ["S", 60], ["L", 90, 18], ["S", 80], ["L", 90, 18], ["S", 90], ["R", 90, 18], ["S", 50], ["R", 60, 24], ["S", 40], ["L", 120, 18], ["S", 60], ["R", 150, 19], ["S", 90], ["L", 90, 18], ["S", 70], ["R", 60, 24], ["S", 70], ["L", 90, 20], ["S", 50], ["R", 90, 18], ["S", 110]],
		"h": [[0, 2], [0.12, 9], [0.25, 3], [0.4, 18], [0.55, 10], [0.7, 28], [0.85, 16], [1, 20]], "max_slope": 0.21, "crests": [[0.41, 1.2]],
		"squares": [0.3, 0.72], "obstacles": 11, "lanes": 5.2,
	},
]

static var _all: Array[Dictionary] = []

## Every track once with its kind added.
static func all() -> Array[Dictionary]:
	if _all.is_empty():
		for group: Array in [["rally", RALLY], ["cross", CROSS], ["hill", HILL], ["desert", DESERT], ["city", CITY]]:
			for t: Dictionary in group[1]:
				var d := t.duplicate()
				d["kind"] = group[0]
				if group[0] == "desert": # what a road would have
					d.merge({ "surf": [[0, "S"]], "max_slope": 0.3, "crests": [], "streams": [], "puddles": 0, "boulders": 0, "props": 0, "patches": 0 })
				elif group[0] == "city":
					d.merge({ "biome": "lissabon", "surf": [[0, "A"]], "streams": [], "puddles": 0, "boulders": 0, "props": 0, "patches": 0 })
				_all.append(d)
	return _all

static func of_kind(kind: String, biome: String = "") -> Array[Dictionary]:
	return all().filter(func(t: Dictionary) -> bool: return t["kind"] == kind and (biome == "" or t["biome"] == biome))

## Stages of a championship: the key is a land of the Rallye or a mode of its own.
static func champ_stages(key: String) -> Array[Dictionary]:
	return of_kind("rally", key) if BIOMES.has(key) else of_kind(key)

static func by_id(id: String) -> Dictionary:
	for t: Dictionary in all():
		if t["id"] == id:
			return t
	return all()[0]
