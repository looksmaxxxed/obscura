extends RefCounted

# Authored source/filter vocal synthesis, without recordings or speech services.
# A glottal pulse train excites three damped vocal-tract formants; breath,
# cycle jitter and subharmonics keep these reactions distinct from modal foley.
const RATE := 22050
const KINDS := {
	"cantor": ["grunt", "inhale"],
	"sexton": ["murmur", "rasp"],
	"warden": ["hum", "cry"],
}
const TRACTS := {
	"cantor": [92.0, Vector3(430, 1180, 2450), Vector3(100, 150, 230)],
	"sexton": [108.0, Vector3(240, 860, 2090), Vector3(80, 120, 210)],
	"warden": [57.0, Vector3(310, 690, 1720), Vector3(85, 100, 190)],
}


static func samples(foe: String, kind: String, variant: int) -> PackedFloat32Array:
	var tract: Array = TRACTS[foe]
	var inhaling := kind in ["inhale", "breath"]
	var rough := kind in ["rasp", "cry"]
	var duration := 0.46 if inhaling else (0.82 if kind == "cry" else 0.64)
	var count := int(duration * RATE)
	var data := PackedFloat32Array()
	data.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 230123 + ["cantor", "sexton", "warden"].find(foe) * 197 \
			+ variant * 1511 + ["grunt", "inhale", "murmur", "rasp", "hum", "cry", "breath"].find(kind) * 79
	var base: float = float(tract[0]) * (0.95 + variant * 0.05)
	var centers: Vector3 = tract[1]
	var bands: Vector3 = tract[2]
	if kind == "cry":
		base *= 2.35
		centers *= 1.28
	if kind == "breath":
		base = 115.0
		centers = Vector3(590, 1340, 2590)
	var a1 := Vector3.ZERO
	var a2 := Vector3.ZERO
	var drive := Vector3.ZERO
	for band in 3:
		var radius := exp(-PI * bands[band] / RATE)
		a1[band] = 2.0 * radius * cos(TAU * centers[band] / RATE)
		a2[band] = -radius * radius
		drive[band] = 1.0 - radius
	var previous := Vector3.ZERO
	var older := Vector3.ZERO
	var phase := 0.0
	var cycle := 0
	var jitter := 1.0
	var shimmer := 1.0
	var last_flow := 0.0
	var noise_low := 0.0
	var noise_mid := 0.0
	for index in count:
		var t := float(index) / RATE
		var u := t / duration
		var intonation := 1.0 + 0.035 * sin(TAU * 4.7 * t) - 0.14 * u
		if kind == "cry":
			intonation += 0.20 * sin(PI * u) - 0.32 * smoothstep(0.52, 0.85, u)
		phase += base * intonation * jitter / RATE
		if phase >= 1.0:
			phase -= 1.0
			cycle += 1
			jitter = random.randf_range(0.96 if rough else 0.985, 1.04 if rough else 1.015)
			shimmer = random.randf_range(0.75 if rough else 0.94, 1.0)
		# Asymmetric glottal flow, differentiated into a broad harmonic source.
		var flow := 0.5 - 0.5 * cos(PI * phase / 0.58) if phase < 0.58 else \
				cos(PI * 0.5 * (phase - 0.58) / 0.22) if phase < 0.80 else 0.0
		var glottal := (flow - last_flow) * RATE / base * shimmer
		last_flow = flow
		if rough and cycle % 2 == 0:
			glottal *= 0.57 # Diplophonia: alternating vocal-fold cycles.
		var noise := random.randf_range(-1.0, 1.0)
		noise_low += (noise - noise_low) * 0.035
		noise_mid += (noise - noise_mid) * 0.42
		var air := noise_mid - noise_low
		var source := glottal * (0.08 if inhaling else 0.75) \
				+ air * (1.3 if inhaling else (0.32 if rough else 0.055))
		var formants := Vector3.ZERO
		for band in 3:
			formants[band] = drive[band] * source + a1[band] * previous[band] + a2[band] * older[band]
		older = previous
		previous = formants
		var attack := 0.025 if inhaling else 0.065
		var envelope := smoothstep(0.0, attack, t) * (1.0 - smoothstep(duration - 0.14, duration, t))
		envelope *= pow(maxf(0.0, sin(PI * u)), 0.45) * (1.0 - 0.30 * u)
		if kind == "cry":
			envelope *= 0.78 + 0.22 * sin(TAU * 19.0 * t) * smoothstep(0.35, 0.70, u)
		data[index] = (formants.x * 0.72 + formants.y * 0.42 + formants.z * 0.20 \
				+ glottal * (0.003 if inhaling else 0.025) + air * (0.08 if inhaling else 0.004)) * envelope
	return data
