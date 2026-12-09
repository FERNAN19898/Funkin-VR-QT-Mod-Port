extends AudioStreamPlayer

const ALERT_STREAMS = {
	"1.0": {
		"normal": preload("res://assets/sounds/hazard/old/alert.ogg"),
		"instakill": preload("res://assets/sounds/hazard/old/alertALT.ogg")
	},
	"2.1": {
		1: preload("res://assets/sounds/hazard/old v2.1/alert.ogg"),
		2: preload("res://assets/sounds/hazard/old v2.1/alertDouble.ogg")
	},
	"2.2": {
		1: preload("res://assets/sounds/hazard/alert.ogg"),
		2: preload("res://assets/sounds/hazard/alertDouble.ogg"),
		3: preload("res://assets/sounds/hazard/alertTriple.ogg"),
		4: preload("res://assets/sounds/hazard/alertQuadruple.ogg")
	}
}

func _ready():
	_ensure_alerts_bus()
	bus = "Alerts"
	volume_db = 0.0

static func _ensure_alerts_bus():
	var idx = AudioServer.get_bus_index("Alerts")
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Alerts")
		if AudioServer.get_bus_index("SFX") != -1:
			AudioServer.set_bus_send(idx, "SFX")
	if idx != -1 && AudioServer.get_bus_effect_count(idx) == 0:
		var reverb = AudioEffectReverb.new()
		reverb.room_size = 0.58
		reverb.damping = 0.6
		reverb.spread = 0.85
		reverb.wet = 0.22
		AudioServer.add_bus_effect(idx, reverb, 0)

static func resolve_stream(version: String, level: int, is_instakill: bool = false) -> AudioStream:
	var clamped_level = int(clamp(level, 1, 4))
	var chosen: AudioStream = null
	match version:
		"1.0":
			var bank_old = ALERT_STREAMS["1.0"]
			chosen = bank_old["instakill"] if (is_instakill || clamped_level > 1) else bank_old["normal"]
		"2.1":
			var bank_21 = ALERT_STREAMS["2.1"]
			chosen = bank_21[2] if clamped_level >= 2 else bank_21[1]
		_:
			var bank_22 = ALERT_STREAMS["2.2"]
			chosen = bank_22[clamped_level]
	if chosen is AudioStreamOGGVorbis:
		chosen.loop = false
	return chosen

func get_selected_version() -> String:
	if Settings.has_setting("qt_misc", "alert_sound_version"):
		return str(Settings.get_setting("qt_misc", "alert_sound_version"))
	return "2.2"

func stop_alert():
	stop()
	if Conductor && Conductor.has_method("stop_alert"):
		Conductor.stop_alert()

func play_alert(level: int = 1, is_instakill: bool = false):
	_ensure_alerts_bus()
	var version = get_selected_version()
	var s = resolve_stream(version, level, is_instakill)
	if !s:
		return
	var target_pitch = 1.06 if (is_instakill && version != "1.0") else 1.0
	if Conductor && Conductor.has_method("play_alert") && Conductor.alerts:
		Conductor.alerts.bus = "Alerts"
		Conductor.play_alert(s, target_pitch)
	else:
		bus = "Alerts"
		volume_db = 0.0
		stop()
		stream = s
		pitch_scale = target_pitch
		play()
