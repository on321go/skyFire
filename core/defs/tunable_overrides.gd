class_name TunableOverrides
## The tuning panel's saved changes: a JSON file holding only the values that differ
## from the project's defaults ({"run_speed": 110.0, ...}), so a default changed in the
## project later still reaches a tester who never touched that number.
## Works on any Resource of exported numbers and switches: Tunables for the digging game,
## FlightDef for the launch toy. Values in, values out: no scene or autoload access.


## The numbers and switches the panel can edit, in declaration order:
## [{"name": String, "type": TYPE_FLOAT | TYPE_INT | TYPE_BOOL, "group": String}].
static func props(t: Resource) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var group := ""
	for p in t.get_property_list():
		var usage: int = p["usage"]
		if usage & PROPERTY_USAGE_GROUP:
			group = p["name"]
		elif usage & PROPERTY_USAGE_EDITOR and usage & PROPERTY_USAGE_SCRIPT_VARIABLE \
				and (p["type"] == TYPE_FLOAT or p["type"] == TYPE_INT or p["type"] == TYPE_BOOL):
			out.append({"name": p["name"], "type": p["type"], "group": group})
	return out


## The values of `t` that differ from `defaults`.
static func diff(t: Resource, defaults: Resource) -> Dictionary:
	var out := {}
	for p in props(t):
		var name: String = p["name"]
		if t.get(name) != defaults.get(name):
			out[name] = t.get(name)
	return out


## Sets the listed values on `t`. Names it does not know and values of the wrong kind are
## skipped (the file may come from an older build). Returns how many were applied.
static func apply(t: Resource, values: Dictionary) -> int:
	var applied := 0
	for p in props(t):
		var name: String = p["name"]
		if not values.has(name):
			continue
		var v: Variant = values[name]
		match p["type"]:
			TYPE_FLOAT:
				if v is float or v is int:
					t.set(name, float(v))
					applied += 1
			TYPE_INT:
				if v is float or v is int:                # JSON has no integers
					t.set(name, roundi(v))
					applied += 1
			TYPE_BOOL:
				if v is bool:
					t.set(name, v)
					applied += 1
	return applied


## Copies every editable value from `from` onto `t`.
static func copy(t: Resource, from: Resource) -> void:
	for p in props(t):
		t.set(p["name"], from.get(p["name"]))


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


## An empty set of changes removes the file.
static func write(path: String, values: Dictionary) -> Error:
	if values.is_empty():
		if FileAccess.file_exists(path):
			return DirAccess.remove_absolute(path)
		return OK
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(values, "  "))
	f.close()
	return OK
