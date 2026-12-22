class_name Defs
extends RefCounted
## All game data: towers, foes, boons, plagues, spells and waves.
## Balancing happens here; the rules that use these numbers live in sim.gd.

const GRID_W := 17
const GRID_H := 10
const START_GOLD := 200
const START_HOPE := 20
const FINAL_WAVE := 15
const MAX_FAVOR := 100.0
const SELL_FACTOR := 0.75

const TOWER_ORDER: Array[String] = ["column", "artemis", "poseidon", "zeus", "boreas", "hephaestus", "athena"]

const TOWERS := {
	"column": {
		"name": "Säule", "role": "Lenkt den Weg", "cost": 6, "color": Color("d8d2c0"),
		"desc": "Billiges Hindernis. Zwingt Gegner zu Umwegen, kann aber nicht angreifen.",
	},
	"artemis": {
		"name": "Artemis", "role": "Bogen", "cost": 50, "color": Color("b9e5a0"),
		"range": 3.4, "cd": 0.75, "dmg": 10.0, "kind": "arrow",
		"desc": "Schnelle Pfeile auf ein Ziel. +50 % Schaden gegen Flieger.",
		"combo": "Gefrorene Gegner zersplittern: dreifacher Schaden.",
		"a": {"name": "Mondpfeil", "desc": "Pfeile durchschlagen alle Gegner auf ihrer Bahn."},
		"b": {"name": "Große Jägerin", "desc": "Zielt auf den stärksten Gegner. 30 % Chance auf dreifachen Schaden."},
	},
	"poseidon": {
		"name": "Poseidon", "role": "Wasser", "cost": 60, "color": Color("4fc3e8"),
		"range": 2.1, "cd": 1.6, "dmg": 7.0, "kind": "water",
		"desc": "Flutwellen treffen alle im Umkreis, verlangsamen leicht und machen nass.",
		"combo": "Nass verstärkt Blitz, Kälte und Feuer.",
		"a": {"name": "Strudel", "desc": "Die Wellen verlangsamen um 45 % statt 15 %."},
		"b": {"name": "Gezeiten", "desc": "Jede vierte Welle spült Gegner ein Stück zurück."},
	},
	"zeus": {
		"name": "Zeus", "role": "Kettenblitz", "cost": 80, "color": Color("ffe27a"),
		"range": 2.7, "cd": 1.25, "dmg": 19.0, "kind": "lightning", "chain": 3,
		"desc": "Der Blitz springt auf weitere Gegner über. Stark gegen Rüstung.",
		"combo": "Nasse Gegner werden überladen: doppelter Schaden.",
		"a": {"name": "Gewitter", "desc": "Drei weitere Sprünge, ohne dass der Blitz schwächer wird."},
		"b": {"name": "Donnerkeil", "desc": "Nur ein Ziel, aber dreifacher Schaden und kurze Betäubung."},
	},
	"boreas": {
		"name": "Boreas", "role": "Nordwind", "cost": 65, "color": Color("bfe9ff"),
		"range": 2.4, "cd": 0.55, "dmg": 5.0, "kind": "cold",
		"desc": "Eisiger Wind bremst ein Ziel um 35 %.",
		"combo": "Nasse Gegner gefrieren und stehen still.",
		"a": {"name": "Ewiger Winter", "desc": "Der Wind trifft alle Gegner in Reichweite."},
		"b": {"name": "Frostbrand", "desc": "Gefrorene Gegner erleiden 50 % mehr Schaden aus allen Quellen."},
	},
	"hephaestus": {
		"name": "Hephaistos", "role": "Lavamörser", "cost": 90, "color": Color("ff8a3d"),
		"range": 3.6, "cd": 2.3, "dmg": 26.0, "kind": "fire", "splash": 1.0,
		"desc": "Schleudert Lava auf Gruppen und setzt den Boden in Brand. Trifft keine Flieger.",
		"combo": "Nasse Gegner explodieren in einer Dampfwolke.",
		"a": {"name": "Vulkan", "desc": "Feuerflächen sind größer und brennen doppelt so lange."},
		"b": {"name": "Meisterschmied", "desc": "Wirft zwei Ladungen. Jeder brennende Gegner, der fällt, gibt 2 Gold extra."},
	},
	"athena": {
		"name": "Athene", "role": "Verstärkt Nachbarn", "cost": 75, "color": Color("f0b95a"),
		"desc": "Greift nicht an. Angrenzende Türme verursachen 25 % mehr Schaden und greifen 10 % schneller an.",
		"combo": "Stell sie in die Mitte deiner stärksten Türme.",
		"a": {"name": "Kriegsrat", "desc": "Die Aura reicht zwei Felder weit."},
		"b": {"name": "Ägis", "desc": "Nachbarn sind immun gegen Versteinerung und Sirenen und sehen weiter."},
	},
}

