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
	s.reset()
	s.state.mining = false
	s.state.enabled = {"steel": true, "glass": true, "structure": true}
	s.state.stock = {"iron": 19.6, "carbon": 0.4, "silica": 10.0}
	before = s.total()
	s.advance(7200)
	assert(absf(s.total()-before) < 0.00001)
	assert(is_equal_approx(s.amount("quartz_glass"), 10.0))
	assert(is_equal_approx(s.amount("structural_part"), 20.0))
	assert(is_equal_approx(s.amount("steel"), 0.0))
	s.reset()
	s.state.mining = false
	s.state.enabled = {"structure": true}
	s.state.stock = {"steel": 9.0}
	s.advance(7200)
	assert(is_equal_approx(s.amount("steel"), 9.0))
	assert(s.amount("structural_part") == 0.0)
	print("Simulation tests passed")
	quit()
