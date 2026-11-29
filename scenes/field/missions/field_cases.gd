extends RefCounted

## Positions use walkable points inside the existing response maps.
const EVACUATIONS := {
	&"call_closet_monster": [Vector3(-2.7, 0.05, -13.2), "CAPTIVE", "The prank recording masked a captive. Find the teen inside and lead them out."],
	&"call_overdose": [Vector3(-2, 0.1, -15.5), "JAMES", "Find James inside and bring him to the medical handoff."],
	&"call_domestic": [Vector3(4, 0.1, -16), "JESS", "Reach Jess inside and get her out of the house."],
	&"call_home_invasion": [Vector3(-2, 0.1, -15.5), "SURVIVOR", "Get the trapped resident out of the bedroom."],
	&"call_harbor_truck": [Vector3(-9, 0, -10), "DOCK SURVIVOR", "Reach the cold-storage dock and evacuate the survivor."],
	&"call_diner_hostage": [Vector3(8.8, 0.1, -12.4), "HOSTAGE", "Find the hostage in the diner kitchen. The staff exit leads outside."],
}

## Each lead names a distinguishing observation. Inspect the three field exhibits before
## submitting a match. Unrelated exhibits can be ruled out, but cost report accuracy.
const SURVEYS := {
	&"call_cut_line": ["Trace the cut phone line. Record the channel carrying a voice.", "Voice on an unpowered line", "Open circuit", "Ordinary dial tone"],
	&"call_diversion_suspicious_van": ["Find the plate fragment from the van. The witness read BK-7.", "Plate BK-742", "Plate KB-724", "Plate BK-174"],
	&"call_diversion_breakin": ["Check the shed report. Match the damaged latch with fresh exposed metal.", "Fresh silver gouge", "Old rusted gouge", "Intact latch"],
	&"call_diversion_domestic": ["Trace the repeated scream. Find the device playing a loop.", "Speaker on repeat", "Disconnected speaker", "Live radio traffic"],
	&"call_diversion_warehouse": ["Follow the hum. Identify the relay still transmitting.", "Transmit lamp pulsing", "Standby lamp steady", "Power cable cut"],
	&"call_gas_station": ["Verify the reported shots. Find the recording that repeats exactly.", "Identical bursts on loop", "Traffic noise", "Footsteps on gravel"],
	&"call_noise_party": ["Trace the music to its source before filing the noise complaint.", "Bass through the wall", "Television dialogue", "Fan vibration"],
	&"call_noise_construction": ["Locate the operating tool behind the construction complaint.", "Running compressor", "Cold motor", "Empty tool case"],
	&"call_shoplifting": ["Recover the shop goods bearing the broken security tag.", "Cut security tag", "Paid receipt", "Delivery seal intact"],
	&"call_cult_hideout": ["Trace the broadcast inside. Disconnect the relay carrying the voices.", "Voice carrier locked", "Local test tone", "Dead channel"],
}

const SURVEY_POSITIONS := {
	"lake_house": [Vector3(-1, 0.1, 8.2), Vector3(11, 0.1, -10), Vector3(-8, 0.1, 13)],
	"warehouse_raid": [Vector3(-12, 0, 9), Vector3(-9, 0, -10), Vector3(16, 0, -25)],
	"aspen_drive": [Vector3(-3, 0.1, -9.5), Vector3(11, 0.1, -15), Vector3(0, 0.1, -27)],
	"abandoned_highway": [Vector3(-3, 0, -17), Vector3(-16, 0, -28), Vector3(7, 0, -29)],
}

static func kind(call_id: StringName, fallback: StringName) -> StringName:
	if EVACUATIONS.has(call_id):
		return &"evacuate"
	if SURVEYS.has(call_id):
		return &"trace"
	return fallback


static func briefing(call_id: StringName, fallback: String) -> String:
	if EVACUATIONS.has(call_id):
		return EVACUATIONS[call_id][2]
	if SURVEYS.has(call_id):
		return SURVEYS[call_id][0]
	return fallback
