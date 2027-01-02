class_name MatchHud
extends Control
## The match on screen, in the look of the health bar: score and clock on slanted
## pieces, markers for the hill, the flags, the core and the points of Breach, who got you, and the
## result. Your own side is black on white. KillFeed shows everyone else, and
## Scoreboard has the full table and takes the place of this while it is up.
## Playing alone it only draws the points for the ability shop. Everything is measured on a screen 900 high
## and grows with it.

enum Glyph { RING, BALL, FLAG, HILL, PLAYER, SITE_A, SITE_B, BOMB, TAG, CROWN }

const BEATEN_TIME: float = 2.0
const NEWS_TIME: float = 3.0
## How long the goal of the match, and what to do with what you carry, stay.
const INTRO_TIME: float = 8.0
const HINT_TIME: float = 4.0
const FADE: float = 0.4
## Seconds for a piece to open.
const OPEN: float = 0.18
## Only the closest dog tags are marked.
const MOST_TAG_MARKS: int = 4
## Of the loose bludgers in Bedlam, only the closest are marked.
const MOST_LOOSE_MARKS: int = 3
const TOP: float = 22.0
## The modes in net/modes have something of their own under the score.
const INTRO_LOW: float = TOP + 94.0
const CLOCK: Vector2 = Vector2(96, 32)
const SCORE: Vector2 = Vector2(66, 32)
const GAP: float = 5.0
## Gun Game: the plate with your weapon, below the score.
const WEAPON: float = 34.0
const WEAPON_ICON: Vector2 = Vector2(66, 20)
const WHITE: Color = Color(0.96, 0.96, 0.97)
const CORE_COLOR: Color = Hud.RUSH
## Markers stay this far from the edges, and clear of the score and the health.
const EDGE: Vector2 = Vector2(60, 110)
## The points for the ability shop, right of the heal. The baseline.
const POINTS: Vector2 = Vector2(150, 42)
const POINTS_TIME: float = 1.8

## Respawning is immediate, so this says what happened.
var _beaten_by: String = ""
var _beaten_left: float = 0.0
var _news: String = ""
var _news_left: float = 0.0
var _seconds_before: int = 0
## How long each of these has been on the screen.
var _in_match: float = 0.0
var _round: int = -1
var _carrying: float = 0.0
var _banner: float = 0.0
## False while the replay of a death shows how things were before.
var shows_markers: bool = true
## The points for the shop that were shown last, and how many just came.
var _earned_before: int = 0
var _earned_new: int = 0
var _earned_left: float = 0.0
## Breach: the bar at the point you stand on.
var _work_shown: float = 0.0
## While goals() asks, nothing is drawn and the markers are kept here.
var _gathers: bool = false
var _gathered: Array[Array] = []
## Pixels for each unit.
var _zoom: float = 1.0


func _ready() -> void:
	add_to_group(&"match_hud")
	Net.kill.connect(func(killer: int, victim: int, _killed_with: String, _headshot: bool, _no_scope: bool) -> void:
		if victim == Net.match_.local_id:
			_beaten_by = "%s got you" % Net.name_of(killer) if killer else "You died"
			_beaten_left = BEATEN_TIME)
	Net.news.connect(func(text: String) -> void:
		_news = text
		WorldSounds.tell(&"news", -12.0, 1.0, Sounds.INTERFACE)
		_news_left = NEWS_TIME)


func _process(delta: float) -> void:
	_beaten_left = 0.0 if DeathReplay.playing else _beaten_left - delta  # The replay says it.
	_news_left -= delta
	_count_times(delta)
	_count_points(delta)
	_ring_last_minute()
	queue_redraw()


func _count_times(delta: float) -> void:
	var rules := Net.match_.rules
	if not Net.is_online() or not Net.match_.running or Net.round_number != _round:
		_round = Net.round_number
		_in_match = 0.0
		_carrying = 0.0
		_banner = 0.0
		return
	_in_match += delta
	_carrying = _carrying + delta if _carries(rules) else 0.0
	var goal := rules.mode == MatchRules.Mode.CORE and rules.core.stage == CoreRun.Stage.SCORED
	var round_over := rules.mode == MatchRules.Mode.BOMB and rules.bomb.stage == BombRun.Stage.OVER
	goal = goal or rules.mode == MatchRules.Mode.BREACH and rules.breach.is_peaceful()
	_banner = _banner + delta if rules.over or goal or round_over else 0.0


## Whether you have the core or their flag.
func _carries(rules: MatchRules) -> bool:
	var you := Net.match_.local_id
	if rules.mode == MatchRules.Mode.BOMB:
		return rules.bomb.bomb == BombRun.Bomb.CARRIED and rules.bomb.carrier == you
	if rules.balls():
		return rules.balls().any(func(ball: CoreRun) -> bool: return ball.stage == CoreRun.Stage.CARRIED and ball.holder == you)
	if rules.extra is CrownRules:
		return (rules.extra as CrownRules).wearer == you
	return rules.mode == MatchRules.Mode.FLAGS and rules.flags.any(func(flag: Array) -> bool:
		return not flag.is_empty() and flag[0] == MatchRules.FlagState.CARRIED and flag[1] == you)


func _ring_last_minute() -> void:
	var rules := Net.match_.rules
	# The rounds of these are short, and have sounds of their own.
	var counts := Net.is_online() and Net.match_.running and not rules.over and rules.mode not in [MatchRules.Mode.BREACH, MatchRules.Mode.BOMB]
	var left := rules.seconds_left if counts else 0
	if _seconds_before > 60 and left == 60:
		WorldSounds.tell(&"last_minute", -10.0, 1.0, Sounds.INTERFACE)
	_seconds_before = left


