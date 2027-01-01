class_name MapMood
extends Resource
## The time of day and the air of one map. One file per map in world/moods,
## named after the map. Nothing here affects gameplay, and none of it depends on
## the quality setting, so everyone sees equally far.
##
## The light that bounces around is worked out ahead of time from these values.
## After a change to the sky, sun, lamps or the map itself, run
## art/bake_light.gd again.

@export_group("Sky")
@export var zenith: Color = Color(0.36, 0.44, 0.55)
@export var horizon: Color = Color(0.72, 0.76, 0.80)
## What is seen below the horizon.
@export var below: Color = Color(0.45, 0.48, 0.52)
## How far the horizon's colour reaches up. Lower is a thinner band.
@export_range(0.05, 1.0) var haze: float = 0.35
@export_range(0.0, 1.0) var clouds: float = 0.4
@export var cloud_color: Color = Color(0.95, 0.96, 0.98)
## Glow in the sky around the sun, and the sun's own size in degrees.
@export var sun_glow: Color = Color(1.0, 0.95, 0.85)
@export_range(0.0, 2.0) var sun_glow_strength: float = 0.35
@export var sun_size: float = 1.6
## How strongly the sky lights the map.
@export_range(0.0, 3.0) var sky_light: float = 0.7
## A sea of clouds below the map.
@export var cloud_sea: bool = false
## Light of a city around the map, low in the sky and on the clouds. 0 is none.
@export var city_glow: Color = Color(1.0, 0.45, 0.6)
@export_range(0.0, 2.0) var city_glow_strength: float = 0.0
## How far up it reaches. Lower is a thinner band.
@export_range(0.02, 1.0) var city_glow_height: float = 0.15

@export_group("Sun")
## Where it stands, in degrees. 90 is east and -90 west. The teams start north
## and south, so keep it near either and above 25: nobody should look into it.
@export_range(-180.0, 180.0) var sun_side: float = 78.0
@export_range(10.0, 90.0) var sun_height: float = 42.0
@export var sun_color: Color = Color.WHITE
@export_range(0.0, 5.0) var sun_energy: float = 1.8

@export_group("Air")
## Share of an enemy's colour that is lost to the air at 100 metres.
@export_range(0.0, 0.6) var fog: float = 0.12
@export var fog_color: Color = Color(0.72, 0.76, 0.80)
## Mist that lies on the ground up to this height. Too thin to hide anyone.
@export var mist_height: float = 0.0
@export_range(0.0, 0.1) var mist: float = 0.0
@export_range(0.0, 1.0) var sun_scatter: float = 0.05
## Of the air in rooms, where it shows shafts of light.
@export_range(0.0, 0.05) var room_haze: float = 0.007
## The same outside, up to a height: it shows the light of lamps and signs in the
## streets. Low quality has none of it, so it has to stay too thin to dim anyone:
## for stronger shafts raise lamp_haze, not this.
@export_range(0.0, 0.01) var street_haze: float = 0.0
@export var street_haze_height: float = 12.0
## How strongly lamps and signs, the sky and the sun light up that air.
@export_range(0.0, 40.0) var lamp_haze: float = 1.0
@export_range(0.0, 1.0) var sky_haze: float = 0.25
@export_range(0.0, 10.0) var sun_haze: float = 4.0
## Motes around the camera.
@export_range(0, 200) var motes: int = 90
@export var mote_color: Color = Color(1.0, 0.97, 0.9)

@export_group("Weather")
## 0 is dry and 1 is soaked: floors darken and mirror, and puddles fill. Sets
## the global shader value "wetness".
@export_range(0.0, 1.0) var wetness: float = 0.0
## How much rain falls. Only for show, and never thick enough to hide anyone.
@export_range(0.0, 1.0) var rain: float = 0.0

@export_group("Lamps")
@export var lamp_color: Color = Color(1.0, 0.86, 0.68)
## 0 is off.
@export_range(0.0, 20.0) var lamp_energy: float = 3.0
## Slim bars where the lamps hang. Off where the map's own model has lamps.
@export var lamp_bars: bool = true
## More lamps than the ones that are hung under flat roofs by themselves: under
## vaults and rafters, where the model shows a light.
@export var more_lamps: PackedVector3Array
## Thin lights along the top of the surf ramps.
@export var ramp_lights: Color = Color(0, 0, 0)

@export_group("Glows")
## How bright the signs of MapGlows shine on what is around them. 0 is off.
@export_range(0.0, 20.0) var glow_energy: float = 3.0

## Dark corners get at least this much light, in the colour of the horizon, so
## that nobody can hide in them. 0 leaves them as they are.
@export_range(0.0, 0.3) var least_light: float = 0.0

@export_group("Players")
## Times the least brightness and the outline of players, where a map is so dark or
## colourful that they need more. See player_rim.gdshaderinc.
@export_range(0.5, 4.0) var player_light: float = 1.0
@export_range(0.5, 4.0) var player_rim: float = 1.0

@export_group("Bloom")
## The soft glow around bright things: how much of it, how far it spreads, and how
## bright something has to be to get one. 1 is white paper in full light.
@export_range(0.0, 2.0) var bloom: float = 0.35
@export_range(0.5, 1.5) var bloom_spread: float = 0.9
@export_range(0.0, 8.0) var bloom_from: float = 1.6
@export_range(0.1, 8.0) var bloom_ease: float = 2.0
## Shares of the seven sizes of glow, small to large. Empty is what Godot does.
@export var bloom_sizes: PackedFloat32Array

@export_group("Picture")
@export_range(0.2, 3.0) var exposure: float = 1.0
@export_range(0.5, 1.5) var contrast: float = 1.0
@export_range(0.0, 1.5) var saturation: float = 1.0
## Tint of the dark and the bright parts. Grey changes nothing.
@export var shadow_tint: Color = Color(0.5, 0.5, 0.5)
@export var bright_tint: Color = Color(0.5, 0.5, 0.5)

@export_group("Sound")
## Name of a loop in audio/ambience, and how loud in decibels.
@export var ambience: StringName = &"open_wind"
@export var ambience_volume: float = -18.0


## Points from the ground to the sun.
func sun_way() -> Vector3:
	var side := deg_to_rad(sun_side)
	var up := deg_to_rad(sun_height)
	return Vector3(sin(side) * cos(up), sin(up), -cos(side) * cos(up))


## The light of the sky from one direction, as sky.gdshader draws it but
## without the detail of the clouds or the sun itself. Linear.
func sky_at(way: Vector3) -> Color:
	var high := maxf(way.y, 0.0)
	var up := 1.0 - exp(-high / maxf(haze, 0.01))
	var color := horizon.srgb_to_linear().lerp(zenith.srgb_to_linear(), up)
	var cover := clouds * smoothstep(0.02, 0.3, way.y) * 0.5
	color = color.lerp(cloud_color.srgb_to_linear(), cover)
	var near := maxf(way.dot(sun_way()), 0.0)
	var glow := sun_glow.srgb_to_linear() * sun_glow_strength * (pow(near, 6.0) * 0.5 + pow(near, 40.0))
	color += glow
	if city_glow_strength > 0.0:
		color += city_glow.srgb_to_linear() * city_glow_strength * exp(-high / city_glow_height)
	if way.y < 0.0:
		color = horizon.srgb_to_linear().lerp(below.srgb_to_linear(), smoothstep(0.0, -0.25, way.y))
	return color * sky_light
