extends RefCounted

const CAP := 500.0
const ENERGY_CAP := 100.0
const SOLAR := 25.0
const SAVE_PATH := "user://chemistry_v1.json"
var data: Dictionary = {}
var state: Dictionary = {}
var masses: Dictionary = {}
var resources: Dictionary = {}
var recipes: Array = []

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/chemistry.json"))
	for id in data.substances:
		var m := 0.0
		for atom in data.substances[id].composition:
			m += float(data.atoms[atom]) * float(data.substances[id].composition[atom])
		masses[id] = m / 1000.0
	resources = data.substances.duplicate(true)
	resources.merge(data.materials)
	resources.merge(data.items)
	recipes = data.recipes.duplicate(true)
	recipes.append_array(data.manufacturing)
	reset()

func reset() -> void:
	state = {"stock": {"water":40.0,"carbon":10.0,"co2":20.0,"hematite":20.0,"silica":10.0}, "energy":50.0,"planet":"ice","mining":true,"enabled":{"electro":true},"time":0.0,"last":Time.get_unix_time_from_system(),"log":["启程：实验舱已就绪。"]}

func count_atoms(side: Dictionary, atom: String) -> float:
	var n := 0.0
	for id in side:
		n += float(side[id]) * float(data.substances[id].composition.get(atom, 0))
	return n

func validate() -> bool:
	for r in data.recipes:
		for atom in data.atoms:
			if not is_equal_approx(count_atoms(r.input, atom), count_atoms(r.output, atom)):
				return false
	for r in data.manufacturing:
		if not r.kind in ["processing", "assembly"] or float(r.rate) <= 0.0 or float(r.cost) <= 0.0:
			return false
		var input_mass := 0.0
		var output_mass := 0.0
		for id in r.input:
			if not resources.has(id) or float(r.input[id]) <= 0.0:
				return false
			input_mass += float(r.input[id])
		for id in r.output:
			if not resources.has(id) or float(r.output[id]) <= 0.0:
				return false
			output_mass += float(r.output[id])
		if not is_equal_approx(input_mass, output_mass):
			return false
		for atom in data.atoms:
			if not is_equal_approx(material_atoms(r.input, atom), material_atoms(r.output, atom)):
				return false
	return true

# Manufacturing uses kilograms; recursively resolve material composition.
func atom_fraction(id: String, atom: String) -> float:
	if data.substances.has(id):
		return float(data.substances[id].composition.get(atom, 0)) * float(data.atoms[atom]) / (float(masses[id]) * 1000.0)
	var result := 0.0
	for component in resources[id].mass_fractions:
		result += float(resources[id].mass_fractions[component]) * atom_fraction(component, atom)
	return result

func material_atoms(side: Dictionary, atom: String) -> float:
	var result := 0.0
	for id in side:
		result += float(side[id]) * atom_fraction(id, atom)
	return result

func total() -> float:
	var result := 0.0
	for v in state.stock.values():
		result += float(v)
	return result

func amount(id: String) -> float:
	return float(state.stock.get(id, 0.0))

func add(id: String, kg: float) -> void:
	state.stock[id] = maxf(0.0, amount(id) + kg)

func note(message: String) -> void:
	state.log.push_front(message)
	if state.log.size() > 30:
		state.log.resize(30)

func step(seconds: float) -> void:
	var h := seconds / 3600.0
	state.energy = minf(ENERGY_CAP, float(state.energy) + SOLAR * h)
	if state.mining:
		var rates: Dictionary = data.planets[state.planet].rates
		var sum := 0.0
		for rate in rates.values():
			sum += float(rate)
		var work := minf(h, minf(maxf(0.0, CAP - total()) / sum, float(state.energy) / 4.0))
		for id in rates:
			add(id, float(rates[id]) * work)
		state.energy -= 4.0 * work
	for r in data.recipes:
		if not state.enabled.get(r.id, false):
			continue
		var n := minf(float(r.rate) * h, float(state.energy) / float(r.cost))
		for id in r.input:
			n = minf(n, amount(id) / (float(r.input[id]) * float(masses[id])))
		for id in r.input:
			add(id, -float(r.input[id]) * float(masses[id]) * n)
		for id in r.output:
			add(id, float(r.output[id]) * float(masses[id]) * n)
		state.energy = maxf(0.0, float(state.energy) - n * float(r.cost))
	# Manufacturing rates are batches/hour, inputs and outputs are kg/batch.
	# Items remain whole; store their mass in the shared inventory.
	for r in data.manufacturing:
		if not state.enabled.get(r.id, false):
			continue
		var progress: Dictionary = state.get("manufacturing_progress", {})
		state["manufacturing_progress"] = progress
		var credit := minf(1.0, float(progress.get(r.id, 0.0)) + float(r.rate) * h)
		if credit >= 1.0:
			var ready := float(state.energy) >= float(r.cost)
			for id in r.input:
				ready = ready and amount(id) >= float(r.input[id])
			if ready:
				for id in r.input:
					add(id, -float(r.input[id]))
				for id in r.output:
					add(id, float(r.output[id]))
				state.energy -= float(r.cost)
				credit = 0.0
		progress[r.id] = credit
	state.time += seconds

func advance(seconds: float) -> void:
	var remaining := maxf(0.0, seconds)
	while remaining > 0.000001:
		var dt := minf(10.0, remaining)
		step(dt)
		remaining -= dt

func save_game() -> bool:
	state.last = Time.get_unix_time_from_system()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(state))
	return true

func load_game() -> float:
	if not FileAccess.file_exists(SAVE_PATH):
		return 0.0
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not raw is Dictionary:
		return 0.0
	for key in state:
		if not raw.has(key):
			return 0.0
	if not raw.stock is Dictionary or not raw.enabled is Dictionary or not raw.log is Array or not data.planets.has(raw.planet):
		return 0.0
	state = raw
	var elapsed := clampf(Time.get_unix_time_from_system() - float(state.last), 0.0, 86400.0)
	advance(elapsed)
	if elapsed > 2.0:
		note("离线结算：%.2f 小时" % (elapsed / 3600.0))
	save_game()
	return elapsed
