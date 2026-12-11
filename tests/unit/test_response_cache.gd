extends GutTest
## ResponseCache: one bounded JSON file of Claude's answers, keyed by SHA-256 digests.

const PATH := "user://test_response_cache/responses.json"


func _key(n: int) -> String:
	return str(n).sha256_text()


func _clean() -> void:
	for p in [PATH, PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func before_each() -> void:
	_clean()


func after_all() -> void:
	_clean()
	DirAccess.remove_absolute(PATH.get_base_dir())


func _write_file(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _read_file() -> Variant:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return null
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK:
		return null
	return j.data


func test_miss_then_hit():
	var c := ResponseCache.new(PATH)
	assert_null(c.get_entry(_key(1)))
	c.put(_key(1), {"text": "ciao"})
	assert_eq(c.get_entry(_key(1)), {"text": "ciao"})
	assert_eq(c.size(), 1)


func test_get_and_put_are_deep_copies():
	var c := ResponseCache.new(PATH)
	var data := {"files": [{"path": "res://a.gd"}]}
	c.put(_key(1), data)
	data.files[0].path = "changed"
	var got: Dictionary = c.get_entry(_key(1))
	assert_eq(got.files[0].path, "res://a.gd")
	got.files[0].path = "mutated"
	assert_eq(c.get_entry(_key(1)).files[0].path, "res://a.gd")


func test_persists_across_instances_and_stores_only_key_data_use():
	var c := ResponseCache.new(PATH)
	c.put(_key(1), {"text": "uno"})
	c.put(_key(2), {"text": "due"})
	var d := ResponseCache.new(PATH)
	assert_eq(d.size(), 2)
	assert_eq(d.get_entry(_key(2)), {"text": "due"})
	var raw: Variant = _read_file()
	assert_true(raw is Dictionary)
	for e in raw.entries:
		assert_eq(e.keys().size(), 3)
		assert_true(e.has("key") and e.has("data") and e.has("use"))
		assert_eq(str(e.key).length(), 64)


func test_missing_file_is_empty_and_nothing_written_until_put():
	var c := ResponseCache.new(PATH)
	assert_eq(c.size(), 0)
	assert_null(c.get_entry(_key(1)))
	c.flush()
	assert_false(FileAccess.file_exists(PATH))


func test_corrupt_or_wrong_shape_file_is_empty_and_replaced():
	for text in ["{not json", "[]", "42", '{"version": 1, "entries": "x"}', '{"version": 99, "entries": []}',
			'{"version": 1, "entries": [1, {"key": "short", "data": {}, "use": 1}, {"key": "%s", "data": [], "use": 1}]}' % _key(1)]:
		_write_file(text)
		var c := ResponseCache.new(PATH)
		assert_eq(c.size(), 0, text)
		c.put(_key(5), {"text": "nuovo"})
		assert_eq(ResponseCache.new(PATH).get_entry(_key(5)), {"text": "nuovo"}, text)
	assert_false(FileAccess.file_exists(PATH + ".tmp"))


func test_valid_entries_survive_next_to_bad_ones():
	_write_file(JSON.stringify({"version": 1, "counter": 3, "entries": [
		{"key": _key(1), "data": {"text": "ok"}, "use": 2}, {"key": 7, "data": {}, "use": 1}]}))
	var c := ResponseCache.new(PATH)
	assert_eq(c.size(), 1)
	assert_eq(c.get_entry(_key(1)), {"text": "ok"})


func test_clear_empties_memory_and_file():
	var c := ResponseCache.new(PATH)
	c.put(_key(1), {"text": "x"})
	c.clear()
	assert_eq(c.size(), 0)
	assert_eq(ResponseCache.new(PATH).size(), 0)


func test_erase_removes_and_persists():
	var c := ResponseCache.new(PATH)
	c.put(_key(1), {"text": "x"})
	c.put(_key(2), {"text": "y"})
	c.erase(_key(1))
	assert_null(c.get_entry(_key(1)))
	var d := ResponseCache.new(PATH)
	assert_null(d.get_entry(_key(1)))
	assert_eq(d.size(), 1)


func test_lru_eviction_by_count_keeps_recently_used():
	var c := ResponseCache.new(PATH, 3)
	c.put(_key(1), {"n": "1"})
	c.put(_key(2), {"n": "2"})
	c.put(_key(3), {"n": "3"})
	c.get_entry(_key(1))  # 1 is now more recent than 2
	c.put(_key(4), {"n": "4"})
	assert_eq(c.size(), 3)
	assert_null(c.get_entry(_key(2)))
	assert_not_null(c.get_entry(_key(1)))
	assert_not_null(c.get_entry(_key(4)))


func test_default_limits():
	assert_eq(ResponseCache.MAX_ENTRIES, 400)
	assert_eq(ResponseCache.MAX_BYTES, 4_000_000)
	var c := ResponseCache.new(PATH)
	for i in 405:
		c.put(_key(i), {"n": i})
	assert_eq(c.size(), 400)
	assert_null(c.get_entry(_key(0)))
	assert_not_null(c.get_entry(_key(404)))


func test_lru_eviction_by_bytes():
	var big := "x".repeat(10_000)
	var c := ResponseCache.new(PATH, 400, 35_000)
	for i in 5:
		c.put(_key(i), {"text": big})
	assert_lt(c.size(), 5)
	assert_gt(c.size(), 1)
	assert_null(c.get_entry(_key(0)))
	assert_not_null(c.get_entry(_key(4)))
	assert_lte(FileAccess.get_file_as_string(PATH).to_utf8_buffer().size(), 35_000)


func test_refreshed_use_survives_via_flush_and_drives_eviction():
	var c := ResponseCache.new(PATH, 2)
	c.put(_key(1), {"n": "1"})
	c.put(_key(2), {"n": "2"})
	c.get_entry(_key(1))
	c.flush()
	var d := ResponseCache.new(PATH, 2)
	d.put(_key(3), {"n": "3"})
	assert_null(d.get_entry(_key(2)))
	assert_not_null(d.get_entry(_key(1)))


func test_hit_does_not_write_the_file():
	var c := ResponseCache.new(PATH)
	c.put(_key(1), {"n": "1"})
	DirAccess.remove_absolute(PATH)
	c.get_entry(_key(1))
	assert_false(FileAccess.file_exists(PATH))


func test_oversized_entry_is_not_stored():
	var c := ResponseCache.new(PATH)
	c.put(_key(1), {"text": "x".repeat(ResponseCache.MAX_ENTRY_BYTES + 1)})
	assert_eq(c.size(), 0)
	assert_null(c.get_entry(_key(1)))


func test_unwritable_file_is_silent_and_memory_still_works():
	# A directory where the temp file should go: the write cannot happen.
	DirAccess.make_dir_recursive_absolute(PATH + ".tmp")
	var c := ResponseCache.new(PATH)
	c.put(_key(1), {"n": "1"})
	assert_eq(c.get_entry(_key(1)), {"n": "1"})
	c.flush()
	assert_false(FileAccess.file_exists(PATH))
	DirAccess.remove_absolute(PATH + ".tmp")
	c.clear()
	assert_eq(c.size(), 0)
