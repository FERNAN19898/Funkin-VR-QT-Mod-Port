extends Character

func set_up_anim_info():
	anim_player_list = [$AnimationPlayer]
	
	anim_dicts = {
		"Idle": ["Idle"],
		Conductor.Directions.LEFT: ["Left"],
		Conductor.Directions.DOWN: ["Down"],
		Conductor.Directions.UP: ["Up"],
		Conductor.Directions.RIGHT: ["Right"]
	}

func _sync_anim_players(anim):
	var cur_anim_dict = anim_dicts[anim]
	anim_player_list[0].play(cur_anim_dict[0], 0.08)
