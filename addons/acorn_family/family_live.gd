## A paired tablet listens for an empty "refresh" broadcast. Treat it as
## untrusted. Only the authenticated API can supply or change a limit.
extends RefCounted

const HEARTBEAT := 24000
const RETRY := 30000
const TIMEOUT := 15000

var url := ""
var topic := ""
var peer: WebSocketPeer
var joined := false
var _start_at := 0
var _deadline := 0
var _beat_at := 0
var _ref := 0
var _refresh_due := -1
var _refresh_after := 0
var _reconnecting := false


func configure(endpoint: String, channel: String) -> void:
	var next_topic := "realtime:acorn:limits:" + channel
	if url == endpoint and topic == next_topic:
		return
	clear()
	if endpoint.is_empty() or channel.length() != 36:
		return
	for c in channel:
		if not "0123456789abcdef-".contains(c):
			return
	url = endpoint
	topic = next_topic


func clear() -> void:
	suspend()
	url = ""
	topic = ""
	_refresh_due = -1
	_refresh_after = 0
	_reconnecting = false


func suspend() -> void:
	if peer != null:
		peer.close()
	peer = null
	joined = false
	_start_at = 0


func _retry(now: int) -> void:
	suspend()
	_start_at = now + RETRY
	_reconnecting = true


func _send(room: String, event: String, payload: Dictionary, now: int) -> void:
	_ref += 1
	_deadline = now + TIMEOUT
	_beat_at = now + HEARTBEAT
	var msg := {"topic": room, "event": event, "payload": payload, "ref": str(_ref)}
	if peer.send_text(JSON.stringify(msg)) != OK:
		_retry(now)


func receive(message: Dictionary, now: int) -> void:
	var room = message.get("topic")
	var event = message.get("event")
	var payload = message.get("payload")
	if not payload is Dictionary:
		return
	if room == topic and event in ["phx_close", "phx_error"]:
		_retry(now)
	elif event == "phx_reply" and message.get("ref") == str(_ref) and room == ("phoenix" if joined else topic):
		if payload.get("status") != "ok":
			_retry(now)
			return
		_deadline = 0
		if not joined and _reconnecting:
			_refresh_due = now
		_reconnecting = false
		joined = true
	elif joined and room == topic and event == "broadcast" and payload.get("event") == "refresh":
		# A burst (daily limit + bedtime) only needs one read.
		if _refresh_due < 0:
			_refresh_due = maxi(now + 300, _refresh_after)


func take_refresh(now: int) -> bool:
	if _refresh_due < 0 or now < _refresh_due:
		return false
	_refresh_due = -1
	_refresh_after = now + 5000
	return true


func poll(now: int) -> void:
	if url.is_empty() or now < _start_at:
		return
	if peer == null:
		peer = WebSocketPeer.new()
		_deadline = now + TIMEOUT
		_beat_at = 0
		if peer.connect_to_url(url) != OK:
			_retry(now)
		return
	peer.poll()
	var state := peer.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED or (_deadline > 0 and now >= _deadline):
		_retry(now)
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	if _beat_at == 0:
		_send(topic, "phx_join", {"config": {"broadcast": {"self": false}, "private": false}}, now)
	elif joined and now >= _beat_at:
		_send("phoenix", "heartbeat", {}, now)
	for i in 16:
		if peer == null or peer.get_available_packet_count() == 0:
			break
		var packet := peer.get_packet()
		if packet.size() > 4096:
			continue
		var json := JSON.new()
		if json.parse(packet.get_string_from_utf8()) == OK and json.data is Dictionary:
			receive(json.data, now)
