extends Node
## Small original synthesized cues. This helper never changes simulation state.
## No audio assets/network required; the owner can mute without replaying missed cues.
var enabled := true
var paused := false
var volume_db := -18.0
var cue_count := 0
var last_cue := ""
var _voices: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
const RATE := 22050
const CUES := {
	"cast":[280.0,170.0,0.16],"tease":[390.0,300.0,0.06],
	"bite":[740.0,1080.0,0.21],"hook":[350.0,880.0,0.15],
	"danger":[195.0,145.0,0.14],"impact":[165.0,65.0,0.09],
	"critical":[260.0,80.0,0.16],"skill":[490.0,820.0,0.16],
	"success":[520.0,1040.0,0.30],"failure":[330.0,140.0,0.24]
}

func _ready() -> void:
	for i in 4:
		var voice = AudioStreamPlayer.new(); voice.volume_db = volume_db; add_child(voice); _voices.append(voice)
		if AudioServer.get_bus_index("SFX") != -1: voice.bus = "SFX"  # 跟着设置里的音效音量（2026-11-08）

func _exit_tree() -> void:
	# Release server playback references before removed modal children are freed.
	for voice in _voices:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
	_voices.clear(); _streams.clear()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled: stop_all()
func set_paused(value: bool) -> void:
	paused = value
	if paused: stop_all()
func stop_all() -> void:
	for voice in _voices: voice.stop()
func set_volume(value_db: float) -> void:
	volume_db = clampf(value_db,-50.0,-6.0)
	for voice in _voices: voice.volume_db = volume_db

func play_cue(cue: String) -> bool:
	if not enabled or paused or not CUES.has(cue): return false
	cue_count += 1; last_cue = cue
	if not _streams.has(cue): _streams[cue] = make_stream(cue)
	if _voices.is_empty(): return true
	var chosen: AudioStreamPlayer = _voices[cue_count % _voices.size()]
	for voice in _voices:
		if not voice.playing: chosen = voice; break
	chosen.stream = _streams[cue]; chosen.play()
	return true

static func make_stream(cue: String) -> AudioStreamWAV:
	var values: Array = CUES.get(cue,CUES.impact)
	var duration = float(values[2]); var samples = int(duration*RATE)
	var data = PackedByteArray(); data.resize(samples*2)
	var phase = 0.0
	for index in samples:
		var t = float(index)/RATE
		var progress = t/duration
		phase += TAU*lerpf(float(values[0]),float(values[1]),progress)/RATE
		var attack = minf(1.0,t/0.008)
		var release = pow(1.0-progress,1.8)
		var wave = sin(phase)*.68+sin(phase*2.0)*.18
		if cue in ["impact","critical","cast"]: wave += sin(float(index)*2.718)*sin(float(index)*1.337)*.14*(1.0-progress)
		if cue == "success": wave = sin(phase)*.55+sin(phase*1.25)*.22+sin(phase*1.5)*.15
		data.encode_s16(index*2,int(clampf(wave*attack*release,-1,1)*19000))
	var stream = AudioStreamWAV.new(); stream.format = AudioStreamWAV.FORMAT_16_BITS; stream.mix_rate = RATE; stream.stereo = false; stream.data = data
	return stream
