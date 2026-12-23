class_name Gate
extends RefCounted

const OPEN_RADIUS := 4.0


static func should_open(allies_dist: Array, enemies_dist: Array) -> bool:
	for ed in enemies_dist:
		if float(ed) <= OPEN_RADIUS:
			return false
	for ad in allies_dist:
		if float(ad) <= OPEN_RADIUS:
			return true
	return false
