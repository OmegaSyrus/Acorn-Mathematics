## Deterministic store for automated or local UI checks. Excluded from all exports.
extends RefCounted

signal store_updated(status: String, price: String)
var entitled := false
var pending := false
var online := true
var purchases := 0
var restores := 0
var last_price := ""
var price := "$4.99"


func owns() -> bool:
	return entitled


func refresh() -> void:
	restores += 1
	if not online:
		store_updated.emit("offline", "")
	elif entitled:
		store_updated.emit("owned", "")
	elif pending:
		store_updated.emit("pending", "")
	else:
		store_updated.emit("available", price)


func purchase(displayed_price: String) -> void:
	purchases += 1
	last_price = displayed_price
	store_updated.emit("checkout", "")


func complete() -> void:
	pending = false
	entitled = true
	store_updated.emit("owned", "")