func _draw() -> void:
	_zoom = size.y / 900.0
	if _zoom <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _zoom)
	var middle := size.x * 0.5 / _zoom
	if Net.rejoining or Net.match_.silence() > 1.0:
		_chip(Vector2(middle, 270.0), Net.last_notice if Net.rejoining else "Connection problem", 1.0)
	_draw_points()
	if not Net.is_online() or not Net.match_.running:
		return
	var rules := Net.match_.rules
	if not rules.over and shows_markers:
		_draw_markers(rules)
	_draw_score(rules, middle)
	if rules.over:
		_draw_result(rules, middle)
		return
	if rules.mode == MatchRules.Mode.CORE:
		_draw_core(rules.core, middle)
	elif rules.mode == MatchRules.Mode.BOMB:
		_draw_bomb(rules, middle)
	elif rules.mode == MatchRules.Mode.BEDLAM:
		_draw_kickoff(rules.bedlam.bludgers[0], middle)
	elif rules.extra is ArsenalRules:
		_draw_arsenal(rules.extra, middle)
	elif rules.extra is OutbreakRules:
		_draw_outbreak(rules.extra, middle)
	elif rules.extra is ZonesRules:
		_draw_zones(rules.extra, middle)
	elif rules.mode == MatchRules.Mode.BREACH:
		_draw_breach(rules.breach, middle)
	if _carrying > 0.0 and rules.mode != MatchRules.Mode.BOMB:
		var hint := "Run it in  +2     Throw it in  +1"
		if rules.mode == MatchRules.Mode.FLAGS:
			hint = "Bring it home"
		elif rules.extra:
			hint = "You wear the crown. Stay alive"
		elif rules.mode == MatchRules.Mode.BEDLAM:
			hint += "     Hit someone to kill"
		_chip(Vector2(middle, 650.0), hint, _fade(HINT_TIME - _carrying), _carrying)
	if _beaten_left > 0.0:
		_chip(Vector2(middle, 330.0 if _banner == 0.0 else 430.0), _beaten_by, _fade(_beaten_left), BEATEN_TIME - _beaten_left)
	if _news_left > 0.0 and _banner == 0.0:
		_chip(Vector2(middle, TOP + (134.0 if rules.gives_weapons() else 88.0)), _news, _fade(_news_left), NEWS_TIME - _news_left)


# --- Points for the ability shop ---

func _count_points(delta: float) -> void:
	_earned_left = maxf(0.0, _earned_left - delta)
	var now := Net.earned()
	if now > _earned_before:
		# A goal right after a kill counts up.
		_earned_new = now - _earned_before + (_earned_new if _earned_left > 0.0 else 0)
		_earned_left = POINTS_TIME
	_earned_before = now


func _draw_points() -> void:
	var player := get_tree().get_first_node_in_group(&"local_player") as Player
	if player == null or not Net.started or not player.is_avatar() or player.slow_pace or not shows_markers:
		return
	if Net.unlocked:
		return  # Everything is free.
	var at := Vector2(POINTS.x, 900.0 - POINTS.y)
	_write(at, str(AbilityShop.left(player.build, Net.earned())), 26, Color.WHITE, MenuStyle.BOLD)
	_write(at + Vector2(0.0, 15.0), "points", 13, Color(1, 1, 1, 0.7))
	if _earned_left > 0.0:
		var share := 1.0 - _earned_left / POINTS_TIME
		_write(at + Vector2(0.0, -30.0 - 14.0 * share), "+%d" % _earned_new, 22, Color(CORE_COLOR, _fade(_earned_left)), MenuStyle.BOLD)
	if AbilityShop.can_buy(player.build, Net.earned()):
		_chip(at + Vector2(82.0, -5.0), "%s   Buy" % AbilityBar.key_name(&"avatar_builder"), 1.0)


# --- Score and clock ---

func _draw_score(rules: MatchRules, middle: float) -> void:
	var waiting := Net.roster.size() < 2 and not rules.over
	var bomb: BombRun = rules.bomb if rules.mode == MatchRules.Mode.BOMB and not rules.over else null
	if bomb:
		waiting = bomb.practice
	var clock := Rect2(middle - CLOCK.x * 0.5, TOP, CLOCK.x, CLOCK.y)
	_plate(clock, HealthBar.BACK)
	var last := not waiting and not rules.over and rules.seconds_left <= 60
	if rules.mode == MatchRules.Mode.BREACH:
		waiting = waiting and rules.breach.stage == Breach.Stage.ATTACK
		last = rules.breach.stage == Breach.Stage.ARMED or rules.breach.stage == Breach.Stage.ATTACK and rules.seconds_left <= 10 and not waiting
	if bomb:
		last = not waiting and bomb.stage == BombRun.Stage.LIVE and rules.seconds_left <= 20
	if bomb and bomb.stage == BombRun.Stage.PLANTED:
		# No clock: you have to listen.
		_glyph(Glyph.BOMB, clock.get_center(), 9.0, HealthBar.LOW.lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)))
	else:
		_write(clock.get_center() + Vector2(0.0, 6.0 if waiting else 7.5), ("Practice" if bomb else "Waiting") if waiting else "%d:%02d" % [rules.seconds_left / 60, rules.seconds_left % 60],
			16 if waiting else 21, HealthBar.LOW if last else Color.WHITE, MenuStyle.BOLD)
	var you := Net.match_.local_id
	var own := Net.team_of(you)
	var sides: Array[Array] = []
	if rules.has_teams():
		for team: int in [1, 2]:
			sides.append([rules.team_scores[team], MatchRules.TEAM_COLORS[team], team == own])
	else:
		# You against the best of the others.
		var best := 0
		var best_id := 0
		for id: int in Net.roster:
			if id != you and (best_id == 0 or Net.roster[id].score > best):
				best = Net.roster[id].score
				best_id = id
		sides = [[Net.roster[you].score if Net.roster.has(you) else 0, Net.color_of(you), true], [best, Net.color_of(best_id), false]]
	for i: int in 2:
		var way := i * 2 - 1
		var points: int = sides[i][0]
		var box := Rect2(middle + way * (CLOCK.x * 0.5 + GAP + SCORE.x * 0.5) - SCORE.x * 0.5, TOP, SCORE.x, SCORE.y)
		_plate(box, WHITE if sides[i][2] else HealthBar.BACK, not sides[i][2])
		_write(box.get_center() + Vector2(0.0, 8.5), str(rules.step_at(points) if rules.gives_weapons() else points), 25, HealthBar.BACK if sides[i][2] else Color.WHITE, MenuStyle.BOLD)
		# Fills outwards on the way to the goal.
		var line := Rect2(box.position.x - AbilityBar._lean(SCORE.y + 11.0), box.end.y + 5.0, SCORE.x, 4.0)
		var share := clampf(float(points) / rules.goal(), 0.0, 1.0)
		draw_colored_polygon(AbilityBar.slanted(line, 0.0, 1.0, 1.5), HealthBar.BACK)
		draw_colored_polygon(AbilityBar.slanted(line, 0.0, 1.0), Color(sides[i][1], 0.3))
		if share > 0.01:
			draw_colored_polygon(AbilityBar.slanted(line, 0.0 if way > 0 else 1.0 - share, share if way > 0 else 1.0), (sides[i][1] as Color).lightened(0.15))
		if rules.has_teams():
			_draw_holding(rules, i + 1, box.get_center() + Vector2(way * (SCORE.x * 0.5 + 26.0), 0.0))
	var intro := _fade(INTRO_TIME - _in_match)
	if rules.gives_weapons():
		if not rules.over:
			_draw_steps(rules, middle, intro)
		return
	if rules.mode == MatchRules.Mode.BREACH and not rules.over:
		var job := "Attack" if own == rules.breach.attackers else "Defend"
		_write(Vector2(middle, TOP + 62.0), "%s   Round %d" % [job, rules.breach.number], 16, Color(1, 1, 1, 0.9), MenuStyle.BOLD)
	elif intro > 0.0 and not rules.over:
		var aim := rules.extra.aim() if rules.extra else "%d to win" % rules.goal() + (", or catch the snitch" if rules.mode == MatchRules.Mode.BEDLAM else "")
		_write(Vector2(middle, INTRO_LOW if rules.extra else TOP + 62.0), "%s   %s" % [MatchRules.MODES[rules.mode].name, aim], 16, Color(1, 1, 1, 0.85 * intro))


