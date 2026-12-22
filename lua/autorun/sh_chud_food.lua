if SERVER then AddCSLuaFile() end

-- Chudmorse food and drinks (weapon_smallconsumable / weapon_bigconsumable).
-- Each item plays its own first-person-and-TPIK eating animation from the Tarkov consumables pack
-- (models/tarkov_inventory/meds/fp/v_food_*.mdl). Items marked swap = true keep their own Chudmorse
-- model: the pack's item mesh is hidden and our model is fitted onto the same bone (see the "fit" of the set).
-- Hold left click to keep eating/drinking; let go to stop. Whatever is left stays in the item.
-- Durations are written in here so the server never has to load the animation models (dedicated servers).

ChudFood = ChudFood or {}

-- Third-person versions of the sequences ("_3rd"/"_3p") are used when a set has them.
-- They are made for a body (not a camera), which fits the TPIK hands better.
CreateConVar("chud_food_tpseq", "1", FCVAR_ARCHIVE + FCVAR_REPLICATED, "Food: use the third-person version of the animations when there is one", 0, 1)

ChudFood.SoundPath = "tarkov_inventory/use/steps/%s.ogg"

-- start: taking it out and opening it. loops: one bite/sip (repeated). once: one sequence per bite, in order.
-- finish: putting it away (the item is used up). A set with neither loops nor once eats in "start" (one bite).
-- { sequence, seconds, third-person sequence }. loopRate < 1 plays the bite slower (longer sips).
-- snd: { seconds into the sequence (at normal speed), sound name in tarkov_inventory/use/steps }.
ChudFood.Sets = {
	can = {
		model = "models/tarkov_inventory/meds/fp/v_food_tarcola.mdl",
		start = { "item_drink_cans_out_to_use", 2.933, "item_drink_cans_out_to_use_3rd" },
		loops = {{ "item_drink_cans_use", 0.667, "item_drink_cans_use_3rd" } },
		finish = { "item_drink_cans_use_to_out", 1.433, "item_drink_cans_use_to_out_3rd" },
		loopRate = 0.5,
		bites = 4,
		snd = {
			item_drink_cans_out_to_use = { { 0.26, "food_drinkcan_00_draw" }, { 0.81, "food_drinkcan_01_open" } },
			item_drink_cans_use = { { 0, "food_drinkcan_02_drink" } },
			item_drink_cans_use_to_out = { { 0.84, "food_drinkcan_03_putaway" } },
		},
		fit = { bone = "k_item_tarcola_LOD0", center = Vector(0, 0, 0), up = Vector(0, -1, 0), thin = Vector(1, 0, 0), height = 5.06,
			hide = { "k_item_tarcola_LOD0", "k_item_tarcola_leaf_LOD0", "k_tc_cup", "k_tc_root" } },
	},
	can_rat = {
		model = "models/tarkov_inventory/meds/fp/v_food_ratcola.mdl",
		start = { "item_drink_cans_out_to_use", 2.933, "item_drink_cans_out_to_use_3rd" },
		loops = {{ "item_drink_cans_use", 0.667, "item_drink_cans_use_3rd" } },
		finish = { "item_drink_cans_use_to_out", 1.433, "item_drink_cans_use_to_out_3rd" },
		loopRate = 0.5,
		bites = 4,
		snd = {
			item_drink_cans_out_to_use = { { 0.26, "food_drinkcan_00_draw" }, { 0.81, "food_drinkcan_01_open" } },
			item_drink_cans_use = { { 0, "food_drinkcan_02_drink" } },
			item_drink_cans_use_to_out = { { 0.84, "food_drinkcan_03_putaway" } },
		},
	},
	can_max = {
		model = "models/tarkov_inventory/meds/fp/v_food_maxenergy.mdl",
		start = { "item_drink_cans_out_to_use", 2.933, "item_drink_cans_out_to_use_3rd" },
		loops = {{ "item_drink_cans_use", 0.667, "item_drink_cans_use_3rd" } },
		finish = { "item_drink_cans_use_to_out", 1.433, "item_drink_cans_use_to_out_3rd" },
		loopRate = 0.5,
		bites = 4,
		snd = {
			item_drink_cans_out_to_use = { { 0.26, "food_drinkcan_00_draw" }, { 0.81, "food_drinkcan_01_open" } },
			item_drink_cans_use = { { 0, "food_drinkcan_02_drink" } },
			item_drink_cans_use_to_out = { { 0.84, "food_drinkcan_03_putaway" } },
		},
	},
	can_hotrod = {
		model = "models/tarkov_inventory/meds/fp/v_food_hotrod.mdl",
		start = { "out_to_use", 2.967, "out_to_use_3rd" },
		loops = {{ "use", 0.667, "use_3rd" } },
		finish = { "use_to_out", 1.467, "use_to_out_3rd" },
		loopRate = 0.5,
		bites = 4,
		snd = {
			out_to_use = { { 0.26, "food_drinkcan_00_draw" }, { 0.82, "food_drinkcan_01_open" } },
			use = { { 0, "food_drinkcan_02_drink" } },
			use_to_out = { { 0.86, "food_drinkcan_03_putaway" } },
		},
	},
	flatcan = {
		model = "models/tarkov_inventory/meds/fp/v_food_sprats.mdl",
		start = { "item_sprats_out_to_use", 2.500, "item_sprats_out_to_use_3rd" },
		loops = {{ "item_sprats_use", 2.433, "item_sprats_use_3rd" } },
		finish = { "item_sprats_use_to_out", 1.167, "item_sprats_use_to_out_3rd" },
		bites = 3,
		snd = {
			item_sprats_out_to_use = { { 0.28, "food_foodcan_00_draw" }, { 0.78, "food_foodcan_01_open" }, { 1.35, "food_foodcan_02_open" } },
			item_sprats_use = { { 0.73, "food_sprats_02_foodtake" }, { 1.62, "food_sprats_03_eat" } },
			item_sprats_use_to_out = { { 0.62, "food_foodcan_05_putaway" } },
		},
		fit = { bone = "k_sprats_root", center = Vector(0, -1.4, 0), up = Vector(0, -1, 0), thin = Vector(1, 0, 0), height = 1.07,
			hide = { "k_sprats_root", "k_sprats_key", "k_sprats_cap", "k_sprats_cap01", "k_sprats_cap02" } },
	},
	herring = {
		model = "models/tarkov_inventory/meds/fp/v_food_herring.mdl",
		start = { "item_food_herring_out_to_use", 3.367 },
		loops = {{ "item_food_herring_use", 1.833 } },
		finish = { "item_food_herring_use_to_out", 0.833 },
		bites = 4,
		snd = {
			item_food_herring_out_to_use = { { 0.38, "food_foodcan_00_draw" }, { 0.79, "food_foodcan_01_open" }, { 1.31, "food_foodcan_02_open" } },
			item_food_herring_use = { { 0.1, "food_foodcan_04_foodtake" } },
			item_food_herring_use_to_out = { { 0.04, "food_foodcan_05_putaway" } },
		},
	},
	condmilk = {
		model = "models/tarkov_inventory/meds/fp/v_food_condmilk.mdl",
		start = { "item_food_condensed_milk_out_to_use", 3.267, "item_food_condensed_milk_out_to_use_3rd" },
		loops = {{ "item_food_condensed_milk_use", 0.933, "item_food_condensed_milk_use_3rd" } },
		finish = { "item_food_condensed_milk_use_to_out", 1.000, "item_food_condensed_milk_use_to_out_3rd" },
		bites = 4,
		snd = {
			item_food_condensed_milk_out_to_use = { { 0.37, "food_foodcan_00_draw" }, { 1.27, "food_foodcan_02_open" } },
			item_food_condensed_milk_use = { { 0.04, "food_drinkcan_02_drink" } },
			item_food_condensed_milk_use_to_out = { { 0.08, "food_drinkcan_03_putaway" }, { 0.55, "food_foodcan_05_putaway" } },
		},
	},
	stew = {
		model = "models/tarkov_inventory/meds/fp/v_food_beefstew.mdl",
		start = { "item_food_beefstew_2_out_to_use", 3.367 },
		loops = {{ "item_food_beefstew_2_use", 1.833 } },
		finish = { "item_food_beefstew_2_use_to_out", 0.833 },
		bites = 4,
		snd = {
			item_food_beefstew_2_out_to_use = { { 0.38, "food_foodcan_00_draw" }, { 0.79, "food_foodcan_01_open" }, { 1.31, "food_foodcan_02_open" } },
			item_food_beefstew_2_use = { { 0.1, "food_foodcan_04_foodtake" } },
			item_food_beefstew_2_use_to_out = { { 0.04, "food_foodcan_05_putaway" } },
		},
		fit = { bone = "k_saira_root", center = Vector(0, -0.97, 0), up = Vector(0, 1, 0), thin = Vector(1, 0, 0), height = 1.93,
			hide = { "k_saira_root", "k_saira_key", "k_saira_cap", "k_saira_cap01", "k_saira_cap02", "k_saira_cap03" } },
	},
	peas = {
		model = "models/tarkov_inventory/meds/fp/v_food_peas.mdl",
		start = { "item_food_peas_out_to_use", 3.367 },
		loops = {{ "item_food_peas_use", 1.833 } },
		finish = { "item_food_peas_use_to_out", 0.833 },
		bites = 4,
		snd = {
			item_food_peas_out_to_use = { { 0.38, "food_foodcan_00_draw" }, { 0.79, "food_foodcan_01_open" }, { 1.31, "food_foodcan_02_open" } },
			item_food_peas_use = { { 0.1, "food_foodcan_04_foodtake" } },
			item_food_peas_use_to_out = { { 0.04, "food_foodcan_05_putaway" } },
		},
	},
	bag = {
		model = "models/tarkov_inventory/meds/fp/v_food_croutons.mdl",
		start = { "borodynsky_out_to_use", 2.000, "borodynsky_out_to_use_3rd" },
		loops = {{ "borodynsky_use", 2.100, "borodynsky_use_3rd" } },
		finish = { "borodynsky_use_to_out", 0.700, "borodynsky_use_to_out_3rd" },
		bites = 4,
		snd = {
			borodynsky_out_to_use = { { 0.75, "food_crackers_01_open" }, { 1.57, "food_crackers_00_draw" } },
			borodynsky_use = { { 0.17, "food_crackers_00_draw" }, { 0.34, "food_crackers_02_foodtake" }, { 0.78, "food_crackers_02_foodtake" }, { 1.42, "food_crackers_03_eat" } },
			borodynsky_use_to_out = { { 0.08, "food_crackers_00_draw" } },
		},
		fit = { bone = "k_item_snacks_emelya_LOD0", center = Vector(0, 0, 0), up = Vector(0, -1, 0), thin = Vector(1, 0, 0), height = 6.80,
			hide = { "k_item_snacks_emelya_LOD0", "k_item_snacks_emelya_ugol_LOD0" } },
	},
	crackers = {
		model = "models/tarkov_inventory/meds/fp/v_food_crackers.mdl",
		start = { "item_galette_out_to_use", 1.733, "item_galette_out_to_use_3rd" },
		loops = {{ "item_galette_use", 2.500, "item_galette_use_3rd" } },
		finish = { "item_galette_use_to_out", 0.800, "item_galette_use_to_out_3rd" },
		bites = 3,
		snd = {
			item_galette_out_to_use = { { 0.23, "food_crackers_00_draw" }, { 0.62, "food_crackers_01_open" } },
			item_galette_use = { { 0.03, "food_crackers_02_foodtake" }, { 1.55, "food_crackers_03_eat" } },
		},
		fit = { bone = "k_item_galette_pile_LOD0", center = Vector(0, 0, 0.06), up = Vector(0, 0, 1), thin = Vector(0, 1, 0), height = 3.37,
			hide = { "k_pack_root", "k_pack_cover00", "k_item_galette_pile_LOD0" } },
	},
	alyonka = {
		model = "models/tarkov_inventory/meds/fp/v_food_alyonka.mdl",
		start = { "item_alyonka_use", 3.933, "item_alyonka_use_3rd" },
		finish = { "item_alyonka_end", 0.067, "item_alyonka_end_3rd" },
		snd = {
			item_alyonka_use = { { 0.32, "food_slippers_00_draw" }, { 1, "food_slippers_01_open" }, { 2.27, "food_alyonka_03_eat" } },
		},
	},
	slickers = {
		model = "models/tarkov_inventory/meds/fp/v_food_slickers.mdl",
		start = { "item_slickers_use", 3.933, "item_slickers_use_3rd" },
		finish = { "item_slickers_end", 0.067, "item_slickers_end_3rd" },
		snd = {
			item_slickers_use = { { 0.32, "food_slippers_00_draw" }, { 1, "food_slippers_01_open" }, { 2.27, "food_slippers_02_eat" } },
		},
	},
	noodles = {
		model = "models/tarkov_inventory/meds/fp/v_food_noodles.mdl",
		start = { "item_food_ranton_out_to_use", 0.700, "item_food_ranton_out_to_use_3rd" },
		once = {{ "item_food_ranton_use_first", 2.200, "item_food_ranton_use_first_3rd" }, { "item_food_ranton_use_last", 1.700, "item_food_ranton_use_last_3rd" } },
		finish = { "item_food_ranton_use_last_to_out", 0.800, "item_food_ranton_use_last_to_out_3rd" },
		snd = {
			item_food_ranton_out_to_use = { { 0.25, "food_crackers_00_draw" }, { 0.51, "food_crackers_00_draw" } },
			item_food_ranton_use_first = { { 0.69, "food_mre_00_draw" }, { 1.21, "food_crackers_01_open" }, { 1.64, "food_flakes_03_eat" } },
			item_food_ranton_use_last = { { 0.53, "food_mre_00_draw" }, { 0.93, "food_crackers_01_open" }, { 1.27, "food_flakes_03_eat" } },
			item_food_ranton_use_last_to_out = { { 0.14, "food_crackers_02_foodtake" } },
		},
	},
	waterration = {
		model = "models/tarkov_inventory/meds/fp/v_food_waterration.mdl",
		start = { "out_to_use", 2.000, "out_to_use_3rd" },
		loops = {{ "use", 1.033, "use_3rd" } },
		finish = { "use_to_out", 1.000, "use_to_out_3rd" },
		bites = 2,
		snd = {
			out_to_use = { { 0.27, "food_waterpack_00_draw" }, { 0.73, "food_waterpack_01_open" } },
			use = { { 0.01, "food_waterpack_02_use" } },
			use_to_out = { { 0, "food_waterpack_03_putaway" } },
		},
	},
	mre = {
		model = "models/tarkov_inventory/meds/fp/v_food_mre.mdl",
		start = { "out_to_use", 1.833, "out_to_use_3rd" },
		loops = {{ "use", 2.367, "use_3rd" } },
		finish = { "idle_to_out", 0.833, "idle_to_out_3rd" },
		loopRate = 1.25,
		bites = 3,
		snd = {
			out_to_use = { { 0.24, "food_mre_00_draw" }, { 0.66, "food_mre_01_open" } },
			use = { { 0.03, "food_mre_02_foodtake" }, { 1.46, "food_crackers_03_eat" } },
		},
	},
	sausage = {
		model = "models/tarkov_inventory/meds/fp/v_food_sausage.mdl",
		start = { "item_food_sausage_out_to_use", 1.433, "item_food_sausage_out_to_use_3rd" },
		once = {{ "item_food_sausage_use_top", 2.200, "item_food_sausage_use_top_3rd" }, { "item_food_sausage_use_middle", 2.200, "item_food_sausage_use_middle_3rd" }, { "item_food_sausage_use_bottom", 2.167, "item_food_sausage_use_bottom_3rd" } },
		finish = { "item_food_sausage_use_to_out_bottom", 0.867, "item_food_sausage_use_to_out_bottom_3rd" },
		snd = {
			item_food_sausage_out_to_use = { { 0.26, "food_sausage_draw" } },
			item_food_sausage_use_top = { { 0.57, "food_sausage_eat_01" } },
			item_food_sausage_use_middle = { { 0.57, "food_sausage_eat_01" } },
			item_food_sausage_use_bottom = { { 0.56, "food_sausage_eat_01" } },
			item_food_sausage_use_to_out_bottom = { { 0.15, "food_sausage_putaway" } },
		},
		fit = { bone = "k_item_food_sausage_body_LOD0", center = Vector(0.12, 0.96, -0.04), up = Vector(0, -1, 0), thin = Vector(1, 0, 0), height = 7.18,
			hide = { "k_item_food_sausage_body_LOD0", "k_item_food_sausage_top_LOD0", "k_item_food_sausage_middle_LOD0", "k_item_food_sausage_bottom_LOD0" } },
	},
	baguette = {
		model = "models/tarkov_inventory/meds/fp/v_food_baguette.mdl",
		start = { "out_to_use", 1.433, "out_to_use_3rd" },
		once = {{ "use_top", 2.200, "use_top_3rd" }, { "use_middle", 2.200, "use_middle_3rd" }, { "use_bottom", 2.167, "use_bottom_3rd" } },
		finish = { "use_to_out_bottom", 0.867, "use_to_out_bottom_3rd" },
		snd = {
			out_to_use = { { 0.26, "food_food_baguette_draw" } },
			use_top = { { 0.57, "food_food_baguette_eat_01" } },
			use_middle = { { 0.57, "food_food_baguette_eat_01" } },
			use_bottom = { { 0.56, "food_food_baguette_eat_01" } },
			use_to_out_bottom = { { 0.15, "food_food_baguette_putaway" } },
		},
	},
	juicebox = {
		model = "models/tarkov_inventory/meds/fp/v_food_applejuice.mdl",
		start = { "out_to_use", 2.600, "out_to_use_3rd" },
		loops = {{ "use", 1.200, "use_3rd" } },
		finish = { "use_to_out", 2.600, "use_to_out_3rd" },
		loopRate = 0.8,
		bites = 4,
		snd = {
			out_to_use = { { 0.23, "food_tetrapakwcap_00_draw" }, { 0.65, "food_tetrapakwcap_01_open" }, { 1.26, "food_tetrapakwcap_02_open" } },
			use = { { 0.02, "food_tetrapakwcap_03_drink" } },
			use_to_out = { { 0.48, "food_tetrapakwcap_04_close" }, { 1.91, "food_tetrapakwcap_05_putaway" } },
		},
		fit = { bone = "k_item_juice_LOD0", center = Vector(0, -5.09, 0), up = Vector(0, -1, 0), thin = Vector(1, 0, 0), height = 10.30,
			hide = { "k_item_juice_LOD0", "k_item_juice_cap_LOD0" } },
	},
	juice_vita = {
		model = "models/tarkov_inventory/meds/fp/v_food_vita.mdl",
		start = { "out_to_use", 2.600, "out_to_use_3rd" },
		loops = {{ "use", 1.200, "use_3rd" } },
		finish = { "use_to_out", 2.600, "use_to_out_3rd" },
		loopRate = 0.8,
		bites = 4,
		snd = {
			out_to_use = { { 0.23, "food_tetrapakwcap_00_draw" }, { 0.65, "food_tetrapakwcap_01_open" }, { 1.26, "food_tetrapakwcap_02_open" } },
			use = { { 0.02, "food_tetrapakwcap_03_drink" } },
			use_to_out = { { 0.48, "food_tetrapakwcap_04_close" }, { 1.91, "food_tetrapakwcap_05_putaway" } },
		},
	},
	milk = {
		model = "models/tarkov_inventory/meds/fp/v_food_milk.mdl",
		start = { "out_to_use", 2.933, "out_to_use_3rd" },
		loops = {{ "use", 0.767, "use_3rd" } },
		finish = { "use_to_out", 1.333, "use_to_out_3rd" },
		loopRate = 0.6,
		bites = 4,
		snd = {
			out_to_use = { { 0.29, "food_tetrapak_00_draw" }, { 0.67, "food_tetrapak_01_open" }, { 1.76, "food_tetrapak_02_open" } },
			use = { { 0.01, "food_tetrapak_03_drink" } },
			use_to_out = { { 0.21, "food_tetrapak_04_putaway" } },
		},
		fit = { bone = "k_tetrapak_root", center = Vector(3.27, -0.08, -0.04), up = Vector(1, 0, 0), thin = Vector(0, 0, 1), height = 6.53,
			hide = { "k_tetrapak_root", "k_tetrapak_bottom_corner_L", "k_tetrapak_bottom_corner_R", "k_tetrapak_bottom_middle", "k_tetrapak_top_middle", "k_tetrapak_top_nose", "k_tetrapak_noserip_0", "k_tetrapak_noserip_1", "k_tetrapak_noserip_2", "k_tetrapak_noserip_3" } },
	},
	bottle = {
		model = "models/tarkov_inventory/meds/fp/v_food_kvass.mdl",
		start = { "out_to_use", 2.867, "out_to_use_3p" },
		loops = {{ "bottle_use", 1.000, "bottle_use_3p" } },
		finish = { "bottle_use_to_out", 2.267, "bottle_use_to_out_3p" },
		loopRate = 0.6,
		bites = 4,
		snd = {
			out_to_use = { { 0.42, "food_tetrapakwcap_00_draw" }, { 0.95, "food_tetrapakwcap_01_open" }, { 1.05, "food_kvass_pshik" }, { 1.47, "food_tetrapakwcap_02_open" } },
			bottle_use = { { 0.01, "food_tetrapakwcap_03_drink" } },
			bottle_use_to_out = { { 0.42, "food_tetrapakwcap_04_close" }, { 1.66, "food_tetrapakwcap_05_putaway" } },
		},
		fit = { bone = "k_item_drink_kvas_LOD0", center = Vector(-0.53, 0.87, -0.36), up = Vector(0, -1, 0), thin = Vector(1, 0, 0), height = 14.43,
			hide = { "k_item_drink_kvas_LOD0", "k_item_drink_kvas_cap_LOD0" } },
	},
	water = {
		model = "models/tarkov_inventory/meds/fp/v_food_water.mdl",
		start = { "item_water_bottle_out_to_use", 2.867, "item_water_bottle_out_to_use_3rd" },
		loops = {{ "item_water_bottle_use", 1.000, "item_water_bottle_use_3rd" } },
		finish = { "item_water_bottle_use_to_out", 2.267, "item_water_bottle_use_to_out_3rd" },
		loopRate = 0.6,
		bites = 4,
		snd = {
			item_water_bottle_out_to_use = { { 0.42, "food_filterbottle_00_draw" }, { 1, "food_tetrapakwcap_01_open" } },
			item_water_bottle_use = { { 0.01, "food_tetrapakwcap_03_drink" } },
			item_water_bottle_use_to_out = { { 0.42, "food_tetrapakwcap_04_close" }, { 1.66, "food_tetrapakwcap_05_putaway" } },
		},
		fit = { bone = "k_item_water_bottle_LOD0", center = Vector(0, -0.18, 0), up = Vector(0, -1, 0), thin = Vector(1, 0, 0), height = 12.84,
			hide = { "k_item_water_bottle_LOD0", "k_item_water_bottle_cap_LOD0" } },
	},
	aquamari = {
		model = "models/tarkov_inventory/meds/fp/v_food_aquamari.mdl",
		start = { "item_filterbottle_out_to_use", 1.700, "item_filterbottle_out_to_use_3rd" },
		loops = {{ "item_filterbottle_use", 0.800, "item_filterbottle_use_3rd" } },
		finish = { "item_filterbottle_use_to_out", 1.600, "item_filterbottle_use_to_out_3rd" },
		loopRate = 0.5,
		bites = 4,
		snd = {
			item_filterbottle_out_to_use = { { 0.19, "food_filterbottle_00_draw" }, { 0.7, "food_filterbottle_01_open" } },
			item_filterbottle_use = { { 0.01, "food_filterbottle_02_drink" } },
			item_filterbottle_use_to_out = { { 0.64, "food_filterbottle_03_close" }, { 0.94, "food_filterbottle_04_putaway" } },
		},
	},
}

