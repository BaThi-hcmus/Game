class_name Raid
extends RefCounted

signal raid_warning(countdown: float, direction: int)
signal raid_started(wave: int, direction: int)
signal raid_ended(won: bool)

enum State { IDLE, WARNING, ACTIVE }

var state: int = State.IDLE
var counter: int = 0
var next_wave: int = 1
var countdown: float = 0.0
var direction: int = 0 # 0=N, 1=E, 2=S, 3=W
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_val: int = 12345) -> void:
	rng.seed = seed_val


func on_return(had_activity: bool, hall_level: int) -> void:
	if not had_activity or state != State.IDLE:
		return
	counter += 1
	if counter >= 3 and hall_level >= 2:
		state = State.WARNING
		countdown = 90.0
		direction = rng.randi_range(0, 3)
		raid_warning.emit(countdown, direction)


func update(delta: float) -> void:
	if state == State.WARNING:
		countdown = maxf(0.0, countdown - delta)
		if countdown <= 0.0:
			start_now()


func start_now() -> void:
	if state != State.WARNING:
		return
	state = State.ACTIVE
	raid_started.emit(next_wave, direction)


func win(economy: Economy) -> int:
	var reward := mini(200, 50 * next_wave)
	economy.banked += reward
	next_wave += 1
	counter = 0
	state = State.IDLE
	raid_ended.emit(true)
	return reward


func lose(stockpile: Stockpile) -> void:
	for id in Stockpile.IDS:
		var cur := stockpile.stored(id)
		var loss := int(floor(float(cur) * 0.2))
		if loss > 0:
			stockpile.spend({id: loss})
	counter = 0
	state = State.IDLE
	raid_ended.emit(false)