## Gun Game: your step and its weapon, what comes after it, and who is ahead.
func _draw_steps(rules: MatchRules, middle: float, intro: float) -> void:
	var you := Net.match_.local_id
	var score: int = Net.roster[you].score if Net.roster.has(you) else 0
	var kit := rules.weapon_at(score)
	var step := "%d/%d" % [rules.step_at(score), rules.goal()]
	var title: String = Loadouts.info_of(kit).name
	var after := "Last one" if score >= rules.goal() - 1 else "then  %s" % Loadouts.info_of(rules.weapon_at(score + 1)).name
	var icon: Texture2D = KillFeed.ICONS[(WeaponHolder.Kit.find_key(kit) as String).to_lower()]
	var picture := icon.get_size() * minf(WEAPON_ICON.x / icon.get_width(), WEAPON_ICON.y / icon.get_height())
	# One after the other, as [width, gap after it].
	var widths: Array[float] = [_width(step, 17, MenuStyle.PLAIN), picture.x, _width(title, 20, MenuStyle.BOLD), _width(after, 16, MenuStyle.PLAIN)]
	var gap := 14.0
	var wide := gap * 3.0
	for one: float in widths:
		wide += one
	var box := Rect2(middle - wide * 0.5 - 20.0, TOP + 52.0, wide + 40.0, WEAPON)
	_plate(box, HealthBar.BACK)
	var x := middle - wide * 0.5
	var line := box.get_center().y + 6.5
	_write(Vector2(x + widths[0] * 0.5, line), step, 17, Color(1, 1, 1, 0.7))
	x += widths[0] + gap
	draw_texture_rect(icon, Rect2(Vector2(x, box.get_center().y - picture.y * 0.5), picture), false, WHITE)
	x += widths[1] + gap
	_write(Vector2(x + widths[2] * 0.5, line + 0.5), title, 20, Color.WHITE, MenuStyle.BOLD)
	x += widths[2] + gap
	_write(Vector2(x + widths[3] * 0.5, line), after, 16, Color(1, 1, 1, 0.7))
	var below := Vector2(middle, box.end.y + 20.0)
	if intro > 0.0:
		_write(below, MatchRules.MODES[rules.mode].to_win % rules.goal(), 16, Color(1, 1, 1, 0.85 * intro))
	else:
		_write(below, _who_leads(rules), 16, Color(1, 1, 1, 0.85))


static func _who_leads(rules: MatchRules) -> String:
	var best := 0
	for entry: Dictionary in Net.roster.values():
		best = maxi(best, entry.score)
	var leaders := Net.roster.keys().filter(func(id: int) -> bool: return Net.roster[id].score == best)
	if Net.roster.size() < 2:
		return ""
	if leaders.size() > 1:
		return "%d lead on step %d" % [leaders.size(), rules.step_at(best)]
	return "%s on step %d" % ["You lead" if leaders[0] == Net.match_.local_id else "%s leads" % Net.name_of(leaders[0]), rules.step_at(best)]


## Beside a score: the flag that this team has to guard, faint while it is away,
## or the core if they carry it.
func _draw_holding(rules: MatchRules, team: int, at: Vector2) -> void:
	if rules.mode == MatchRules.Mode.BOMB:
		_draw_alive(team, at)
	elif rules.mode == MatchRules.Mode.FLAGS:
		var home: bool = rules.flags[team][0] == MatchRules.FlagState.HOME
		var pulse := 1.0 if home else 0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.007)
		_glyph(Glyph.FLAG, at, 9.0, Color(MatchRules.TEAM_COLORS[team].lightened(0.3), pulse))
	elif rules.mode == MatchRules.Mode.CORE and rules.core.stage == CoreRun.Stage.CARRIED and Net.team_of(rules.core.holder) == team:
		_glyph(Glyph.BALL, at, 7.0, CORE_COLOR)
	elif rules.mode == MatchRules.Mode.BEDLAM:
		var held := 0
		for ball: CoreRun in rules.bedlam.bludgers:
			if ball.stage == CoreRun.Stage.CARRIED and Net.team_of(ball.holder) == team:
				_glyph(Glyph.BALL, at + Vector2((team * 2 - 3) * 19.0 * held, 0.0), 7.0, CoreView.BLUDGER_COLOR)
				held += 1


## A stroke for each player of a team, faint for those who are out.
func _draw_alive(team: int, at: Vector2) -> void:
	var way := -1.0 if team == 1 else 1.0
	var number := 0
	var players := Net.match_.players
	var ids := players.keys().filter(func(id: int) -> bool: return Net.team_of(id) == team)
	ids.sort_custom(func(a: int, b: int) -> bool: return players[a].health.is_alive() and not players[b].health.is_alive())
	for id: int in ids:
		var box := Rect2(at.x - way * 14.0 + way * number * 11.0 - 3.5, at.y - 9.0, 7.0, 18.0)
		var color := MatchRules.TEAM_COLORS[team].lightened(0.3)
		_plate(box, color if players[id].health.is_alive() else Color(HealthBar.BACK, 0.55), false)
		number += 1


