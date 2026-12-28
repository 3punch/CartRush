class_name Cart
extends RefCounted
## A shopping cart with a volume capacity (liters). Value is the sum of item prices.

var capacity := 48.0
var items: Array = []
var used := 0.0
var value := 0.0


func _init(cap: float = 48.0) -> void:
	capacity = cap


func fits(p: Dictionary) -> bool:
	return used + float(p.get("volume_l", 0.0)) <= capacity + 0.0001


func add(p: Dictionary) -> bool:
	if not fits(p):
		return false
	items.append(p)
	used += float(p.get("volume_l", 0.0))
	value += float(p.get("price", 0.0))
	return true


func drop_last() -> Dictionary:
	if items.is_empty():
		return {}
	var p: Dictionary = items.pop_back()
	used -= float(p.get("volume_l", 0.0))
	value -= float(p.get("price", 0.0))
	return p


func remaining() -> float:
	return maxf(0.0, capacity - used)


func count() -> int:
	return items.size()
