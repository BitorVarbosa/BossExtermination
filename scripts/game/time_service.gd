extends Node
## Trusted "today" for the daily dungeon (autoload TimeService, DECISIONS S6, ARCHITECTURE §8): the UTC date comes
## from the HTTP Date header of a HEAD request (several endpoints, 3 s each, one lookup in flight at a time), else from
## the system UTC clock with from_network = false (offline multiplier and offline visit id). Unity sent one GET to
## google.com with no busy state (port spec saving_menus §2.13, Q13). DD_AUTOMATED=1 skips the network.
##
## The endpoints are asked at the same time and the first parsable Date wins, so the menu's "Checking the date" state
## lasts at most [constant TIMEOUT_SECONDS] (UI_DESIGN 4.2) even when an endpoint is silently blocked: asked one after
## the other, three blocked endpoints would take 9 s. Any HTTP status counts as long as the response has a Date header
## (an error page still carries the server's clock). A cached response's Date is corrected by its Age header: a CDN
## can serve a page generated hours earlier.

## Emitted once per lookup started by [method fetch_today]: [param date] holds the UTC [code]year[/code],
## [code]month[/code], [code]day[/code], [code]hour[/code], [code]minute[/code] and [code]second[/code] (ints);
## [param from_network] is false for the system-clock fallback.
signal today_ready(date: Dictionary, from_network: bool)

## Proposed: the endpoints asked (all at once) for a parsable Date header (any HTTP status counts).
const ENDPOINTS: Array[String] = [
	"https://www.google.com",
	"https://www.cloudflare.com",
	"https://www.microsoft.com",
]
## Proposed: the timeout of each request, in seconds (ARCHITECTURE §8); with the requests in parallel it is also the
## longest a lookup takes.
const TIMEOUT_SECONDS := 3.0
## Proposed: the environment variable that disables the network lookup when it is "1" (tests and tools).
const AUTOMATION_ENV := "DD_AUTOMATED"
## Proposed: seconds in a UTC day (the daily changes at 00:00 UTC).
const DAY_SECONDS := 86400

const _MONTHS: Array[String] = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
const _DATE_KEYS: Array[String] = ["year", "month", "day", "hour", "minute", "second"]

## Proposed: the date of the last [signal today_ready] ({} before the first one), so the menu can show it at once.
var today: Dictionary = {}
## Proposed: whether [member today] came from the network.
var today_from_network: bool = false

var _busy: bool = false
# One HTTPRequest per endpoint (index = endpoint index), created on the first lookup.
var _requests: Array[HTTPRequest] = []
# Requests of the lookup in flight that have not answered yet.
var _waiting: int = 0
var _today_unix: int = -1
var _today_ticks: int = 0


## Starts resolving today's UTC date and emits [signal today_ready] when done. Ignored while a lookup is in flight
## (single flight: the pending result reaches every listener). Under DD_AUTOMATED=1 it emits the system date
## (deferred) without touching the network.
func fetch_today() -> void:
	if _busy:
		return
	_busy = true
	if OS.get_environment(AUTOMATION_ENV) == "1" or not is_inside_tree():
		_finish.call_deferred(system_today(), false)
		return
	_start_requests()


## Proposed: whether a lookup is in flight (the menu shows a busy Daily button meanwhile).
func is_busy() -> bool:
	return _busy


## Proposed: parses an IMF-fixdate Date header ("Thu, 22 Oct 2026 14:03:11 GMT", RFC 1123 / RFC 9110) into the
## [signal today_ready] date dictionary, or {} when [param header] is not a valid date. The weekday is optional and
## not checked; the zone must be GMT, UTC, Z or +0000 when present; a leap second reads as :59.
func parse_http_date(header: String) -> Dictionary:
	var text := header.strip_edges()
	var comma := text.find(",")
	if comma >= 0:
		text = text.substr(comma + 1).strip_edges()
	var parts := text.split(" ", false)
	if parts.size() == 5:
		if not ["GMT", "UTC", "Z", "+0000"].has(parts[4].to_upper()):
			return {}
	elif parts.size() != 4:
		return {}
	var month := _MONTHS.find(parts[1].to_lower()) + 1
	var clock := parts[3].split(":")
	if month == 0 or clock.size() != 3 or not _is_digits(parts[0], 1, 2) or not _is_digits(parts[2], 4, 4):
		return {}
	for piece: String in clock:
		if not _is_digits(piece, 2, 2):
			return {}
	var date := {
		"year": parts[2].to_int(),
		"month": month,
		"day": parts[0].to_int(),
		"hour": clock[0].to_int(),
		"minute": clock[1].to_int(),
		"second": mini(clock[2].to_int(), 59),
	}
	if date["year"] < 1970 or date["day"] < 1 or date["day"] > _days_in_month(date["year"], month) \
			or date["hour"] > 23 or date["minute"] > 59 or clock[2].to_int() > 60:
		return {}
	return date


