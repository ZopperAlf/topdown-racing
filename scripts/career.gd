class_name Career
extends RefCounted

## Coins and what they buy. Each medal pays its coin once per track, every later finish pays a bronze one.
## All coins go to one account in points. Whatever is not listed in ITEMS is free from the start.

const COIN_VALUES: Array[int] = [0, 1, 2, 5] # by medal
const CHAMP_COINS := 2 # a championship pays every coin twice
const RANDOM_STEPS: Array[float] = [1.0 / 3.0, 2.0 / 3.0, 1.0] # part of a random track for bronze, silver, gold

## The unlock page shows one category at a time. Looks are sold in the workshop, tunes come with modes and landscapes.
const CATEGORIES: Array[Dictionary] = [
	{ "id": "mode", "title": "MODI", "info": "Münzen gibt es in jedem Modus: Bronze zählt {1}, Silber {2}, Gold {3} Punkte." },
	{ "id": "biome", "title": "STRECKEN", "info": "Jedes Land bringt fünf Etappen und eine Meisterschaft mit." },
	{ "id": "car", "title": "FAHRZEUGE", "info": "Tippe ein Auto an: Werte, Vorbild und Fahrverhalten. Ein Auto genügt, um in seiner Klasse zu starten." },
	{ "id": "look", "title": "AUSSEHEN", "info": "Umbauten und Hupen aus der Werkstatt. Wähle ein Auto, um es umzubauen." },
	{ "id": "tune", "title": "MUSIK", "info": "Drei Stücke sind von Anfang an frei, jeder Modus und jedes Land bringt eins mit. Antippen spielt sie ab." },
]
const MAX_ENTRIES := 16 # per category, the workshop page has a row per car and one for the rims

const ITEMS: Array[Dictionary] = [
	{ "id": "mode_random", "title": "ZUFALLSMODUS", "desc": "Tagesstrecke + Musik „Blindflug“", "price": 6, "tune": "blindflug" },
	{ "id": "mode_cross", "title": "RALLYE-CROSS", "desc": "4 Rundkurse + Musik „Vollkontakt“", "price": 10, "tune": "vollkontakt" },
	{ "id": "mode_hill", "title": "BERGRENNEN", "desc": "4 Pässe + Musik „Gipfelsturm“", "price": 15, "tune": "gipfelsturm" },
	{ "id": "mode_desert", "title": "WÜSTENTOUR", "desc": "4 Etappen, 4 Fahrzeuge + Musik „Karawane“", "price": 20, "tune": "karawane" },
	{ "id": "mode_city", "title": "STADTMEISTERSCHAFT", "desc": "5 Etappen in Lissabon + Musik „Alfama“", "price": 25, "tune": "alfama" },
	{ "id": "biome_regenwald", "title": "WALES", "desc": "5 Etappen + Musik „Wolkenbruch“", "price": 10, "tune": "monsun" },
	{ "id": "biome_wueste", "title": "MAROKKO", "desc": "5 Etappen + Musik „Sandsturm“", "price": 15, "tune": "sandsturm" },
	{ "id": "biome_schneenacht", "title": "NORWEGEN", "desc": "5 Etappen + Musik „Blitzeis“", "price": 20, "tune": "blitzeis" },
	{ "id": "car_pixie_13", "title": "PIXIE 1300", "desc": "Auto, Klasse C", "price": 4 },
	{ "id": "car_meteora_hf", "title": "METEORA HF", "desc": "Auto, Klasse C", "price": 5 },
	{ "id": "car_falke_gt", "title": "FALKE GT", "desc": "Auto, Klasse B", "price": 5 },
	{ "id": "car_bavaro_m", "title": "BAVARO M", "desc": "Auto, Klasse B", "price": 6 },
	{ "id": "car_hayate_evo", "title": "HAYATE EVO", "desc": "Auto, Klasse B+", "price": 10 },
	{ "id": "car_sapporo_b22", "title": "SAPPORO B22", "desc": "Auto, Klasse B+", "price": 12 },
	{ "id": "car_lyonne", "title": "LYONNE", "desc": "Auto, Klasse B+", "price": 14 },
	{ "id": "car_zuffen_rs", "title": "ZUFFEN RS", "desc": "Auto, Klasse A", "price": 26 },
	{ "id": "car_torino_37", "title": "TORINO 37", "desc": "Auto, Klasse A", "price": 28 },
	{ "id": "car_alpen_4s", "title": "ALPEN 4S", "desc": "Auto, Klasse A", "price": 30 },
	{ "id": "car_firth_rs2", "title": "FIRTH RS2", "desc": "Auto, Klasse S", "price": 45 },
	{ "id": "car_lyonne_t", "title": "LYONNE TURBO", "desc": "Auto, Klasse S", "price": 48 },
	{ "id": "car_monza_b4", "title": "MONZA B4", "desc": "Auto, Klasse S", "price": 50 },
]