## Damage multiplier for level 1, 2 and 3.
const LEVEL_DMG: Array[float] = [1.0, 2.2, 5.0]
const LEVEL_COST: Array[float] = [1.0, 1.0, 2.0]
## Life of the foes grows by this factor per wave.
const HP_GROWTH := 1.19
## Every further tower of the same god costs this much more.
const COST_GROWTH := 0.15
## Damage of level 1 towers against foes with "hide".
const HIDE_FACTOR := 0.5

const FOES := {
	"satyr": {"name": "Satyr", "hp": 42.0, "speed": 1.35, "gold": 4, "hope": 1, "size": 0.8, "color": Color("a8703f"),
		"trait": "Gewöhnlicher Plünderer."},
	"ant": {"name": "Myrmidone", "hp": 19.0, "speed": 1.7, "gold": 2, "hope": 1, "size": 0.55, "color": Color("7a2f2a"),
		"trait": "Kommt in großen Schwärmen. Flächenschaden hilft."},
	"hoplite": {"name": "Knochenhoplit", "hp": 78.0, "speed": 1.05, "gold": 6, "hope": 1, "size": 0.9, "color": Color("d9d2bd"), "armor": true,
		"trait": "Bronzerüstung: halber Schaden durch Pfeile und Kälte, 40 % mehr durch Blitz."},
	"harpy": {"name": "Harpyie", "hp": 45.0, "speed": 1.35, "gold": 5, "hope": 1, "size": 0.75, "color": Color("8d6bb0"), "fly": true,
		"trait": "Fliegt geradeaus über dein Labyrinth. Lava trifft sie nicht."},
	"centaur": {"name": "Zentaur", "hp": 105.0, "speed": 2.2, "gold": 7, "hope": 2, "size": 1.0, "color": Color("8a5a3a"),
		"trait": "Sehr schnell. Bremsen lohnt sich."},
	"siren": {"name": "Sirene", "hp": 110.0, "speed": 1.05, "gold": 9, "hope": 2, "size": 0.9, "color": Color("58c9b0"),
		"trait": "Ihr Gesang halbiert das Angriffstempo naher Türme."},
	"cyclops": {"name": "Zyklop", "hp": 390.0, "speed": 0.8, "gold": 16, "hope": 3, "size": 1.35, "color": Color("7d8a5c"), "heavy": true, "hide": true,
		"trait": "Dicke Haut: Türme der Stufe 1 richten nur halben Schaden an. Lässt sich nur halb so stark bremsen."},
	"snake": {"name": "Hydrabrut", "hp": 60.0, "speed": 1.5, "gold": 2, "hope": 1, "size": 0.6, "color": Color("4c9a5b"),
		"trait": "Schlüpft aus der Hydra."},
	"minotaur": {"name": "Minotauros", "hp": 620.0, "speed": 0.85, "gold": 70, "hope": 8, "size": 1.45, "color": Color("8a3b2a"), "boss": true, "heavy": true,
		"trait": "Boss: Rennt durch Säulen hindurch und zertrümmert sie. Nur Türme halten ihn auf."},
	"medusa": {"name": "Medusa", "hp": 950.0, "speed": 0.75, "gold": 100, "hope": 8, "size": 1.35, "color": Color("5fae6a"), "boss": true, "heavy": true, "hide": true,
		"trait": "Boss: Ihr Blick versteinert Türme, ein Klick befreit sie. Dicke Haut: Stufe 1 richtet nur halben Schaden an."},
	"hydra": {"name": "Hydra", "hp": 1600.0, "speed": 0.62, "gold": 200, "hope": 20, "size": 1.7, "color": Color("3f8f6d"), "boss": true, "heavy": true, "hide": true,
		"trait": "Boss: Heilt sich und lässt Köpfe nachwachsen, Feuer stoppt beides. Dicke Haut: Stufe 1 richtet nur halben Schaden an."},
}