-- name, world model (what you see on the ground), set, pool ("small"/"big"), and:
-- swap = true: our model in the hand instead of the pack's mesh (fitted to set.fit)
-- drink = true: drink sounds for NPCs/fallback. kcn = sugary drink that breaks down KCN poison (as before).
-- garbage = false: leaves nothing behind. satiety: the whole item's satiety, instead of the class's.
-- tint = { r, g, b } (0-1) and pulse = true: colour and throbbing size of a swapped-in model. skin: model skin. up/thin: the model's own up/flat axis, when it
-- isn't standing on +Z. ofs/ang/scale: hand-tuned fit corrections (chud_food_tune prints these).
local function C(name, model, extra)
	local t = extra or {}
	t.name, t.model = name, model
	return t
end

ChudFood.Items = {
	-- small: Chudmorse's own models
	can_7up     = C("7 Up", "models/jorddrink/7upcan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_barq    = C("Barq's", "models/jorddrink/barqcan1a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_coz     = C("Soda", "models/jorddrink/cozcan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_cru     = C("Crush", "models/jorddrink/crucan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_dew     = C("Mountain Dew", "models/jorddrink/dewcan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_fos     = C("Soda", "models/jorddrink/foscan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_hei     = C("Heineken", "models/jorddrink/heican01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_mong    = C("Monster", "models/jorddrink/mongcan1a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_pep     = C("Pepsi", "models/jorddrink/pepcan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_red     = C("Red Bull", "models/jorddrink/redcan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	can_spr     = C("Sprite", "models/jorddrink/sprcan01a.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10 }),
	tuna        = C("Can of tuna", "models/jordfood/atun.mdl", { set = "flatcan", pool = "small", swap = true }),
	chips_fritos= C("Fritos", "models/foodnhouseholditems/chipsfritos.mdl", { set = "bag", pool = "small", swap = true, garbage = false }),
	chips_lays3 = C("Lay's", "models/foodnhouseholditems/chipslays3.mdl", { set = "bag", pool = "small", swap = true, garbage = false }),
	chips_lays5 = C("Lay's", "models/foodnhouseholditems/chipslays5.mdl", { set = "bag", pool = "small", swap = true, garbage = false }),
	juice_small = C("Juice box", "models/foodnhouseholditems/juicesmall.mdl", { set = "juicebox", pool = "small", swap = true, drink = true, kcn = 10 }),
	burger_box  = C("Burger", "models/foodnhouseholditems/mcdburgerbox.mdl", { set = "crackers", pool = "small", swap = true }),

	-- small: drink pack cans (one model, label by skin)
	coke        = C("Coca-Cola", "models/johnmason/food/w_coca_cola_can.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10, skin = 0, up = Vector(0, 1, 0), thin = Vector(1, 0, 0) }),
	pepsi       = C("Pepsi", "models/johnmason/food/w_coca_cola_can.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10, skin = 1, up = Vector(0, 1, 0), thin = Vector(1, 0, 0) }),
	dew         = C("Mountain Dew", "models/johnmason/food/w_coca_cola_can.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10, skin = 2, up = Vector(0, 1, 0), thin = Vector(1, 0, 0) }),
	monster     = C("Monster Energy", "models/johnmason/food/w_coca_cola_can.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10, skin = 3, up = Vector(0, 1, 0), thin = Vector(1, 0, 0) }),
	fanta       = C("Fanta", "models/johnmason/food/w_coca_cola_can.mdl", { set = "can", pool = "small", swap = true, drink = true, kcn = 10, skin = 4, up = Vector(0, 1, 0), thin = Vector(1, 0, 0) }),
	gg_water    = C("Gamer Girl Water", "models/johnmason/food/w_coca_cola_can.mdl", { set = "can", pool = "small", swap = true, drink = true, skin = 5, up = Vector(0, 1, 0), thin = Vector(1, 0, 0) }),

	-- small: Tarkov pack items (their own model in the hand)
	tarcola     = C("TarCola", "models/tarkov_inventory/food/drink_can_tarcola.mdl", { set = "can", pool = "small", drink = true, kcn = 10 }),
	ratcola     = C("RatCola", "models/tarkov_inventory/food/drink_can_ratcola.mdl", { set = "can_rat", pool = "small", drink = true, kcn = 10 }),
	maxenergy   = C("Max Energy", "models/tarkov_inventory/food/drink_can_maxenergy.mdl", { set = "can_max", pool = "small", drink = true, kcn = 10 }),
	hotrod      = C("Hot Rod", "models/tarkov_inventory/food/hotrod.mdl", { set = "can_hotrod", pool = "small", drink = true, kcn = 10 }),
	sprats      = C("Can of sprats", "models/tarkov_inventory/food/food_sprats.mdl", { set = "flatcan", pool = "small" }),
	herring     = C("Can of herring", "models/tarkov_inventory/food/canned_herring.mdl", { set = "herring", pool = "small" }),
	condmilk    = C("Condensed milk", "models/tarkov_inventory/food/canned_condensed_milk.mdl", { set = "condmilk", pool = "small" }),
	croutons    = C("Rye croutons", "models/tarkov_inventory/food/snacks_emelya.mdl", { set = "bag", pool = "small", garbage = false }),
	crackers    = C("Army crackers", "models/tarkov_inventory/food/galettte_pack.mdl", { set = "crackers", pool = "small" }),
	alyonka     = C("Chocolate bar", "models/tarkov_inventory/food/alyonka.mdl", { set = "alyonka", pool = "small", garbage = false }),
	slickers    = C("Slickers bar", "models/tarkov_inventory/food/slickers.mdl", { set = "slickers", pool = "small", garbage = false }),
	noodles     = C("Instant noodles", "models/tarkov_inventory/food/food_ranton_loot.mdl", { set = "noodles", pool = "small", garbage = false }),
	waterration = C("Water ration", "models/tarkov_inventory/food/drink_waterration.mdl", { set = "waterration", pool = "small", drink = true, garbage = false }),

	-- big: Chudmorse's own models
	canned_burger = C("Canned burger", "models/jordfood/canned_burger.mdl", { set = "stew", pool = "big", swap = true }),
	water_bottle  = C("Bottle of water", "models/jorddrink/the_bottle_of_water.mdl", { set = "water", pool = "big", swap = true, drink = true }),
	milk_carton   = C("Milk", "models/foodnhouseholditems/milk.mdl", { set = "milk", pool = "big", swap = true, drink = true }),
	food_can      = C("Canned food", "models/jordfood/can.mdl", { set = "stew", pool = "big", swap = true }),
	juice         = C("Juice", "models/foodnhouseholditems/juice.mdl", { set = "juicebox", pool = "big", swap = true, drink = true, kcn = 10 }),
	cola_bottle   = C("Cola", "models/foodnhouseholditems/cola.mdl", { set = "bottle", pool = "big", swap = true, drink = true, kcn = 10 }),
	baguette      = C("Baguette", "models/foodnhouseholditems/bagette.mdl", { set = "baguette", pool = "big", garbage = false }),
	pringles      = C("Pringles", "models/jordfood/prongleclosedfilledgreen.mdl", { set = "bag", pool = "big", swap = true }),

	-- big: Tarkov pack items
	beefstew    = C("Beef stew", "models/tarkov_inventory/food/canned_beefstew_2.mdl", { set = "stew", pool = "big" }),
	peas        = C("Green peas", "models/tarkov_inventory/food/canned_peas.mdl", { set = "peas", pool = "big" }),
	mre         = C("MRE", "models/tarkov_inventory/food/mre.mdl", { set = "mre", pool = "big" }),
	sausage     = C("Sausage", "models/tarkov_inventory/food/food_sausage_loot.mdl", { set = "sausage", pool = "big", garbage = false }),
	applejuice  = C("Apple juice", "models/tarkov_inventory/food/juice.mdl", { set = "juicebox", pool = "big", drink = true, kcn = 10 }),
	vita        = C("Vita juice", "models/tarkov_inventory/food/juice_vita.mdl", { set = "juice_vita", pool = "big", drink = true, kcn = 10 }),
	milkpack    = C("Pack of milk", "models/tarkov_inventory/food/tetrapak_milk.mdl", { set = "milk", pool = "big", drink = true }),
	kvass       = C("Kvass", "models/tarkov_inventory/food/drink_kvas.mdl", { set = "bottle", pool = "big", drink = true, kcn = 10 }),
	water       = C("Water", "models/tarkov_inventory/food/water_bottle.mdl", { set = "water", pool = "big", drink = true }),
	-- not in a random pool: weapon_pluviska always is this one (tint/pulse: its old red throbbing look)
	pluviska    = C("Pluviska", "models/gibs/hgibs_spine.mdl", { set = "sausage", pool = "special", swap = true, garbage = false,
		satiety = 25, tint = { 0.5, 0, 0 }, pulse = true }),

	aquamari    = C("Aquamari water", "models/tarkov_inventory/food/filterbottle.mdl", { set = "aquamari", pool = "big", drink = true }),
}

-- the lists the random pick uses (sorted, so server and clients agree on the order)
ChudFood.Pools = { small = {}, big = {} }
for id, item in SortedPairs(ChudFood.Items) do
	item.id = id
	local pool = ChudFood.Pools[item.pool]
	if pool then pool[#pool + 1] = id end
	if not ChudFood.Sets[item.set] then ErrorNoHalt("[ChudFood] item " .. id .. " has no set " .. tostring(item.set) .. "\n") end
end

-- an item's bite count
function ChudFood.Bites(item)
	local set = ChudFood.Sets[item.set]
	if not set then return 1 end
	if set.once then return #set.once end
	if set.loops then return item.bites or set.bites or 4 end
	return 1
end