## All tunes besides the two standard ones. Every mode and landscape brings one along (see Jukebox).
const TUNES := {
	"blindflug": "BLINDFLUG", "vollkontakt": "VOLLKONTAKT", "gipfelsturm": "GIPFELSTURM", "karawane": "KARAWANE", "alfama": "ALFAMA",
	"monsun": "WOLKENBRUCH", "sandsturm": "SANDSTURM", "blitzeis": "BLITZEIS",
	"turbolader": "TURBOLADER", "handbremse": "HANDBREMSE", "nachbrenner": "NACHBRENNER",
}
const FREE_TUNES: Array[String] = ["turbolader", "handbremse", "nachbrenner"] # in the mix from the start

static func tune_of(id: String) -> String:
	return str(item(id).get("tune", ""))

static func open_tunes(save: SaveGame) -> Array[String]:
	var out: Array[String] = FREE_TUNES.duplicate()
	for it: Dictionary in ITEMS:
		if it.has("tune") and is_open(it["id"], save):
			out.append(it["tune"])
	return out

## Not for sale and not listed anywhere, only a code opens them. The codes themselves are not written down here.
const SECRETS: Array[Dictionary] = [
	{ "hash": "0c805c3bd3dbec511991e87f80a60abb2f5bd65fae1b385e280bed225d745a96", "cars": ["e_scooter"],
		"new": "E-SCOOTER FREIGESCHALTET! Er steht jetzt in der Garage.", "old": "Den hast du schon. Er steht in der Garage." },
	{ "hash": "e3fd5f465216848589c7386441711f74f1c7ce3bc42d7f3cc89bcb61b81eb218", "cars": ["pony_mucki", "pony_macki"],
		"new": "ZWEI PONYS FREIGESCHALTET! Sie warten in der Garage.", "old": "Die Ponys sind schon da. Sie stehen in der Garage." },
]

## What this code opens, empty if it is none.
static func secret_of(text: String) -> Dictionary:
	var h := text.strip_edges().to_upper().sha256_text()
	for s: Dictionary in SECRETS:
		if s["hash"] == h:
			return s
	return {}

static func _is_secret(id: String) -> bool:
	return SECRETS.any(func(s: Dictionary) -> bool: return (s["cars"] as Array).has(id.trim_prefix("car_")))

static func item(id: String) -> Dictionary:
	for it: Dictionary in ITEMS:
		if it["id"] == id:
			return it
	return {}

static func price(id: String) -> int:
	return int(item(id).get("price", 0))

static var all_open: bool = false # dev mode: everything can be used, nothing of it is saved as bought

static func is_open(id: String, save: SaveGame) -> bool:
	if CarCatalog.DESERT_IDS.has(id.trim_prefix("car_")):
		id = "mode_desert" # they come with the mode
	return ((all_open or item(id).is_empty()) and not _is_secret(id)) or save.unlocked.has(id)

## The car the player drives in this class: the chosen one or the first that is open. -1 = the class is still locked.
static func favourite(cls: String, save: SaveGame) -> int:
	var free: Array[int] = CarCatalog.in_class(cls).filter(func(i: int) -> bool: return is_open("car_" + CarCatalog.get_car_resource(i).id, save))
	var fav: int = CarCatalog.index_of(str(save.favourites.get(cls, "")))
	return fav if free.has(fav) else (-1 if free.is_empty() else free[0])

## Cheapest way into a locked class.
static func class_key(cls: String) -> String:
	var ids: Array = CarCatalog.in_class(cls).map(func(i: int) -> String: return "car_" + CarCatalog.get_car_resource(i).id)
	ids.sort_custom(func(a: String, b: String) -> bool: return price(a) < price(b))
	return "" if ids.is_empty() else ids[0]