## Each entry: foe, amount, seconds between spawns, start delay.
const WAVES: Array = [
	[["satyr", 8, 1.1, 0.0]],
	[["satyr", 8, 0.9, 0.0], ["ant", 8, 0.4, 6.0]],
	[["harpy", 5, 1.3, 0.0], ["satyr", 9, 0.9, 3.0]],
	[["hoplite", 7, 1.3, 0.0], ["ant", 12, 0.35, 5.0]],
	[["satyr", 8, 0.8, 0.0], ["minotaur", 1, 1.0, 6.0]],
	[["centaur", 9, 1.0, 0.0], ["harpy", 7, 0.9, 4.0]],
	[["ant", 40, 0.22, 0.0], ["hoplite", 8, 0.9, 4.0]],
	[["siren", 4, 2.0, 1.0], ["satyr", 22, 0.45, 0.0]],
	[["cyclops", 6, 2.0, 0.0], ["harpy", 13, 0.55, 5.0]],
	[["hoplite", 12, 0.7, 0.0], ["medusa", 1, 1.0, 5.0]],
	[["centaur", 20, 0.45, 0.0], ["siren", 5, 1.6, 3.0]],
	[["harpy", 26, 0.35, 0.0], ["ant", 44, 0.18, 4.0]],
	[["cyclops", 11, 1.2, 0.0], ["hoplite", 22, 0.45, 3.0]],
	[["centaur", 20, 0.45, 0.0], ["siren", 8, 1.1, 2.0], ["cyclops", 8, 1.4, 5.0]],
	[["satyr", 24, 0.3, 0.0], ["hydra", 1, 1.0, 4.0], ["harpy", 16, 0.8, 12.0]],
]

const SPELL_ORDER: Array[String] = ["bolt", "flood", "time"]
const SPELLS := {
	"bolt": {"name": "Blitzschlag", "cost": 30, "key": "Q", "radius": 1.3, "color": Color("ffe27a"),
		"desc": "Schwerer Schaden in einem kleinen Bereich. Verdoppelt gegen nasse Gegner."},
	"flood": {"name": "Flutwelle", "cost": 35, "key": "W", "radius": 1.9, "color": Color("4fc3e8"),
		"desc": "Spült Gegner zwei Felder zurück und macht sie nass."},
	"time": {"name": "Sand des Kronos", "cost": 45, "key": "E", "radius": 0.0, "color": Color("e7c48a"),
		"desc": "Alle Gegner bewegen sich 5 Sekunden lang um 60 % langsamer."},
}

const RARITY := {
	1: {"name": "Gabe", "color": Color("cfd6e6"), "weight": 1.0},
	2: {"name": "Seltene Gabe", "color": Color("5cc4ff"), "weight": 0.5},
	3: {"name": "Göttliche Gabe", "color": Color("ffc857"), "weight": 0.2},
}

