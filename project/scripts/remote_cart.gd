class_name RemoteCart
extends Node
## Holds the rival's cart stats in LAN mode (fed by host broadcasts) and exposes
## the same cart_changed(cart) interface the HUD uses for the bot.

signal cart_changed(cart: Cart)

var cart: Cart


func _ready() -> void:
	cart = Cart.new(Game.cart_capacity)


func set_stats(value: float, used: float, count: int) -> void:
	cart.value = value
	cart.used = used
	cart.capacity = Game.cart_capacity
	cart.items.resize(count)
	cart_changed.emit(cart)