static func can_buy(id: String, save: SaveGame) -> bool:
	return not is_open(id, save) and save.points >= price(id)

static func buy(id: String, save: SaveGame) -> bool:
	if not can_buy(id, save):
		return false
	save.points -= price(id)
	save.unlocked.append(id)
	save.store()
	return true

static func category_of(id: String) -> int:
	for i in range(CATEGORIES.size()):
		if id.begins_with(str(CATEGORIES[i]["id"]) + "_"):
			return i
	return 0

## Rows of a category: kind "item" (for sale here), "parts" (workshop, car -1 = rims for all cars) or "tune".
static func entries(category: String, save: SaveGame) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match category:
		"look":
			for i in CarCatalog.rally_cars():
				var car := CarCatalog.get_car(i)
				var owned: bool = is_open("car_" + str(car["id"]), save)
				var n := CarParts.owned_count(str(car["id"]), save)
				out.append({ "kind": "parts", "id": car["id"], "car": i, "title": str(car["name"]).to_upper(), "open": owned,
					"desc": "%d von %d Teilen" % [n.x, n.y] if owned else "Auto noch gesperrt, %d Teile" % n.y, "side": "%d %%" % percent(n) if owned else "–" })
			var r := CarParts.owned_count("", save)
			out.append({ "kind": "parts", "id": "rims", "car": -1, "title": "FELGEN", "open": true, "desc": "%d von %d, für alle Autos" % [r.x, r.y], "side": "%d %%" % percent(r) })
		"tune":
			for id: String in FREE_TUNES:
				out.append({ "kind": "tune", "id": id, "title": TUNES[id], "open": true, "desc": "Anhören", "side": "", "base": true })
			for it: Dictionary in ITEMS:
				if it.has("tune"):
					var free: bool = is_open(it["id"], save)
					out.append({ "kind": "tune", "id": it["tune"], "title": TUNES[it["tune"]], "open": free, "desc": "Anhören" if free else "Kommt mit %s" % it["title"], "side": "" if free else "–" })
		_:
			for it: Dictionary in ITEMS:
				if str(it["id"]).begins_with(category + "_"):
					var free: bool = is_open(it["id"], save)
					out.append({ "kind": "item", "id": it["id"], "title": it["title"], "desc": it["desc"], "open": free, "side": "FREI" if free else "%d P" % int(it["price"]) })
	return out

## (open, all) of what can be unlocked; what is free from the start and hidden things do not count.
static func progress(category: String, save: SaveGame) -> Vector2i:
	var sum := Vector2i.ZERO
	if category == "look":
		for i in CarCatalog.rally_cars():
			sum += CarParts.owned_count(CarCatalog.get_car_resource(i).id, save)
		return sum + CarParts.owned_count("", save)
	for e: Dictionary in entries(category, save):
		if not e.has("base"):
			sum += Vector2i(1 if e["open"] else 0, 1)
	return sum

## Rounded down, so 100 means everything; the first step already shows.
static func percent(n: Vector2i) -> int:
	return 0 if n.x == 0 or n.y == 0 else maxi(1, n.x * 100 / n.y)

static func affordable(save: SaveGame) -> PackedStringArray:
	var out: PackedStringArray = []
	for it: Dictionary in ITEMS:
		if can_buy(it["id"], save):
			out.append(it["title"])
	return out

## Medal for the distance driven on a random track.
static func random_medal(metres: float, length: float) -> int:
	var medal: int = RallyProgress.NONE
	for i in range(RANDOM_STEPS.size()):
		if metres >= length * RANDOM_STEPS[i] - 0.5:
			medal = i + 1
	return medal

## Pays a result and returns the number of coins as [0, bronze, silver, gold].
static func pay(key: String, medal: int, save: SaveGame, car: String, per_medal: int = 1) -> Array[int]:
	var coins: Array[int] = [0, 0, 0, 0]
	for m in range(save.medal(key) + 1, medal + 1):
		coins[m] = per_medal
	if value(coins) == 0:
		coins[RallyProgress.BRONZE] = 1
	save.points += value(coins)
	save.set_medal(key, medal)
	save.set_car_medal(car, key, medal)
	save.store()
	return coins

static func value(coins: Array[int]) -> int:
	var sum := 0
	for m in range(coins.size()):
		sum += coins[m] * COIN_VALUES[m]
	return sum