func _draw_result(rules: MatchRules, middle: float) -> void:
	var text := "Draw"
	var color := Color.WHITE
	var yours := false
	if rules.winner_team:
		text = ("%s win" if rules.winner.ends_with("s") else "%s wins") % rules.winner
		color = MatchRules.TEAM_COLORS[rules.winner_team]
		yours = rules.winner_team == Net.team_of(Net.match_.local_id)
	elif rules.winner:
		yours = rules.winner == Net.name_of(Net.match_.local_id)
		text = "You win" if yours else "%s wins" % rules.winner
	var below := "Next match in %d" % rules.seconds_left
	if rules.mode == MatchRules.Mode.BEDLAM and rules.bedlam.snitch.stage == CoreRun.Stage.CARRIED:
		below = "%s caught the snitch     %s" % [Net.name_of(rules.bedlam.snitch.holder), below]
	_draw_banner(middle, text, below, color, yours)


## The big words in the middle: white for your side, with a line in the color of
## whoever did it.
func _draw_banner(middle: float, text: String, below: String, color: Color, yours: bool) -> void:
	text = text.to_upper()
	var open := smoothstep(0.0, OPEN * 1.4, _banner)
	if open <= 0.01:
		return
	var width := maxf(360.0, _width(text, 52, MenuStyle.title_font()) + 110.0)
	var box := Rect2(middle - width * 0.5 * open, 250.0, width * open, 78.0)
	_plate(box, Color(WHITE, 0.95) if yours else HealthBar.BACK, not yours)
	var line := Rect2(box.position.x - AbilityBar._lean(91.0), box.end.y + 7.0, box.size.x, 5.0)
	draw_colored_polygon(AbilityBar.slanted(line, 0.0, 1.0), color.lightened(0.15))
	var alpha := smoothstep(OPEN * 0.7, OPEN * 2.0, _banner)
	_write(Vector2(middle, box.position.y + 57.0), text, 52, Color(HealthBar.BACK if yours else Color.WHITE, alpha), MenuStyle.title_font())
	_write(Vector2(middle, box.end.y + 40.0), below, 18, Color(1, 1, 1, 0.9 * alpha))


# --- Markers ---

## The same places for the minimap, as [place, glyph, color, letter]. The places are
## those of the markers, a little above what they are about.
func goals() -> Array[Array]:
	if not Net.is_online() or not Net.match_.running or Net.match_.rules.over:
		return []
	_gathered.clear()
	_gathers = true
	_draw_markers(Net.match_.rules)
	_gathers = false
	return _gathered


func _draw_markers(rules: MatchRules) -> void:
	if rules.mode == MatchRules.Mode.HILL:
		var text := "%d s" % rules.hill_seconds
		if rules.hill_owner == MatchRules.CONTESTED:
			text = "Contested"
		elif rules.hill_owner == Net.match_.local_id:
			text = "Yours   %d s" % rules.hill_seconds
		_mark(rules.hill_place() + Vector3.UP * 2.2, Glyph.HILL, text, Objectives.hill_color(rules))
	elif rules.mode == MatchRules.Mode.FLAGS:
		var own := Net.team_of(Net.match_.local_id)
		for team: int in [1, 2]:
			var flag: Array = rules.flags[team]
			if flag[0] == MatchRules.FlagState.CARRIED and flag[1] == Net.match_.local_id:
				continue
			var text := "Defend" if team == own else "Take"
			if flag[0] == MatchRules.FlagState.CARRIED:
				text = "Get it back" if team == own else "Protect"
			elif flag[0] == MatchRules.FlagState.DROPPED:
				text = "Return" if team == own else "Pick up"
			elif team == own and _carrying > 0.0:
				text = "Home"
			_mark(Objectives.flag_place(rules, team) + Vector3.UP * 2.9, Glyph.FLAG, text, MatchRules.TEAM_COLORS[team].lightened(0.3))
	elif rules.mode == MatchRules.Mode.CORE:
		_mark_core(rules.core)
	elif rules.mode == MatchRules.Mode.BREACH:
		_mark_sites(rules.breach)
	elif rules.mode == MatchRules.Mode.BEDLAM:
		_mark_bludgers(rules.bedlam)
	elif rules.extra is ZonesRules:
		_mark_zones(rules.extra)
	elif rules.extra is TagsRules:
		_mark_tags(rules.extra)
	elif rules.extra is CrownRules:
		_mark_crown(rules.extra)
	elif rules.mode == MatchRules.Mode.BOMB:
		_mark_bomb(rules.bomb)


func _mark_zones(zones: ZonesRules) -> void:
	var own := Net.team_of(Net.match_.local_id)
	for i: int in zones.places().size():
		var text := "Hold" if zones.owners[i] == own else "Take"
		if zones.contested[i]:
			text = "Contested"
		elif zones.takers[i]:
			text = "Taking" if zones.takers[i] == own else "Losing" if zones.owners[i] == own else "Stop"
		_mark(zones.places()[i] + Vector3.UP * 2.2, Glyph.HILL, text, ModeProps.zone_color(zones, i), ZonesRules.NAMES[i], float(zones.steps[i]) / ZonesRules.STEPS,
				MatchRules.TEAM_COLORS[zones.takers[i]])


func _mark_tags(tags: TagsRules) -> void:
	var own := Net.team_of(Net.match_.local_id)
	var eye := Net.match_.local.global_position
	var near := tags.tags.duplicate()
	near.sort_custom(func(a: Array, b: Array) -> bool: return eye.distance_to(a[2]) < eye.distance_to(b[2]))
	for tag: Array in near.slice(0, MOST_TAG_MARKS):
		_mark((tag[2] as Vector3) + Vector3.UP * 1.5, Glyph.TAG, "Save" if tag[1] == own else "Take", MatchRules.TEAM_COLORS[tag[1]].lightened(0.3))


func _mark_crown(crown: CrownRules) -> void:
	if crown.wearer != Net.match_.local_id:
		_mark(ModeProps.crown_place(crown) + Vector3.UP * 0.7, Glyph.CROWN, Net.name_of(crown.wearer) if crown.wearer else "Take", ModeProps.GOLD)


