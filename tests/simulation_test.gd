extends SceneTree
const Simulation = preload("res://scripts/simulation.gd")
func _initialize() -> void:
	var s = Simulation.new()
	assert(s.validate())
	s.state.mining = false
	var before: float = s.total()
	s.advance(3600)
	assert(absf(s.total()-before) < 0.00001)
	assert(s.amount("hydrogen") > 0)
	assert(s.amount("oxygen") > 0)
	s.state.mining = true
	for r in s.data.recipes:
		s.state.enabled[r.id] = true
	for id in s.data.planets:
		s.state.planet = id
		s.advance(86400)
		assert(s.total() <= s.CAP + 0.00001)
		assert(s.state.energy >= 0 and s.state.energy <= s.ENERGY_CAP)
		for v in s.state.stock.values():
			assert(v >= 0)
	print("Simulation tests passed")
	quit()
