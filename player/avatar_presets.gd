class_name AvatarPresets
## Ready-made builds for the Avatar screen. Each lists what is switched on, and
## the sliders that differ from where they start. Without a
## list, all passive moves stay as a new player has them. A "class" plays exactly like
## the class of that name did, so its numbers come from the tuning files.
## The weapons in them only matter where no loadout was picked.

## What the classes never had.
const CLASS_NUMBERS: Dictionary[StringName, float] = {
	&"avatar/hop_chain_gain": 0.0, &"avatar/hop_turn": 0.0, &"avatar/updraft_carry": 0.0,
}

const ALL: Dictionary[String, Dictionary] = {
	"Rifle": {
		"class": true,
		"on": [&"gun", &"shotgun", &"blink", &"hover", &"bunny_hop"],
	},
	"Katana": {
		"class": true,
		"on": [&"sword", &"shotgun", &"dash", &"grapple", &"wall_run", &"bunny_hop"],
	},
	"Junkrat": {
		"class": true,
		"on": [&"sniper_shotgun", &"sniper", &"satchels", &"wall_kick"],
	},
	"Falcon": {
		"class": true,
		"on": [&"sniper", &"gun", &"grapple", &"fast_harpoon", &"updraft"],
	},
	"All-rounder": {"abilities": [&"dash", &"grapple", &"updraft", &"satchels"]},
	"Bunny hopper": {
		"on": [&"gun", &"sword", &"shotgun", &"dash", &"blink_any_way", &"sprint", &"power_slide", &"slide_jump", &"air_jump",
			&"bunny_hop", &"auto_hop", &"air_strafe", &"wall_kick"],
		"numbers": {
			&"movement/bunny_hop_gain": 1.4, &"movement/bunny_hop_speed_cap": 34.0, &"movement/bunny_hop_min_speed": 4.0,
			&"avatar/hop_chain_gain": 0.25, &"avatar/hop_turn": 0.5, &"avatar/air_strafe_acceleration": 100.0,
			&"avatar/air_strafe_width": 2.4, &"avatar/air_strafe_speed_cap": 40.0, &"movement/overspeed_deceleration": 3.0},
	},
	"Speed demon": {
		"on": [&"sword", &"shotgun", &"dash", &"blink", &"blink_any_way", &"grapple", &"fast_harpoon", &"sprint", &"always_sprint",
			&"power_slide", &"slide_jump", &"ground_pound", &"air_jump", &"bunny_hop", &"auto_hop", &"air_strafe", &"wall_run", &"wall_kick"],
		"numbers": {
			&"avatar/sprint_speed": 15.0, &"avatar/sprint_sideways": 0.7, &"movement/overspeed_deceleration": 2.0,
			&"movement/bunny_hop_speed_cap": 32.0, &"avatar/air_strafe_speed_cap": 34.0, &"avatar/power_slide_boost": 6.0,
			&"avatar/power_slide_speed_cap": 24.0, &"avatar/slide_jump_speed_cap": 28.0, &"avatar/slide_jump_boost": 4.0,
			&"sword_movement/dash_cooldown": 1.0, &"sword_movement/dash_exit_speed": 18.0, &"sword_movement/wall_run_speed": 17.0,
			&"blast_movement/blast_speed_cap": 32.0},
	},
	"Aerial": {
		"on": [&"bow", &"launcher", &"sniper", &"satchels", &"grapple", &"fast_harpoon", &"updraft", &"air_updraft", &"hover",
			&"glide", &"sprint", &"ground_pound", &"air_jump", &"charge_jump", &"wall_climb"],
		"numbers": {
			&"avatar/air_jump_count": 2.0, &"avatar/charge_jump_height": 9.0, &"avatar/glide_fall_speed": 1.6, &"avatar/glide_speed": 14.0,
			&"avatar/glide_dive_speed": 34.0, &"gun_movement/fuel_time": 2.5, &"gun_movement/hover_rise_speed": 3.0,
			&"updraft/updraft_cooldown": 3.0, &"movement/air_acceleration": 60.0, &"avatar/pound_bounce": 0.8, &"avatar/pound_bounce_most": 14.0},
	},
}


static func make(title: String) -> AvatarBuild:
	var build := AvatarBuild.new()
	var preset := ALL[title]
	if preset.has("on"):
		for property: StringName in build.switches:
			build.switches[property] = property in (preset.on as Array)
		var numbers: Dictionary = preset.get("numbers", {})
		if preset.has("class"):
			numbers = CLASS_NUMBERS
		for line: Array in AvatarBuild.SLIDERS:
			var key := AvatarBuild.key_of(line)
			if numbers.has(key):
				build.set_number(line, numbers[key])
			elif preset.has("class"):
				build.set_number(line, (load("res://tuning/%s.tres" % line[0]) as Resource).get(line[1]))
	if preset.has("abilities"):
		build.set_slots(preset.abilities)
	build.limit()
	return build