## Both sites, and the bomb for those who may know where it is.
func _mark_bomb(bomb: BombRun) -> void:
	var you := Net.match_.local_id
	var attacks := bomb.is_attacker(you)
	if bomb.stage in [BombRun.Stage.FREEZE, BombRun.Stage.LIVE]:
		for i: int in bomb.points.bomb_sites.size():
			_mark(bomb.site_place(i) + Vector3.UP * 2.4, Glyph.SITE_B if i else Glyph.SITE_A, "", WHITE)
	match bomb.bomb:
		BombRun.Bomb.DROPPED:
			if attacks:
				_mark(bomb.place + Vector3.UP * 0.9, Glyph.BOMB, "Pick up", CORE_COLOR)
		BombRun.Bomb.PLANTED:
			_mark(bomb.place + Vector3.UP * 0.9, Glyph.BOMB, "Guard" if attacks else "Defuse", HealthBar.LOW)
		BombRun.Bomb.CARRIED:
			if attacks and bomb.carrier != you and Net.match_.players.has(bomb.carrier):
				var carrier := Net.match_.players[bomb.carrier]
				var at := carrier.previous_position.lerp(carrier.global_position, Engine.get_physics_interpolation_fraction())
				_mark(at + Vector3.UP * 2.6, Glyph.BOMB, "", CORE_COLOR)


## The rings, who has a bludger, and while you have none also the closest loose
## ones. Nobody is told where the snitch is.
func _mark_bludgers(bedlam: Bedlam) -> void:
	if _carries(Net.match_.rules):
		_draw_receiver(bedlam.bludgers[0])
	_mark_rings(bedlam.bludgers[0])
	var near: CoreRun = null if _gathers else ball_to_grapple(bedlam)
	if near:
		_brackets(near.shown_place(), Vector2.ONE * 0.5, Vector2(15.0, 15.0), WHITE)
	var loose: Array[CoreRun] = []
	for ball: CoreRun in bedlam.bludgers:
		_mark_carrier(ball)
		if ball.stage == CoreRun.Stage.LOOSE and _carrying == 0.0:
			loose.append(ball)
	var eye := Net.match_.local.global_position
	loose.sort_custom(func(a: CoreRun, b: CoreRun) -> bool: return a.position.distance_to(eye) < b.position.distance_to(eye))
	for ball: CoreRun in loose.slice(0, MOST_LOOSE_MARKS):
		_mark(ball.shown_place() + Vector3.UP * 0.8, Glyph.BALL, "", CoreView.BLUDGER_COLOR)


## What your team has to do at A and B.
func _mark_sites(breach: Breach) -> void:
	var attacks := Net.team_of(Net.match_.local_id) == breach.attackers
	if breach.stage == Breach.Stage.DONE:
		return
	for index: int in 2:
		var armed := breach.stage == Breach.Stage.ARMED
		if armed and index != breach.site:
			continue
		var text := ("Guard" if attacks else "Defuse") if armed else "Arm" if attacks else "Defend"
		var color := BreachView.color_of(breach, index).lightened(0.3)
		if breach.progress[index] > 0 and not attacks and not armed:
			text = "They are on it"
			color = Objectives.CONTESTED
		_mark(breach.place(index) + Vector3.UP * 2.2, Glyph.HILL, "%s   %s" % [Breach.SITE_NAMES[index], text], color, Breach.SITE_NAMES[index] if _gathers else "")


## Who has the core, and which ring is whose.
func _mark_core(core: CoreRun) -> void:
	if _carries(Net.match_.rules):
		_draw_receiver(core)
	if core.stage != CoreRun.Stage.SCORED:
		_mark_rings(core)
	if core.stage == CoreRun.Stage.LOOSE:
		_mark(core.shown_place() + Vector3.UP * 0.8, Glyph.BALL, "", CORE_COLOR)
	_mark_carrier(core)


func _mark_rings(core: CoreRun) -> void:
	var own := Net.team_of(Net.match_.local_id)
	for team: int in core.hoops:
		_mark(core.hoops[team].global_position, Glyph.RING, "Defend" if team == own else "Score", MatchRules.TEAM_COLORS[team].lightened(0.3))


func _mark_carrier(core: CoreRun) -> void:
	if core.stage == CoreRun.Stage.CARRIED and core.holder != Net.match_.local_id and Net.match_.players.has(core.holder):
		var carrier := Net.match_.players[core.holder]
		var at := carrier.previous_position.lerp(carrier.global_position, Engine.get_physics_interpolation_fraction())
		var side := Net.team_of(core.holder)
		var own := Net.team_of(Net.match_.local_id)
		_mark(at + Vector3.UP * 2.6, Glyph.PLAYER, "Protect" if side == own else "Stop", MatchRules.TEAM_COLORS[side].lightened(0.35))


## Brackets around the teammate that a throw would bend to now.
func _draw_receiver(core: CoreRun) -> void:
	if _gathers:
		return
	var own := Net.match_.local
	var way := Basis.from_euler(Vector3(own.input.pitch, own.input.yaw, 0.0)) * Vector3.FORWARD
	var player: Player = Net.match_.players.get(core.find_receiver(Net.match_.local_id, own.motor.eye_position(), way))
	if player == null:
		return
	var feet := player.previous_position.lerp(player.global_position, Engine.get_physics_interpolation_fraction())
	_brackets(feet + Vector3.UP * player.motor.data.body_height * 0.5, Vector2(0.55, player.motor.data.body_height * 0.5 + 0.2), Vector2(12.0, 18.0), CORE_COLOR)


## The loose bludger that the grapple would take now, or null.
func ball_to_grapple(bedlam: Bedlam) -> CoreRun:
	var abilities := Net.match_.local.abilities
	if (not abilities.can_grapple() or abilities.data.grapple_cooldown_ticks > 0 or abilities.data.harpoon != AbilityData.Harpoon.STOWED
			or not abilities.find_grapple_target(Net.match_.local.input.yaw, Net.match_.local.input.pitch).has("core")):
		return null
	var best: CoreRun = null
	for ball: CoreRun in bedlam.bludgers:
		if ball.stage == CoreRun.Stage.LOOSE and (best == null or ball.position.distance_to(abilities.core_at) < best.position.distance_to(abilities.core_at)):
			best = ball
	return best


## Four corners around something, this far from its middle in metres, and at least
## this many pixels.
func _brackets(middle: Vector3, room: Vector2, least: Vector2, color: Color) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(middle):
		return
	var high := camera.unproject_position(middle + camera.global_basis.y).distance_to(camera.unproject_position(middle))
	var half := (room * high).max(least) / _zoom
	var at := camera.unproject_position(middle) / _zoom
	var arm := clampf(half.x * 0.4, 6.0, 20.0)
	for line: Array in [[Color(HealthBar.BACK, 0.5), 4.0], [color, 2.0]]:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var tip := at + half * corner
			draw_polyline(PackedVector2Array([tip - Vector2(arm * corner.x, 0.0), tip, tip - Vector2(0.0, arm * corner.y)]), line[0], line[1], true)


