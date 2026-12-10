extends Area3D

func apply_hit() -> void:
	for area in get_overlapping_areas():
		if area.owner and area.owner.has_method("do_damage"):
			print("ataquei o jogador")
			area.owner.do_damage()
