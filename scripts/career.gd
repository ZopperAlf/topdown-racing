class_name Career
extends RefCounted

## Coins and what they buy. Each medal pays its coin once per track, every later finish pays a bronze one.
## All coins go to one account in points. Whatever is not listed in ITEMS is free from the start.

const COIN_VALUES: Array[int] = [0, 1, 2, 5] # by medal
const CHAMP_COINS := 2 # a championship pays every coin twice
const RANDOM_STEPS: Array[float] = [1.0 / 3.0, 2.0 / 3.0, 1.0] # part of a random track for bronze, silver, gold

## Three per row in the unlock page: modes, landscapes, cars.
const ITEMS: Array[Dictionary] = [
	{ "id": "mode_random", "title": "ZUFALLSMODUS", "desc": "Auf Zeit, mit Tagesstrecke", "price": 6 },
	{ "id": "mode_cross", "title": "RALLYE-CROSS", "desc": "4 Rundkurse, 3 Gegner", "price": 10 },
	{ "id": "mode_hill", "title": "BERGRENNEN", "desc": "4 Pässe, nur bergauf", "price": 15 },
	{ "id": "biome_regenwald", "title": "REGENWALD", "desc": "5 Etappen, Meisterschaft", "price": 10 },
	{ "id": "biome_wueste", "title": "WÜSTE", "desc": "5 Etappen, Meisterschaft", "price": 15 },
	{ "id": "biome_schneenacht", "title": "SCHNEEBERGE", "desc": "5 Etappen, Meisterschaft", "price": 20 },
	{ "id": "car_sapporo_b22", "title": "SAPPORO B22", "desc": "Auto, Klasse B+", "price": 12 },
	{ "id": "car_alpen_4s", "title": "ALPEN 4S", "desc": "Auto, Klasse A", "price": 30 },
	{ "id": "car_monza_b4", "title": "MONZA B4", "desc": "Auto, Klasse S", "price": 50 },
]

## Not for sale and not listed anywhere, only a code opens them. The codes themselves are not written down here.
const SECRETS: Array[Dictionary] = [
	{ "hash": "0c805c3bd3dbec511991e87f80a60abb2f5bd65fae1b385e280bed225d745a96", "cars": ["e_scooter"],
		"new": "E-SCOOTER FREIGESCHALTET! Er steht jetzt bei den Autos.", "old": "Den hast du schon. Er steht bei den Autos." },
	{ "hash": "e3fd5f465216848589c7386441711f74f1c7ce3bc42d7f3cc89bcb61b81eb218", "cars": ["pony_mucki", "pony_macki"],
		"new": "ZWEI PONYS FREIGESCHALTET! Sie warten bei den Autos.", "old": "Die Ponys sind schon da. Sie stehen bei den Autos." },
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

static func is_open(id: String, save: SaveGame) -> bool:
	return (item(id).is_empty() and not _is_secret(id)) or save.unlocked.has(id)

static func can_buy(id: String, save: SaveGame) -> bool:
	return not is_open(id, save) and save.points >= price(id)

static func buy(id: String, save: SaveGame) -> bool:
	if not can_buy(id, save):
		return false
	save.points -= price(id)
	save.unlocked.append(id)
	save.store()
	return true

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