func _draw_kickoff(core: CoreRun, middle: float) -> void:
	if core.stage == CoreRun.Stage.WAITING and core.is_kickoff and core.ticks_left > 0:
		# Each second comes in a little bigger and settles.
		var left := core.ticks_left * Ticks.DELTA
		var fresh := clampf(1.0 - (ceilf(left) - left) / OPEN, 0.0, 1.0)
		_write(Vector2(middle, 320.0 + 10.0 * fresh), str(ceili(left)), roundi(84.0 + 26.0 * fresh), Color(1, 1, 1, 1.0 - 0.5 * fresh), MenuStyle.title_font())


func _draw_core(core: CoreRun, middle: float) -> void:
	_draw_kickoff(core, middle)
	if core.stage == CoreRun.Stage.SCORED:
		var how := "%s ran it in" if core.goal_points == core.tuning.carry_points else "%s threw it in"
		if core.tuning.carry_points == core.tuning.throw_points:
			how = "%s scored"
		if Net.team_of(core.scorer) == 3 - core.scoring_team:
			how = "Own goal by %s"
		_draw_banner(middle, "%s  +%d" % [MatchRules.TEAM_NAMES[core.scoring_team], core.goal_points], how % Net.name_of(core.scorer),
				MatchRules.TEAM_COLORS[core.scoring_team], core.scoring_team == Net.team_of(Net.match_.local_id))


# --- The modes in net/modes, under the score ---

## Who has which zone, in the same order for everyone.
func _draw_zones(zones: ZonesRules, middle: float) -> void:
	for i: int in zones.owners.size():
		var box := Rect2(middle + (i - 1) * 44.0 - 18.0, TOP + 46.0, 36.0, 24.0)
		_zone_plate(box, zones.owners[i], ZonesRules.NAMES[i], float(zones.steps[i]) / ZonesRules.STEPS, MatchRules.TEAM_COLORS[zones.takers[i]])


func _zone_plate(box: Rect2, team: int, letter: String, share: float, taker: Color) -> void:
	_plate(box, MatchRules.TEAM_COLORS[team].lightened(0.1) if team else HealthBar.BACK)
	if share > 0.0:
		draw_colored_polygon(AbilityBar.slanted(box, 0.0, share), Color(taker.lightened(0.25), 0.85))
	_write(box.get_center() + Vector2(0.0, 6.0), letter, 17, Color.WHITE, MenuStyle.BOLD)


## Every weapon on the way, with yours black on white, and a line for each kill.
func _draw_arsenal(arsenal: ArsenalRules, middle: float) -> void:
	var score: int = Net.roster[Net.match_.local_id].score if Net.roster.has(Net.match_.local_id) else 0
	var step := arsenal.step_of(score)
	var wide := 84.0
	var last := ArsenalRules.LADDER.size() - 1
	for i: int in last + 1:
		var box := Rect2(middle + (i - last * 0.5) * (wide + 4.0) - wide * 0.5, TOP + 46.0, wide, 24.0)
		_plate(box, WHITE if i == step else Color(HealthBar.BACK, HealthBar.BACK.a * (0.55 if i < step else 1.0)), i != step)
		_write(box.get_center() + Vector2(0.0, 5.5), ArsenalRules.NAMES[i], 15, HealthBar.BACK if i == step else Color(1, 1, 1, 0.35 if i < step else 0.8), MenuStyle.BOLD if i == step else MenuStyle.PLAIN)
		if i == step and i < last:
			var line := Rect2(box.position.x - AbilityBar._lean(28.0), box.end.y + 4.0, wide, 3.0)
			var share := float(score % arsenal.rules.tuning.arsenal_kills) / arsenal.rules.tuning.arsenal_kills
			draw_colored_polygon(AbilityBar.slanted(line, 0.0, 1.0), Color(1, 1, 1, 0.25))
			if share > 0.0:
				draw_colored_polygon(AbilityBar.slanted(line, 0.0, share), CORE_COLOR)


func _draw_outbreak(outbreak: OutbreakRules, middle: float) -> void:
	var text := "First infection in %d" % outbreak.seconds_to_first
	if outbreak.seconds_to_first == 0:
		text = "Infected   Cut them down" if Net.team_of(Net.match_.local_id) == OutbreakRules.INFECTED else "Survive"
	elif Net.roster.size() < 2:
		text = "Waiting for someone to infect"
	_chip(Vector2(middle, TOP + 58.0), text, 1.0)


# --- Bomb defusal ---

const WHY: Array[String] = ["Time ran out", "Everyone on the other side is out", "The bomb went off", "The bomb was defused"]
const PROGRESS: Vector2 = Vector2(300, 10)


func _draw_bomb(rules: MatchRules, middle: float) -> void:
	var bomb := rules.bomb
	var you := Net.match_.local_id
	var own := Net.match_.local
	if bomb.stage == BombRun.Stage.OVER:
		var yours := bomb.winner == Net.team_of(you)
		_draw_banner(middle, "%s wins the round" % MatchRules.TEAM_NAMES[bomb.winner], WHY[bomb.why], MatchRules.TEAM_COLORS[bomb.winner], yours)
		return
	var use := AbilityBar.key_name(&"use")
	if bomb.stage == BombRun.Stage.FREEZE:
		var attacks := bomb.is_attacker(you)
		_write(Vector2(middle, 236.0), ("Attack" if attacks else "Defend").to_upper(), 46, Color.WHITE, MenuStyle.title_font())
		_write(Vector2(middle, 266.0), "Plant the bomb at A or B" if attacks else "Keep the bomb away from A and B", 18, Color(1, 1, 1, 0.9))
		_write(Vector2(middle, 290.0), "%s   Weapons      %s   Walk quietly" % [AbilityBar.key_name(&"open_weapons"), AbilityBar.key_name(&"walk")], 15, Color(1, 1, 1, 0.65))
		var left := bomb.ticks_left * Ticks.DELTA
		if left > 0.0 and left <= 3.0:
			var fresh := clampf(1.0 - (ceilf(left) - left) / OPEN, 0.0, 1.0)
			_write(Vector2(middle, 380.0 + 10.0 * fresh), str(ceili(left)), roundi(84.0 + 26.0 * fresh), Color(1, 1, 1, 1.0 - 0.5 * fresh), MenuStyle.title_font())
	if Spectator.active:
		var others := "      %s   Next" % AbilityBar.key_name(&"fire") if Spectator.watched else ""
		_chip(Vector2(middle, 800.0), ("Watching %s" % Net.name_of(Spectator.watched) if Spectator.watched else "You are back next round") + others, 1.0)
	var seen := Spectator.watched if Spectator.active else you
	if bomb.acting and (bomb.acting == seen):
		_draw_progress(bomb, middle)
	elif own.health.is_alive() and not DeathReplay.playing:
		match bomb.use_of(you, own):
			BombRun.Use.PLANT:
				_chip(Vector2(middle, 650.0), "%s   Hold to plant the bomb" % use, 1.0)
			BombRun.Use.DEFUSE:
				_chip(Vector2(middle, 650.0), "%s   Hold to defuse the bomb" % use, 1.0)
			_:
				if _carrying > 0.0 and bomb.stage != BombRun.Stage.PLANTED:
					_chip(Vector2(middle, 650.0), "You have the bomb      %s   Drop it" % AbilityBar.key_name(&"avatar_speed_shot"), _fade(HINT_TIME * 1.5 - _carrying), _carrying)
	if bomb.bomb == BombRun.Bomb.CARRIED and bomb.carrier == seen and not DeathReplay.playing:
		_glyph(Glyph.BOMB, Vector2(size.x / _zoom - 46.0, 780.0), 13.0, CORE_COLOR)