## Proposed: the corrected server date of an HTTP response's [param headers] ([code]"Name: value"[/code] lines,
## names matched case-insensitively): the Date header plus the Age header's seconds when present; {} without a
## valid Date.
func date_from_headers(headers: PackedStringArray) -> Dictionary:
	var date := {}
	var age := 0
	for line: String in headers:
		var colon := line.find(":")
		if colon <= 0:
			continue
		var header_name := line.left(colon).strip_edges().to_lower()
		var value := line.substr(colon + 1).strip_edges()
		if header_name == "date":
			date = parse_http_date(value)
		elif header_name == "age" and value.is_valid_int() and value.to_int() > 0:
			age = mini(value.to_int(), DAY_SECONDS * 365)
	if date.is_empty() or age == 0:
		return date
	return _date_from_unix(Time.get_unix_time_from_datetime_dict(date) + age)


## Proposed: the system clock's UTC date and time (the offline fallback), with the six keys of
## [signal today_ready].
func system_today() -> Dictionary:
	return _date_from_unix(int(Time.get_unix_time_from_system()))


## Proposed: seconds until the next daily (00:00 UTC), from [method now_unix], for the menu's countdown; between 1
## and 86400.
func seconds_to_next_daily() -> int:
	return DAY_SECONDS - posmod(now_unix(), DAY_SECONDS)


## Proposed: the trusted current UTC time in unix seconds: the last [member today] (network or system) advanced by the
## time elapsed since it arrived (the system clock before the first lookup). A network time stays trusted while the
## game runs, even if the system clock is wrong or changed.
func now_unix() -> int:
	if _today_unix < 0:
		return int(Time.get_unix_time_from_system())
	return _today_unix + int((Time.get_ticks_msec() - _today_ticks) / 1000.0)


## Proposed: [method now_unix] as a [signal today_ready] date: after 00:00 UTC it already names the new day while
## [member today] still holds the date of the last lookup, so the menu can switch to the new daily (or look it up
## again) when the countdown ends.
func current_date() -> Dictionary:
	return _date_from_unix(now_unix())


## Sends the HEAD request of every endpoint at once; an endpoint that cannot even be asked counts as a failed answer
## (deferred, so [signal today_ready] never fires inside [method fetch_today]).
func _start_requests() -> void:
	_ensure_requests()
	_waiting = ENDPOINTS.size()
	for i: int in ENDPOINTS.size():
		var error := _requests[i].request(ENDPOINTS[i], PackedStringArray(), HTTPClient.METHOD_HEAD)
		if error != OK:
			push_warning("TimeService: %s could not be requested (%s)." % [ENDPOINTS[i], error_string(error)])
			_on_endpoint_answered.call_deferred(i, HTTPRequest.RESULT_CANT_CONNECT, PackedStringArray())


func _ensure_requests() -> void:
	while _requests.size() < ENDPOINTS.size():
		var index := _requests.size()
		var request := HTTPRequest.new()
		request.name = "DateRequest%d" % index
		request.timeout = TIMEOUT_SECONDS
		request.max_redirects = 4
		request.request_completed.connect(_on_request_completed.bind(index))
		add_child(request)
		_requests.append(request)


func _on_request_completed(result: int, _response_code: int, headers: PackedStringArray, _body: PackedByteArray,
		index: int) -> void:
	if not is_inside_tree():
		return
	_on_endpoint_answered(index, result, headers)


## One endpoint of the lookup in flight answered (or failed): the first valid Date ends the lookup and cancels the
## other requests; when every endpoint failed, the system clock is used. Answers outside a lookup are ignored.
func _on_endpoint_answered(_index: int, result: int, headers: PackedStringArray) -> void:
	if not _busy or _waiting <= 0:
		return
	_waiting -= 1
	if result == HTTPRequest.RESULT_SUCCESS:
		var date := date_from_headers(headers)
		if not date.is_empty():
			_waiting = 0
			for request: HTTPRequest in _requests:
				request.cancel_request()
			_finish(date, true)
			return
	if _waiting == 0:
		_finish(system_today(), false)


func _finish(date: Dictionary, from_network: bool) -> void:
	today = {}
	for key: String in _DATE_KEYS:
		today[key] = int(date.get(key, 0))
	today_from_network = from_network
	_today_unix = Time.get_unix_time_from_datetime_dict(today)
	_today_ticks = Time.get_ticks_msec()
	_busy = false
	today_ready.emit(today.duplicate(), from_network)


func _date_from_unix(unix: int) -> Dictionary:
	var full := Time.get_datetime_dict_from_unix_time(unix)
	var date := {}
	for key: String in _DATE_KEYS:
		date[key] = int(full.get(key, 0))
	return date


func _days_in_month(year: int, month: int) -> int:
	if month == 2:
		var leap := (year % 4 == 0 and year % 100 != 0) or year % 400 == 0
		return 29 if leap else 28
	return 30 if [4, 6, 9, 11].has(month) else 31


func _is_digits(text: String, min_length: int, max_length: int) -> bool:
	if text.length() < min_length or text.length() > max_length:
		return false
	for i: int in text.length():
		var code := text.unicode_at(i)
		if code < 0x30 or code > 0x39:
			return false
	return true