## "god" picks the colour, "tower" makes a boon likelier once that tower stands,
## "max" is how often it can be taken.
const BOONS := {
	"zeus_dmg": {"god": "Zeus", "tower": "zeus", "name": "Zorn des Himmels", "rarity": 1, "max": 3, "desc": "Zeus-Türme verursachen 30 % mehr Schaden."},
	"zeus_chain": {"god": "Zeus", "tower": "zeus", "name": "Springender Funke", "rarity": 1, "max": 2, "desc": "Kettenblitze springen zweimal öfter über."},
	"overload": {"god": "Zeus", "tower": "poseidon", "name": "Sturmflut", "rarity": 2, "max": 1, "desc": "Überladung verdreifacht den Blitzschaden, statt ihn zu verdoppeln."},
	"water_wide": {"god": "Poseidon", "tower": "poseidon", "name": "Hohe See", "rarity": 1, "max": 2, "desc": "Poseidons Wellen reichen 20 % weiter und durchnässen 2 Sekunden länger."},
	"water_dmg": {"god": "Poseidon", "tower": "poseidon", "name": "Druck der Tiefe", "rarity": 2, "max": 1, "desc": "Nasse Gegner erleiden 15 % mehr Schaden aus allen Quellen."},
	"freeze": {"god": "Boreas", "tower": "boreas", "name": "Tiefer Frost", "rarity": 1, "max": 2, "desc": "Gegner bleiben 0,8 Sekunden länger gefroren."},
	"shatter": {"god": "Boreas", "tower": "boreas", "name": "Splitterregen", "rarity": 3, "max": 1, "desc": "Stirbt ein gefrorener Gegner, zerspringt er und trifft alle in der Nähe."},
	"fire_long": {"god": "Hephaistos", "tower": "hephaestus", "name": "Ewige Glut", "rarity": 1, "max": 2, "desc": "Feuerflächen brennen 60 % länger und 30 % heißer."},
	"steam": {"god": "Hephaistos", "tower": "hephaestus", "name": "Überdruck", "rarity": 2, "max": 1, "desc": "Dampfexplosionen treffen doppelt so hart und weiter."},
	"arrow_speed": {"god": "Artemis", "tower": "artemis", "name": "Flinke Finger", "rarity": 1, "max": 3, "desc": "Artemis-Türme schießen 25 % schneller."},
	"arrow_crit": {"god": "Artemis", "tower": "artemis", "name": "Schwachstelle", "rarity": 1, "max": 2, "desc": "Pfeile treffen mit 15 % Chance dreifach."},
	"arrow_double": {"god": "Artemis", "tower": "artemis", "name": "Zwillingspfeil", "rarity": 3, "max": 1, "desc": "Artemis-Türme schießen auf zwei Ziele zugleich."},
	"aura": {"god": "Athene", "tower": "athena", "name": "Strategie", "rarity": 1, "max": 2, "desc": "Athenes Aura gibt zusätzlich 15 % Schaden."},
	"phalanx": {"god": "Athene", "tower": "", "name": "Phalanx", "rarity": 2, "max": 1, "desc": "Türme mit mindestens drei Nachbartürmen greifen 25 % schneller an."},
	"lonely": {"god": "Artemis", "tower": "", "name": "Einsamer Jäger", "rarity": 2, "max": 1, "desc": "Türme ohne Nachbarturm verursachen 45 % mehr Schaden. Säulen zählen nicht."},
	"free_columns": {"god": "Dädalus", "tower": "", "name": "Baumeister", "rarity": 2, "max": 1, "desc": "Säulen sind ab sofort kostenlos."},
	"maze": {"god": "Ariadne", "tower": "", "name": "Roter Faden", "rarity": 2, "max": 1, "desc": "Alle Türme: +1 % Schaden für jedes Wegfeld über 20."},
	"gold_now": {"god": "Hermes", "tower": "", "name": "Voller Beutel", "rarity": 1, "max": 9, "desc": "Du erhältst sofort 90 Gold."},
	"interest": {"god": "Hermes", "tower": "", "name": "Handelsglück", "rarity": 1, "max": 1, "desc": "Nach jeder Welle 12 % Zinsen auf dein Gold, höchstens 40."},
	"hope": {"god": "Hestia", "tower": "", "name": "Warmes Herdfeuer", "rarity": 1, "max": 9, "desc": "Du gewinnst 5 Hoffnung zurück."},
	"souls": {"god": "Hades", "tower": "", "name": "Seelenernte", "rarity": 1, "max": 2, "desc": "Jeder besiegte Gegner gibt zusätzlich 0,7 Gunst."},
	"execute": {"god": "Hades", "tower": "", "name": "Ruf des Styx", "rarity": 3, "max": 1, "desc": "Gegner unter 12 % Leben sterben sofort. Bosse unter 4 %."},
	"cheap_spells": {"god": "Hekate", "tower": "", "name": "Alte Magie", "rarity": 2, "max": 1, "desc": "Zauber kosten ein Drittel weniger Gunst."},
	"war": {"god": "Ares", "tower": "", "name": "Blutrausch", "rarity": 1, "max": 3, "desc": "Alle Türme verursachen 10 % mehr Schaden."},
	"victory": {"god": "Nike", "tower": "", "name": "Siegeslauf", "rarity": 1, "max": 1, "desc": "In den ersten 12 Sekunden jeder Welle greifen Türme 40 % schneller an."},
	"charm": {"god": "Aphrodite", "tower": "", "name": "Betörung", "rarity": 2, "max": 1, "desc": "Fällt ein Gegner unter halbes Leben, läuft er mit 30 % Chance verliebt zurück."},
}