func _draw_progress(bomb: BombRun, middle: float) -> void:
	var share := clampf(bomb.act_ticks * Ticks.DELTA / bomb.use_time(), 0.0, 1.0)
	var box := Rect2(middle - PROGRESS.x * 0.5, 640.0, PROGRESS.x, PROGRESS.y)
	_plate(box.grow(3.0), HealthBar.BACK)
	if share > 0.01:
		draw_colored_polygon(AbilityBar.slanted(box, 0.0, share), WHITE)
	var planting := bomb.stage == BombRun.Stage.LIVE
	_write(Vector2(middle, 628.0), "Planting" if planting else "Defusing", 18, Color.WHITE, MenuStyle.BOLD)
	_write(Vector2(middle, 676.0), "%.1f" % maxf(0.0, bomb.use_time() * (1.0 - share)), 16, Color(1, 1, 1, 0.8))


func _draw_breach(breach: Breach, middle: float) -> void:
	var own := Net.team_of(Net.match_.local_id)
	var attacks := own == breach.attackers
	if breach.stage == Breach.Stage.WAITING:
		_write(Vector2(middle, 320.0), str(breach.seconds), 84, Color(1, 1, 1, 0.9), MenuStyle.title_font())
		_chip(Vector2(middle, 365.0), "Stand on A or B to arm the charge" if attacks else "Keep them off A and B", 1.0)
		return
	if breach.stage == Breach.Stage.DONE:
		var winner := breach.winner()
		var why := "The time is up"
		if breach.how == Breach.How.BLOWN:
			why = "%s is gone" % Breach.SITE_NAMES[breach.site]
		elif breach.how == Breach.How.DEFUSED:
			why = "%s defused it" % Net.name_of(breach.defused_by)
		_draw_banner(middle, "%s takes the round" % MatchRules.TEAM_NAMES[winner], why, MatchRules.TEAM_COLORS[winner], winner == own)
		return
	var you := Net.match_.local
	for index: int in 2:
		if not you or not you.health.is_alive() or not breach.is_on(index, you.motor.data.position):
			continue
		if breach.has_work(index, own):
			var doing := "Blocked, they are here too" if breach.contested[index] else "Arming" if attacks else "Defusing"
			_draw_work(middle, doing, breach.share(index), Objectives.CONTESTED if breach.contested[index] else WHITE)
			return
	_work_shown = 0.0


## A bar that fills while you stand there.
func _draw_work(middle: float, text: String, share: float, color: Color) -> void:
	_work_shown = move_toward(_work_shown, share, 0.6 * get_process_delta_time()) if share >= _work_shown else share
	var box := Rect2(middle - 130.0, 620.0, 260.0, 10.0)
	_write(Vector2(middle, 608.0), text, 18, Color.WHITE, MenuStyle.BOLD)
	_plate(box.grow(2.0), HealthBar.BACK)
	if _work_shown > 0.01:
		draw_colored_polygon(AbilityBar.slanted(box, 0.0, _work_shown), color)


## A small sign over a place, with a word and how far it is. Outside of the
## screen it stays at the edge, and an arrow points the way. A zone has a letter,
## and fills up while someone takes it.
func _mark(place: Vector3, glyph: Glyph, text: String, color: Color, letter: String = "", share: float = 0.0, taker: Color = Color.WHITE) -> void:
	if _gathers:
		if glyph in [Glyph.SITE_A, Glyph.SITE_B]:
			letter = "A" if glyph == Glyph.SITE_A else "B"
		_gathered.append([place, glyph, color, letter])
		return
	var camera := get_viewport().get_camera_3d()
	var area := size / _zoom
	if camera == null or area.x < EDGE.x * 4.0:
		return
	var middle := area * 0.5
	var at := camera.unproject_position(place) / _zoom
	var behind := camera.is_position_behind(place)
	var inside := Rect2(EDGE, area - EDGE * 2.0)
	var outside := behind or not inside.has_point(at)
	var way := Vector2.DOWN
	if outside:
		way = at - middle
		if behind:
			way = -way
			way.y = absf(way.y)  # Behind you is at the bottom.
		way = way.normalized() if way.length() > 1.0 else Vector2.DOWN
		var half := inside.size * 0.5
		at = middle + way * minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
	at = Minimap.clear_of(at, middle.x)
	# Out of the way of the crosshair.
	var alpha := lerpf(0.3, 1.0, clampf(at.distance_to(middle) / 140.0, 0.0, 1.0))
	color = Color(color, alpha)
	_glyph(glyph, at, 12.0 if letter else 9.0, color)
	if letter:
		if share > 0.0:
			draw_colored_polygon(AbilityBar.slanted(Rect2(at - Vector2(12.0, 8.4), Vector2(24.0, 16.8)), 0.0, share), Color(taker, alpha))
		_write(at + Vector2(0.0, 5.5), letter, 15, Color(HealthBar.BACK if color.get_luminance() > 0.55 and share < 0.5 else Color.WHITE, alpha), MenuStyle.BOLD)
	if outside:
		var side := way.orthogonal() * 6.0
		var tip := at + way * 27.0
		_stroke(PackedVector2Array([tip - way * 6.0 + side, tip, tip - way * 6.0 - side]), color)
	if text:
		_write(at + Vector2(0.0, -19.0), text, 15, Color(1, 1, 1, alpha), MenuStyle.BOLD)
	_write(at + Vector2(0.0, 28.0), "%d m" % roundi(camera.global_position.distance_to(place)), 13, Color(1, 1, 1, 0.75 * alpha))


