class_name LightSteps
extends Node3D
## The crystals that lie hidden in the wall and slide out while a lit blade is near, GAME_PLAN 2.4.
## They warn before they go, go slowly, and never while somebody is on them.

const GROUP := &"light_steps"
const REACH := 4.0
const OUT_SECONDS := 0.8
const IN_SECONDS := 3.0
const WARN_SECONDS := 3.0
const BURST_REACH := 8.0
const BURST_STAY := 40.0
const DIM := Color(0.35, 0.35, 0.45)

## Seconds a step stays after the light has gone.
var stay := 25.0
## They came out for good.
var for_good := false

var _steps: Array[Step] = []


class Step:
	var slider: Slider3D
	var left := 0.0
	var warned := false


func _init(sliders: Array[Slider3D]) -> void:
	add_to_group(GROUP)
	for slider in sliders:
		var step := Step.new()
		step.slider = slider
		_steps.append(step)


## All in, or all out for good. At once, for loading a save.
func reset(out: bool) -> void:
	for_good = out
	for step in _steps:
		step.left = 0.0
		step.warned = false
		step.slider.tint = Color.WHITE
		if out:
			step.slider.slide_out(0.0)
		else:
			step.slider.slide_in(0.0)


func come_out_for_good() -> void:
	for_good = true
	for step in _steps:
		_light(step, 0.0)


## Wave 3: they all slide out dark, and stay for as long as the wave takes and then the usual time.
func come_out_dark(wave_seconds: float) -> void:
	for step in _steps:
		_light(step, wave_seconds + stay)
		step.slider.tint = DIM


## The falling light reached one: it catches and stays lit.
func catch_light(slider: Slider3D, note: int) -> void:
	slider.tint = Color.WHITE
	Sounds.play(self, &"bell", slider.global_position, 0.5 * Sounds.note(note), 0.0, false)


func burst(at: Vector3) -> void:
	for step in _steps:
		if step.slider.global_position.distance_to(at) < BURST_REACH:
			_light(step, BURST_STAY)


func _light(step: Step, seconds: float) -> void:
	step.left = maxf(step.left, seconds)
	if step.warned:
		step.warned = false
		step.slider.tint = Color.WHITE
	if not step.slider.is_out:
		step.slider.slide_out(OUT_SECONDS)
		Sounds.play(self, &"bell", step.slider.global_position, Sounds.note(_steps.find(step)), 0.0, false)


func _process(delta: float) -> void:
	if for_good or _steps.is_empty():
		return
	var lamp := Knife.lit()
	for step in _steps:
		if lamp != null and lamp.global_position.distance_to(_middle(step.slider)) < REACH:
			_light(step, stay)
		if not step.slider.is_out:
			continue
		step.left -= delta
		if step.left < WARN_SECONDS and not step.warned:
			step.warned = true
			step.slider.tint = DIM
			Sounds.play(self, &"bell", step.slider.global_position, 0.4, -4.0, false)
		if step.left <= 0.0:
			if _is_used(step.slider):
				step.left = 0.5
			else:
				step.slider.slide_in(IN_SECONDS)
				step.slider.tint = Color.WHITE
				step.warned = false


## Where it is when it is out, so hiding deep in the wall does not count as further away.
func _middle(slider: Slider3D) -> Vector3:
	return (slider.get_parent() as Node3D).global_transform * slider.out_place.origin


func _is_used(slider: Slider3D) -> bool:
	var player := PlantAbility.find_player(self)
	return player != null and (player.ground() == slider or not PlantAbility.hands_on(player, slider).is_empty())
