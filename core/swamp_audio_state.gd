class_name SwampAudioState
extends RefCounted

enum Mode {
	CALM,
	FADE_OUT_FROGS,
	SILENCE,
	ALERT,
}

const FROG_FADEOUT_S := 0.3
const SILENCE_GAP_S := 1.0
const CALM_DELAY_S := 5.0
const FROG_FADEIN_S := 3.0

var mode: int = Mode.CALM
var phase_timer: float = 0.0
var calm_timer: float = 0.0
var frog_volume: float = 1.0
var drum_volume: float = 0.0
var play_alert_sfx_pending: bool = false


func notify_group_spotted() -> void:
	calm_timer = 0.0
	if mode == Mode.CALM:
		mode = Mode.FADE_OUT_FROGS
		phase_timer = FROG_FADEOUT_S
	elif mode == Mode.ALERT:
		# Second group spotted while already in alert: play alert immediately without silence gap
		play_alert_sfx_pending = true


func consume_alert_sfx() -> bool:
	var v := play_alert_sfx_pending
	play_alert_sfx_pending = false
	return v


func step(dt: float, any_chasing: bool) -> void:
	if any_chasing:
		calm_timer = 0.0
		if mode == Mode.CALM:
			notify_group_spotted()
	else:
		if mode == Mode.ALERT:
			calm_timer += dt
			if calm_timer >= CALM_DELAY_S:
				mode = Mode.CALM
				drum_volume = 0.0
				calm_timer = 0.0

	match mode:
		Mode.CALM:
			drum_volume = 0.0
			frog_volume = minf(1.0, frog_volume + dt / FROG_FADEIN_S)
		Mode.FADE_OUT_FROGS:
			phase_timer -= dt
			frog_volume = clampf(phase_timer / FROG_FADEOUT_S, 0.0, 1.0)
			if phase_timer <= 0.0:
				frog_volume = 0.0
				mode = Mode.SILENCE
				phase_timer = SILENCE_GAP_S
		Mode.SILENCE:
			phase_timer -= dt
			if phase_timer <= 0.0:
				mode = Mode.ALERT
				drum_volume = 1.0
				play_alert_sfx_pending = true
		Mode.ALERT:
			frog_volume = 0.0
			drum_volume = 1.0
