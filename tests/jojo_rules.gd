extends SceneTree

# Tests for schema v2 JoJo-style SRPG rules: 5 core stats, 3-slot gear, hooks,
# seeded RNG + snapshot save/load, weather/fire, EXP/level-up, debates, and duels.
const Pack = preload("res://game/pack.gd")
const Battle = preload("res://game/battle.gd")
const Archive = preload("res://game/archive.gd")
const CombatRules = preload("res://game/combat_rules.gd")

var checks = 0
var failed = 0

func check(ok: bool, msg: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL [JoJo] ", msg)

func _initialize():
	var p = Pack.new()
	var err = p.read("res://packs/jojo_pilot/pack.json")
	check(err == "", "pilot pack valid: " + err)
	if err != "":
		quit(1)
		return
	check(p.is_v2(), "schema v2 detected")
	check(p.rules().zoc == true and p.rules().rng_combat == true, "v2 rules enabled")
	check(p.stats("caocao").has("core") and p.stats("caocao").core.ldr == 95, "5 core stats loaded")
	check(p.has_effect("caocao", "first_strike") and p.has_effect("caocao", "armor_pierce"), "default weapon hooks active")

	# 1. 3-slot gear equip & codex tracking
	check(p.campaign.equip(p.data, "xiahou", "red_hare"), "equip relic red_hare")
	check(p.campaign.equip(p.data, "guo", "silk_robe"), "equip armor silk_robe")
	p.refresh_stats()
	check(p.has_effect("xiahou", "ignore_zoc"), "xiahou gains ignore_zoc")
	check(p.has_effect("guo", "mp_shield"), "guo gains mp_shield")
	check("red_hare" in p.campaign.codex and "azure_blade" in p.campaign.codex, "codex tracks items")

	# 2. Seeded RNG determinism & v2 snapshot save/load (schema 3)
	var b1 = Battle.new(p)
	var b2 = Battle.new(p)
	check(b1.state.weather == "sunny", "turn 1 sunny weather")
	var det = b1.forecast_detail("caocao", Pack.coord("E5"), "spear_e")
	check(det.hit_pct == 100 and det.crit_pct > 0, "forecast detail reports hit/crit")
	check(b1.act("caocao", Pack.coord("E5"), "attack", "spear_e"), "caocao attacks spear_e")
	check(b2.act("caocao", Pack.coord("E5"), "attack", "spear_e"), "deterministic twin attacks")
	check(b1.units == b2.units and b1.state.rng.state == b2.state.rng.state, "seeded RNG produces identical result")
	check(p.campaign.roster.caocao.exp >= 20, "caocao gained EXP")

	# Snapshot save & load via Archive (saveSchema 3)
	var arch = Archive.new()
	arch.save_prefix = "test_jojo_"
	check(arch.save(b1, "manual"), "save schema 3 snapshot")
	var loaded = arch.load_slot(p, "manual")
	check(loaded != null and loaded.units == b1.units and loaded.state.rng.state == b1.state.rng.state, "snapshot restored identically")

	# Fast snapshot undo
	check(b1.undo_snapshot(), "v2 snapshot undo works")
	check(b1.units.caocao.pos == Pack.coord("D5") and not b1.units.caocao.used, "unit reverted by snapshot")

	# 3. Fire skill creates burning tile in sunny weather, blocked in rain
	var b3 = Battle.new(p)
	b3.units.guo.pos = Pack.coord("D5")
	b3.units.caocao.pos = Pack.coord("C5")
	var mp_before = b3.units.guo.mp
	check(b3.act("guo", Pack.coord("E5"), "skill", "fire_ploy"), "guo casts fire_ploy")
	check(b3.units.guo.mp == mp_before - 6, "MP consumed")
	check(b3.state.tile_effect_at(Pack.coord("F5")).get("type", "") == "burning", "fire_ploy ignites tile")
	check(not b3.state.cutins.is_empty(), "skill queued cut-in")
	b3.state.weather = "rain"
	check(b3.skill_targets("guo", Pack.coord("E5"), "fire_ploy").is_empty(), "rain blocks fire_ploy")

	# 4. Adjacent Debate (설전) & Alignment Gauge & Hidden Treasure
	var b4 = Battle.new(p)
	b4.units.caocao.pos = Pack.coord("G5")
	check(b4.act("caocao", Pack.coord("H5"), "wait"), "caocao moves adjacent to chen_gong (I5)")
	check(not b4.state.active_interaction.is_empty() and b4.state.active_interaction.id == "chen_debate", "adjacent debate triggered")
	var picked = b4.resolve_interaction(1) # [궤변] choice
	check(not picked.is_empty(), "debate resolved")
	check(b4.p.campaign.alignment == 25, "alignment shifted +25")
	check(b4.units.chen_gong.statuses.has("confused"), "chen_gong confused by debate")
	check("jade_seal" in b4.p.campaign.inventory, "hidden treasure jade_seal awarded")
	check(not b4.state.cutins.is_empty(), "debate queued cut-in")

	# 5. Adjacent Duel (일기토)
	b4.units.xiahou.pos = Pack.coord("H2")
	check(b4.act("xiahou", Pack.coord("H3"), "wait"), "xiahou moves adjacent to lvbu_guard (H4)")
	check(not b4.state.active_interaction.is_empty() and b4.state.active_interaction.id == "vanguard_duel", "adjacent duel triggered")
	b4.resolve_interaction(0) # 정면 돌파 -> retreat lvbu_guard
	check(not "lvbu_guard" in b4.units and b4.flags.get("duel_won", false), "duel defeated lvbu_guard")

	# 6. EXP level-up increases stats & unlocks class promotion
	var lv_before = b4.p.campaign.roster.caocao.level
	var res = b4.p.campaign.grant_exp(b4.p.data, "caocao", 120)
	check(res.leveled_up and res.level == lv_before + 1, "EXP grants level up")

	# 7. Class hierarchy, N:M matchup matrix, and class promotion
	check(p.class_name_of("lord") == "군주" and p.class_visual("strategist") == "medic", "class metadata & visual fallback")
	check(p.matchup_multiplier("xiahou", "guo") > 1.30 and p.matchup_tag("xiahou", "guo") == "극상성", "cavalry vs mage extreme advantage")
	check(p.matchup_multiplier("xiahou", "spear_e") < 0.90 and p.matchup_tag("xiahou", "spear_e") == "불리", "cavalry vs infantry disadvantage")
	check(p.matchup_multiplier("guo", "spear_e") > 1.30 and p.matchup_tag("guo", "spear_e") == "극상성", "mage vs infantry extreme advantage")
	p.campaign.grant_exp(p.data, "xun", 100)
	check("crossbow" in p.available_promotions("xun"), "Lv.2 bow unlocks crossbow promotion")
	check(p.campaign.promote(p.data, "xun", "crossbow"), "promote xun to crossbow")
	p.refresh_stats()
	check(p.kind("xun") == "crossbow" and int(p.stats("xun").range[0]) == 2 and int(p.stats("xun").range[1]) == 4, "promoted crossbow gains 2~4 range")

	# 8. Terrain conditions (barracks +10% DEF & turn heal) and Weather×Class (rain buffs marine)
	var b5 = Battle.new(p)
	# C4 is barracks ('B') -> defPct 10, healPct 15
	check(p.terrain_def_pct("caocao", Pack.coord("C4")) == 10, "barracks gives +10% defense")
	check(p.terrain_heal_pct(Pack.coord("C4")) == 15, "barracks gives 15% turn heal")
	var dmg_plain = b5.damage("lvbu_guard", "caocao", Pack.coord("D5"), false, Pack.coord("E5"))
	var dmg_barracks = b5.damage("lvbu_guard", "caocao", Pack.coord("C4"), false, Pack.coord("D4"))
	check(dmg_barracks < dmg_plain, "barracks reduces incoming damage")
	b5.units.xun.hp = 10
	b5._tick_statuses(false)
	check(b5.units.xun.hp > 10, "unit on barracks heals at turn start")
	# Marine on river (~) + rain boost (+20% atk/def, +1 move)
	check(p.cost("marine_a", Pack.coord("F4")) == 1, "marine moves freely on river")
	b5.state.weather = "sunny"
	var sunny_move = b5.paths("marine_a").costs.size()
	var sunny_dmg = b5.damage("marine_a", "spear_e", Pack.coord("F5"), false, Pack.coord("F4"))
	b5.state.weather = "rain"
	var rain_move = b5.paths("marine_a").costs.size()
	var rain_dmg = b5.damage("marine_a", "spear_e", Pack.coord("F5"), false, Pack.coord("F4"))
	check(rain_dmg > sunny_dmg, "rain increases marine attack damage")
	check(rain_move > sunny_move, "rain increases marine movement range (+1)")

	# 9. Special attack patterns: surround (8-dir diagonal), line (2-tile straight), catapult (noMoveAttack)
	check(b5.reaches("caocao", Pack.coord("D5"), Pack.coord("E4")), "lord surround pattern reaches diagonal E4")
	check(not b5.reaches("xiahou", Pack.coord("D5"), Pack.coord("E4")), "horse diamond pattern cannot hit diagonal E4")
	# Promote spear_e? Test heavy_spear line pattern directly via Field.in_range
	check(p.field.in_range(Pack.coord("D5"), Pack.coord("F5"), [1, 2], true, "line"), "line pattern reaches 2 tiles straight")
	check(not p.field.in_range(Pack.coord("D5"), Pack.coord("E4"), [1, 2], true, "line"), "line pattern rejects diagonal")
	# Catapult noMoveAttack
	p.campaign.roster["xun"]["class"] = "catapult"
	p.refresh_stats()
	var b6 = Battle.new(p)
	b6.units.xun.pos = Pack.coord("C5")
	check("spear_e" in b6.targets("xun", Pack.coord("C5")), "catapult attacks in place at range 3")
	check(not "spear_e" in b6.targets("xun", Pack.coord("D5")), "catapult cannot attack after moving")

	# 10. Camp shop purchase & battlefield consumable (herb cures status + heals)
	var gold_before = p.campaign.gold
	check(p.campaign.buy_item(p.data, "herb"), "buy herb from camp shop")
	check(p.campaign.gold == gold_before - 120 and "herb" in p.campaign.inventory, "gold deducted & herb added")
	b6.units.caocao.hp = 20
	b6.apply_status("caocao", "taunted", 2)
	check(b6.act("caocao", Pack.coord("D5"), "potion", "herb"), "use herb consumable in battle")
	check(b6.units.caocao.hp == 32 and b6.units.caocao.statuses.is_empty(), "herb healed HP and cured status")

	# 11. Warcraft 2-style 3-state Fog of War
	var b7 = Battle.new(p)
	check(b7.fog.active, "fog of war enabled on v2 pilot")
	check(b7.fog.state_at(Pack.coord("D5")) == 2, "ally starting tile is VISIBLE")
	check(b7.fog.state_at(Pack.coord("L5")) == 0, "far east tile starts UNEXPLORED")
	check(not b7.fog.unit_visible(b7.units, "chen_gong"), "distant enemy chen_gong hidden in fog")
	check(b7.fog.unit_visible(b7.units, "spear_e"), "nearby bridge enemy spear_e visible")
	# Move marine_a east to reveal chen_gong, then retreat to verify EXPLORED (1) hides enemy again
	b7.units.marine_a.pos = Pack.coord("H5")
	b7.fog.recompute(p, b7.units, "sunny")
	check(b7.fog.unit_visible(b7.units, "chen_gong"), "scouting reveals chen_gong")
	b7.units.marine_a.pos = Pack.coord("C5")
	b7.fog.recompute(p, b7.units, "sunny")
	check(b7.fog.state_at(Pack.coord("I5")) == 1, "previously seen tile becomes EXPLORED (dimmed)")
	check(not b7.fog.unit_visible(b7.units, "chen_gong"), "enemy in EXPLORED fog is hidden again")

	# 12. Scout flare skill reveals fog, Canto allows post-action movement, Catapult splash damages adjacent enemies, Stage 2 loads
	b7.units.guo.pos = Pack.coord("E5")
	check(b7.act("guo", Pack.coord("E5"), "skill", "scout_flare"), "guo casts scout_flare")
	check(b7.fog.unit_visible(b7.units, "chen_gong"), "scout_flare reveals hidden chen_gong")
	# Canto with red_hare: xiahou has red_hare (move 6, canto) -> moves 1 tile and attacks -> canto_left > 0
	var b8 = Battle.new(p)
	b8.units.xiahou.pos = Pack.coord("D5")
	b8.units.caocao.pos = Pack.coord("C5")
	check(b8.act("xiahou", Pack.coord("E5"), "attack", "spear_e"), "xiahou with red_hare attacks")
	check(not b8.units.xiahou.used and int(b8.units.xiahou.get("canto_left", 0)) > 0, "canto leaves remaining move after attack")
	check(b8.act("xiahou", Pack.coord("D5"), "wait"), "xiahou completes canto retreat")
	check(b8.units.xiahou.used and int(b8.units.xiahou.get("canto_left", 0)) == 0, "canto finishes unit turn")
	# Stage 2 (puyang_night) validation & catapult splash
	var p2 = Pack.new()
	check(p2.read("res://packs/jojo_pilot/pack.json", "puyang_night") == "", "stage 2 puyang_night loads cleanly")
	var b9 = Battle.new(p2)
	b9.units.siege_a.pos = Pack.coord("E4")
	b9.units.gao_shun.pos = Pack.coord("H4")
	b9.units.zhang_liao.pos = Pack.coord("I4")
	var z_hp_before = b9.units.zhang_liao.hp
	check(b9.act("siege_a", Pack.coord("E4"), "attack", "gao_shun"), "catapult fires at gao_shun")
	check(b9.units.zhang_liao.hp < z_hp_before, "catapult splash damaged adjacent zhang_liao")

	# 13. Multi-skill list, Weapon/Armor mastery Lv.1->Lv.2, and all 5 campaign stages validate & load
	check(CombatRules.known_skills(p, "guo").size() >= 3, "strategist guo knows multiple skills")
	var atk_before_mastery = p.stats("caocao").atk
	var mres = p.campaign.grant_gear_exp(p.data, "caocao", "weapon", 100)
	p.refresh_stats()
	check(mres.leveled_up and mres.level == 2 and p.stats("caocao").atk == atk_before_mastery + 1, "weapon mastery Lv.2 adds +1 atk")
	for stg in ["bridge_clash", "puyang_night", "dingtao_rescue", "xuchang_escort", "guandu_clash"]:
		var sp = Pack.new()
		check(sp.read("res://packs/jojo_pilot/pack.json", stg) == "", "stage loads cleanly: " + stg)

	# 14. Treasure passive effects (auto_exp, mp_regen, hp_regen, armor_pierce), 3-tier class promotion, and procedural BGM/SFX
	var p3 = Pack.new()
	check(p3.read("res://packs/jojo_pilot/pack.json") == "", "reload pilot for treasure/promo check")
	p3.campaign.grant_item("sun_tzu")
	p3.campaign.grant_item("taiping_scroll")
	p3.campaign.grant_item("phoenix_armor")
	p3.campaign.grant_item("sky_piercer")
	check(p3.campaign.equip(p3.data, "caocao", "sun_tzu"), "equip sun_tzu")
	check(p3.campaign.equip(p3.data, "guo", "taiping_scroll"), "equip taiping_scroll")
	check(p3.campaign.equip(p3.data, "xiahou", "phoenix_armor"), "equip phoenix_armor")
	check(p3.campaign.equip(p3.data, "xiahou", "sky_piercer"), "equip sky_piercer")
	p3.refresh_stats()
	var b10 = Battle.new(p3)
	var caocao_exp0 = p3.campaign.roster.caocao.exp
	b10.units.guo.mp = 10
	b10.units.xiahou.hp = 12
	b10._tick_statuses(false)
	check(p3.campaign.roster.caocao.exp >= caocao_exp0 + 15, "sun_tzu grants +15 auto EXP at turn start")
	check(b10.units.guo.mp == 16, "taiping_scroll restores +6 MP at turn start")
	check(b10.units.xiahou.hp > 12, "phoenix_armor regenerates HP at turn start")
	var det_pierce = b10.forecast_detail("caocao", Pack.coord("E5"), "spear_e")
	check("방어관통" in det_pierce.hooks, "azure_blade reports armor_pierce hook")
	var det_piercer = b10.forecast_detail("xiahou", Pack.coord("E5"), "spear_e")
	check("연격" in det_piercer.hooks and "반격봉쇄" in det_piercer.hooks, "sky_piercer reports double_attack & no_counter")
	# 3-tier promotion: horse (tier 1) -> heavy_horse (tier 2) -> tiger_cavalry (tier 3)
	check(p3.class_tier("horse") == 1 and p3.class_tier("heavy_horse") == 2 and p3.class_tier("tiger_cavalry") == 3, "3-tier class hierarchy")
	p3.campaign.grant_exp(p3.data, "xiahou", 300) # Lv.4
	check("heavy_horse" in p3.available_promotions("xiahou"), "Lv.2+ horse unlocks heavy_horse")
	var bonus_hp_before = int(p3.campaign.roster.xiahou.bonus.hp)
	check(p3.campaign.promote(p3.data, "xiahou", "heavy_horse"), "promote xiahou to heavy_horse")
	check(int(p3.campaign.roster.xiahou.bonus.hp) == bonus_hp_before + 4, "promotion grants +4 HP bonus")
	check("tiger_cavalry" in p3.available_promotions("xiahou"), "Lv.4 heavy_horse unlocks tier-3 tiger_cavalry")
	check(p3.campaign.promote(p3.data, "xiahou", "tiger_cavalry"), "promote xiahou to tier-3 tiger_cavalry")
	p3.refresh_stats()
	check(p3.kind("xiahou") == "tiger_cavalry" and p3.class_tier(p3.kind("xiahou")) == 3, "xiahou promoted to tier-3 tiger_cavalry")
	# Procedural BGM & new SFX synthesis
	var SoundScript = load("res://game/sound.gd")
	var snd = SoundScript.new()
	snd._ready()
	for cue_key in ["fire", "water", "cannon", "ploy", "promote", "relic"]:
		check(cue_key in snd.clips and snd.clips[cue_key] is AudioStreamWAV, "SFX synthesized: " + cue_key)
	var bgm_wav = snd._make_bgm("march")
	check(bgm_wav is AudioStreamWAV and bgm_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and bgm_wav.data.size() > 10000, "procedural BGM loop synthesized")
	snd.free()

	print("JoJo Rules: ", checks, " checks, ", failed, " failures")
	quit(1 if failed else 0)
