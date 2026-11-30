extends TestCase
## TimeService (DECISIONS S6; saving_menus spec §3.4, §8.2 item 14): the RFC 1123 Date header parser, the Age
## correction of cached responses, case-insensitive header names, the system-clock fallback, the countdown to the
## next daily, the parallel endpoints (the first valid Date wins; every failure falls back) and the single-flight
## lookup (under DD_AUTOMATED=1 it never touches the network).

const TimeServiceScript := preload("res://scripts/game/time_service.gd")


func test_valid_dates_parse() -> void:
	assert_eq(TimeService.parse_http_date("Thu, 22 Oct 2026 23:59:59 GMT"),
			{"year": 2026, "month": 10, "day": 22, "hour": 23, "minute": 59, "second": 59})
	assert_eq(TimeService.parse_http_date("Sun, 06 Nov 1994 08:49:37 GMT"),
			{"year": 1994, "month": 11, "day": 6, "hour": 8, "minute": 49, "second": 37})
	assert_eq(TimeService.parse_http_date("  fri, 1 jan 2027 00:00:00 utc "),
			{"year": 2027, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}, "lenient case and spacing")
	assert_eq(TimeService.parse_http_date("29 Feb 2028 12:00:00 GMT")["day"], 29, "no weekday, leap day")
	assert_eq(TimeService.parse_http_date("Wed, 31 Dec 2025 23:59:60 GMT")["second"], 59, "a leap second")
	assert_eq(TimeService.parse_http_date("Wed, 31 Dec 2025 10:00:00")["hour"], 10, "a missing zone reads as GMT")


func test_invalid_dates_are_rejected() -> void:
	for header: String in ["", "garbage", "Thu, 22 Oct 2026", "Thu, 32 Oct 2026 10:00:00 GMT",
			"Thu, 29 Feb 2026 10:00:00 GMT", "Thu, 22 Okt 2026 10:00:00 GMT", "Thu, 22 Oct 26 10:00:00 GMT",
			"Thu, 22 Oct 2026 24:00:00 GMT", "Thu, 22 Oct 2026 10:60:00 GMT", "Thu, 22 Oct 2026 10:00 GMT",
			"Thu, 22 Oct 2026 10:00:00 PST", "Thu, 22 October 2026 10:00:00 GMT", "Thu, 0 Oct 2026 10:00:00 GMT",
			"Thu, 22 Oct 1969 10:00:00 GMT", "Thu, 22 Oct 2026 1a:00:00 GMT", "Thu, -1 Oct 2026 10:00:00 GMT",
			"Thu, 22 Oct 2026 10:00:00 GMT extra"]:
		assert_eq(TimeService.parse_http_date(header), {}, "'%s'" % header)


func test_headers_are_matched_case_insensitively_and_aged() -> void:
	var fresh := PackedStringArray(["Content-Type: text/html", "date: Fri, 23 Oct 2026 06:04:16 GMT"])
	assert_eq(TimeService.date_from_headers(fresh),
			{"year": 2026, "month": 10, "day": 23, "hour": 6, "minute": 4, "second": 16})
	var cached := PackedStringArray(["DATE: Thu, 22 Oct 2026 09:51:47 GMT", "Age: 72749"])
	assert_eq(TimeService.date_from_headers(cached),
			{"year": 2026, "month": 10, "day": 23, "hour": 6, "minute": 4, "second": 16},
			"a CDN's cached Date plus its Age is the real time")
	var bad_age := PackedStringArray(["Date: Thu, 22 Oct 2026 09:51:47 GMT", "Age: soon"])
	assert_eq(TimeService.date_from_headers(bad_age)["hour"], 9)
	assert_eq(TimeService.date_from_headers(PackedStringArray(["Server: x", "Age: 5"])), {})
	assert_eq(TimeService.date_from_headers(PackedStringArray()), {})


func test_the_system_fallback_has_the_six_keys() -> void:
	var today := TimeService.system_today()
	assert_eq(today.keys(), ["year", "month", "day", "hour", "minute", "second"])
	var now := Time.get_datetime_dict_from_system(true)
	assert_eq(today["year"], now["year"])
	assert_true(DailySeed.from_dict(today) >= 20260101)


func test_the_countdown_stays_within_a_day() -> void:
	var seconds := TimeService.seconds_to_next_daily()
	assert_true(seconds >= 1 and seconds <= TimeService.DAY_SECONDS, "%d" % seconds)


