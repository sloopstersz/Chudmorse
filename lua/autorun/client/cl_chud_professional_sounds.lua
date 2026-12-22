-- Sounds of the choke hold and the unarmed takedowns: { frame, sound, who makes it (a attacker, v victim) }.
-- From the Cyberpunk takedowns addon by squidgystuff. Files: sound/chudmorse/professional/<sound>_<number>.wav
ChudPro = ChudPro or {}

ChudPro.Sounds = {
	grab = { { 1, "w_melee_grapple_animals_grapple", "v" }, { 3, "foley_mvs", "a" }, { 5, "g_sc_v_work_grab", "a" }, { 5, "w_melee_grapple_animals_grab_neck", "a" }, { 10, "w_melee_grapple_animals_handgrab", "v" } },
	hold_walk = { { 2, "foley_mvs", "a" }, { 4, "foley_mvs", "v" }, { 18, "foley_mvs", "a" }, { 23, "foley_mvs", "v" }, { 33, "foley_mvs", "a" }, { 38, "foley_mvs", "v" }, { 51, "foley_mvs", "a" }, { 56, "foley_mvs", "v" }, { 67, "foley_mvs", "a" }, { 74, "foley_mvs", "v" }, { 83, "foley_mvs", "a" }, { 91, "foley_mvs", "v" }, { 99, "foley_mvs", "a" }, { 107, "foley_mvs", "v" }, { 117, "foley_mvs", "a" }, { 124, "foley_mvs", "v" }, { 136, "foley_mvs", "a" }, { 141, "foley_mvs", "v" }, { 154, "foley_mvs", "a" }, { 155, "foley_mvs", "v" } },
	struggle = { { 0, "w_melee_grapple_animals_slow_light", "v" }, { 19, "foley_mvs", "a" }, { 38, "w_melee_grapple_animals_slow_heavy", "v" }, { 50, "foley_mvs", "a" }, { 73, "w_melee_grapple_animals_fast_heavy", "v" }, { 80, "foley_mvs", "a" } },
	kill_1 = { { 1, "foley_mvs", "a" }, { 1, "foley_mvs", "v" }, { 1, "w_melee_grapple_animals_neckbrake", "a" }, { 11, "w_melee_grapple_incoming_break_small", "a" }, { 13, "foley_mvs", "v" }, { 15, "w_melee_gore_bones_break", "v" }, { 17, "foley_mvs", "a" }, { 17, "w_melee_gore_bones_heavy", "v" }, { 21, "w_melee_grapple_animals_sub", "a" }, { 26, "foley_mvs", "a" }, { 26, "foley_mvs", "v" }, { 32, "w_melee_grapple_animals_bodyfall", "v" }, { 43, "foley_mvs", "v" }, { 44, "ph_bodyfall_g_avg_knees", "v" }, { 54, "w_melee_grapple_animals_bodyfall", "v" }, { 61, "w_melee_grapple_animals_bodyfall", "a" }, { 63, "ph_bodyfall_g_avg_torso", "v" } },
	kill_2 = { { 1, "foley_mvs", "v" }, { 6, "w_melee_grapple_animals_neckbrake", "a" }, { 7, "foley_mvs", "v" }, { 14, "w_melee_grapple_incoming_break_small", "a" }, { 17, "foley_mvs", "v" }, { 17, "w_melee_gore_bones_heavy", "v" }, { 19, "w_melee_gore_bones_break", "v" }, { 20, "w_melee_fist_whoosh_normal", "a" }, { 24, "w_melee_grapple_animals_sub", "a" }, { 25, "foley_mvs", "v" }, { 26, "w_melee_grapple_animals_bodyfall", "v" }, { 28, "foley_mvs", "a" }, { 33, "ph_bodyfall_g_avg_knees", "v" }, { 39, "ph_bodyfall_g_avg_torso", "v" } },
	kill_3 = { { 0, "w_melee_grapple_incoming_break_large", "a" }, { 1, "w_melee_grapple_animals_backbrake", "a" }, { 2, "foley_mvs", "v" }, { 10, "foley_mvs", "v" }, { 14, "w_melee_fist_whoosh_normal", "a" }, { 19, "foley_mvs", "a" }, { 20, "w_melee_grapple_incoming_break_small", "a" }, { 29, "foley_mvs", "v" }, { 29, "w_melee_gore_bones_break", "v" }, { 30, "w_melee_grapple_animals_sub", "a" }, { 33, "w_melee_grapple_animals_bodyfall", "v" }, { 37, "foley_mvs", "v" }, { 41, "w_melee_body_disposal_add_foley_takedown", "v" }, { 46, "ph_bodyfall_g_avg_torso", "v" } },
}

-- how many recordings there are of each
ChudPro.SoundCount = {
	foley_mvs = 3,
	g_sc_v_work_grab = 3,
	ph_bodyfall_g_avg_knees = 3,
	ph_bodyfall_g_avg_torso = 3,
	w_melee_body_disposal_add_foley_takedown = 3,
	w_melee_fist_whoosh_normal = 3,
	w_melee_gore_bones_break = 3,
	w_melee_gore_bones_heavy = 3,
	w_melee_grapple_animals_backbrake = 3,
	w_melee_grapple_animals_bodyfall = 3,
	w_melee_grapple_animals_fast_heavy = 3,
	w_melee_grapple_animals_grab_neck = 3,
	w_melee_grapple_animals_grapple = 3,
	w_melee_grapple_animals_handgrab = 3,
	w_melee_grapple_animals_neckbrake = 3,
	w_melee_grapple_animals_slow_heavy = 3,
	w_melee_grapple_animals_slow_light = 3,
	w_melee_grapple_animals_sub = 3,
	w_melee_grapple_incoming_break_large = 3,
	w_melee_grapple_incoming_break_small = 3,
}