const GOD_COLORS := {
	"Zeus": Color("ffe27a"), "Poseidon": Color("4fc3e8"), "Boreas": Color("bfe9ff"), "Hephaistos": Color("ff8a3d"),
	"Artemis": Color("b9e5a0"), "Athene": Color("f0b95a"), "Dädalus": Color("d8d2c0"), "Ariadne": Color("ff6b7d"),
	"Hermes": Color("ffd34d"), "Hestia": Color("ffab73"), "Hades": Color("a58bff"), "Hekate": Color("d68bff"),
	"Ares": Color("ff5a4d"), "Nike": Color("fff0b0"), "Aphrodite": Color("ff9ecb"),
}

const PLAGUES := {
	"haste": {"name": "Hast", "desc": "Die nächste Welle läuft 25 % schneller."},
	"wrath": {"name": "Zorn", "desc": "Die nächste Welle hat 35 % mehr Leben."},
	"swarm": {"name": "Schwarm", "desc": "Die nächste Welle bringt 40 % mehr Gegner. Bosse ausgenommen."},
	"greed": {"name": "Gier", "desc": "Besiegte Gegner geben in der nächsten Welle kein Gold."},
	"fog": {"name": "Nebel", "desc": "Türme sehen in der nächsten Welle 18 % weniger weit."},
	"wings": {"name": "Schwingen", "desc": "Zusätzlich greift ein Schwarm Harpyien an."},
}

const SHRINES := {
	"height": {"name": "Heiliger Hügel", "desc": "Ein Turm hier sieht 25 % weiter."},
	"altar": {"name": "Opferaltar", "desc": "Ein Turm hier verursacht 30 % mehr Schaden."},
}


static func wave_entries(wave: int) -> Array:
	if wave <= WAVES.size():
		return WAVES[wave - 1].duplicate(true)
	# Endless mode: mix two regular groups, and bring a boss every fifth wave.
	var rng := RandomNumberGenerator.new()
	rng.seed = wave * 7919
	var pool := ["centaur", "hoplite", "harpy", "cyclops", "siren", "ant", "satyr"]
	var amounts := {"centaur": 14, "hoplite": 16, "harpy": 16, "cyclops": 7, "siren": 6, "ant": 34, "satyr": 22}
	var out: Array = []
	for i in 3:
		var foe: String = pool.pop_at(rng.randi() % pool.size())
		out.append([foe, amounts[foe], 12.0 / amounts[foe], i * 4.0])
	if wave % 5 == 0:
		out.append([["minotaur", "medusa", "hydra"][rng.randi() % 3], 1 + (wave - 15) / 10, 3.0, 5.0])
	return out