func test_the_trusted_clock_runs_from_the_last_lookup() -> void:
	var service: Node = TimeServiceScript.new()
	tree.root.add_child(service)
	assert_true(absi(int(service.call("now_unix")) - int(Time.get_unix_time_from_system())) <= 2,
			"before any lookup: the system clock")
	# A network date that differs from the system clock: one second before midnight UTC.
	service.set("_busy", true)
	service.call("_finish", {"year": 2030, "month": 6, "day": 14, "hour": 23, "minute": 59, "second": 59}, true)
	assert_eq(service.call("current_date")["day"], 14)
	var countdown: int = service.call("seconds_to_next_daily")
	assert_true(countdown == 1 or countdown == TimeService.DAY_SECONDS, "one second left (%d)" % countdown)
	# The clock runs on real time: wait for the new day itself (at most 3 s), not a fixed game-time wait, which ended
	# before a real second had passed on a slow computer (docs/status/test_gate.md).
	var rolled := await wait_until(func() -> bool: return int(service.call("current_date")["day"]) == 15, 3.0)
	assert_true(rolled, "the day rolls over within 3 s of real time")
	var after: Dictionary = service.call("current_date")
	assert_eq([after["year"], after["month"], after["day"]], [2030, 6, 15], "the new day without a new lookup")
	assert_eq(service.get("today")["day"], 14, "today still names the last lookup")
	service.queue_free()


func test_the_first_valid_date_wins_and_every_failure_falls_back() -> void:
	# UI_DESIGN 4.2: the "Checking" state lasts at most 3 s, so the endpoints are asked at the same time.
	var service: Node = TimeServiceScript.new()
	tree.root.add_child(service)
	var results: Array[Dictionary] = []
	service.connect(&"today_ready", func(date: Dictionary, from_network: bool) -> void:
			results.append({"date": date, "from_network": from_network}))
	service.set("_busy", true)
	service.set("_waiting", TimeServiceScript.ENDPOINTS.size())
	service.call("_on_endpoint_answered", 0, HTTPRequest.RESULT_CANT_RESOLVE, PackedStringArray())
	assert_true(results.is_empty(), "one endpoint failing is not the end of the lookup")
	service.call("_on_endpoint_answered", 2, HTTPRequest.RESULT_SUCCESS,
			PackedStringArray(["Date: Fri, 23 Oct 2026 06:04:16 GMT"]))
	assert_eq(results.size(), 1, "the first valid Date ends the lookup")
	if results.size() == 1:
		assert_true(results[0]["from_network"])
		assert_eq(results[0]["date"]["day"], 23)
	assert_false(service.call("is_busy"))
	service.call("_on_endpoint_answered", 1, HTTPRequest.RESULT_SUCCESS,
			PackedStringArray(["Date: Sat, 24 Oct 2026 06:04:16 GMT"]))
	assert_eq(results.size(), 1, "a late answer is ignored")
	service.set("_busy", true)
	service.set("_waiting", TimeServiceScript.ENDPOINTS.size())
	service.call("_on_endpoint_answered", 1, HTTPRequest.RESULT_SUCCESS, PackedStringArray(["Server: x"]))
	service.call("_on_endpoint_answered", 0, HTTPRequest.RESULT_TIMEOUT, PackedStringArray())
	assert_eq(results.size(), 1, "still waiting for the last endpoint")
	service.call("_on_endpoint_answered", 2, HTTPRequest.RESULT_CONNECTION_ERROR, PackedStringArray())
	assert_eq(results.size(), 2, "every endpoint failed: the system clock answers")
	if results.size() == 2:
		assert_false(results[1]["from_network"])
		assert_eq(results[1]["date"].keys(), ["year", "month", "day", "hour", "minute", "second"])
	service.queue_free()


func test_fetch_is_single_flight_and_offline_under_automation() -> void:
	if OS.get_environment(TimeService.AUTOMATION_ENV) != "1" or TimeService.is_busy():
		return
	var results: Array[Dictionary] = []
	var listener := func(date: Dictionary, from_network: bool) -> void:
		results.append({"date": date, "from_network": from_network})
	TimeService.today_ready.connect(listener)
	TimeService.fetch_today()
	assert_true(TimeService.is_busy())
	TimeService.fetch_today()
	await wait_frames(3)
	TimeService.today_ready.disconnect(listener)
	assert_eq(results.size(), 1, "one lookup, one signal")
	assert_false(TimeService.is_busy())
	if results.size() == 1:
		assert_false(results[0]["from_network"])
		assert_eq(results[0]["date"].keys(), ["year", "month", "day", "hour", "minute", "second"])
		assert_eq(TimeService.today, results[0]["date"])
		assert_false(TimeService.today_from_network)