# --- Drawing ---

func _glyph(glyph: Glyph, at: Vector2, half: float, color: Color) -> void:
	match glyph:
		Glyph.RING:
			for line: Array in [[Color(HealthBar.BACK, 0.6 * color.a), 5.5], [color, 2.6]]:
				draw_arc(at, half * 0.9, 0.0, TAU, 40, line[0], line[1], true)
		Glyph.BALL:
			draw_circle(at, half * 0.72 + 2.0, Color(HealthBar.BACK, 0.6 * color.a), true, -1.0, true)
			draw_circle(at, half * 0.72, color, true, -1.0, true)
		Glyph.FLAG:
			var cloth := PackedVector2Array([Vector2(-0.5, -0.95), Vector2(0.95, -0.95), Vector2(0.6, -0.4), Vector2(0.95, 0.15), Vector2(-0.5, 0.15)])
			for i: int in cloth.size():
				cloth[i] = at + cloth[i] * half
			_stroke(PackedVector2Array([at + Vector2(-0.62, -1.0) * half, at + Vector2(-0.62, 1.0) * half]), color)
			draw_colored_polygon(cloth, color)
		Glyph.HILL:
			_plate(Rect2(at - Vector2(half, half * 0.7), Vector2(half * 2.0, half * 1.4)).grow(2.0), Color(HealthBar.BACK, 0.6 * color.a), false)
			_plate(Rect2(at - Vector2(half, half * 0.7), Vector2(half * 2.0, half * 1.4)), color, false)
		Glyph.TAG:
			var tag := PackedVector2Array([Vector2(-0.35, -0.9), Vector2(0.35, -0.9), Vector2(0.62, -0.5), Vector2(0.62, 0.9), Vector2(-0.62, 0.9), Vector2(-0.62, -0.5)])
			for i: int in tag.size():
				tag[i] = at + tag[i] * half
			_outlined(tag, color)
			draw_circle(at + Vector2(0.0, -0.5) * half, half * 0.18, Color(HealthBar.BACK, color.a), true, -1.0, true)
		Glyph.CROWN:
			var crown := PackedVector2Array([Vector2(-1, -0.7), Vector2(-0.4, 0.0), Vector2(0, -1), Vector2(0.4, 0.0), Vector2(1, -0.7), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)])
			for i: int in crown.size():
				crown[i] = at + crown[i] * half
			_outlined(crown, color)
		Glyph.SITE_A, Glyph.SITE_B:
			_plate(Rect2(at - Vector2(half, half) * 1.35, Vector2(half, half) * 2.7), Color(HealthBar.BACK, 0.75 * color.a))
			_write(at + Vector2(0.0, half * 0.78), "A" if glyph == Glyph.SITE_A else "B", roundi(half * 2.1), color, MenuStyle.BOLD)
		Glyph.BOMB:
			var box := Rect2(at - Vector2(half, half * 0.45), Vector2(half * 2.0, half * 1.25))
			draw_rect(box.grow(2.5), Color(HealthBar.BACK, 0.6 * color.a))
			draw_rect(box, color)
			draw_rect(Rect2(at + Vector2(-half * 0.5, -half * 0.05), Vector2(half, half * 0.4)), Color(HealthBar.BACK, 0.85 * color.a))
			_stroke(PackedVector2Array([at + Vector2(half * 0.55, -half * 0.45), at + Vector2(half * 0.55, -half * 1.15), at + Vector2(half * 1.0, -half * 1.15)]), color)
		Glyph.PLAYER:
			_stroke(PackedVector2Array([at + Vector2(-0.8, -0.4) * half, at + Vector2(0.0, 0.4) * half, at + Vector2(0.8, -0.4) * half]), color)


func _outlined(shape: PackedVector2Array, color: Color) -> void:
	var edge := shape.duplicate()
	edge.append(edge[0])
	edge.append(edge[1])
	draw_polyline(edge, Color(HealthBar.BACK, 0.6 * color.a), 4.0, true)
	draw_colored_polygon(shape, color)


func _stroke(points: PackedVector2Array, color: Color) -> void:
	draw_polyline(points, Color(HealthBar.BACK, 0.6 * color.a), 5.5, true)
	draw_polyline(points, color, 2.6, true)


func _plate(box: Rect2, color: Color, edge: bool = true) -> void:
	var corners := AbilityBar.slanted(box, 0.0, 1.0)
	draw_colored_polygon(corners, color)
	if edge:
		corners.append(corners[0])
		draw_polyline(corners, Color(1, 1, 1, 0.22 * color.a), 1.2, true)


## A line of text on a black piece that opens from the middle.
func _chip(at: Vector2, text: String, alpha: float, age: float = OPEN) -> void:
	if alpha <= 0.0:
		return
	var width := (_width(text, 17, MenuStyle.PLAIN) + 40.0) * smoothstep(0.0, OPEN, age)
	if width < 2.0:
		return
	_plate(Rect2(at.x - width * 0.5, at.y - 15.0, width, 30.0), Color(HealthBar.BACK, HealthBar.BACK.a * alpha))
	_write(at + Vector2(0.0, 6.0), text, 17, Color(1, 1, 1, alpha * smoothstep(OPEN * 0.6, OPEN, age)))


static func _fade(left: float) -> float:
	return clampf(left / FADE, 0.0, 1.0)


static func _width(text: String, letters: int, font: Font) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x


## Centered on at.x, with at.y on the baseline. The letters are made at their
## real size, so they stay sharp on every screen.
func _write(at: Vector2, text: String, letters: int, color: Color, font: Font = MenuStyle.PLAIN) -> void:
	var real := maxi(1, roundi(letters * _zoom))
	var start := at * _zoom - Vector2(_width(text, real, font) * 0.5, 0.0)
	draw_set_transform(Vector2.ZERO)
	if color.get_luminance() > 0.3:
		draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, real, maxi(2, roundi(3.0 * _zoom)), Color(0, 0, 0, 0.35 * color.a))
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, real, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _zoom)
