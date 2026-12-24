class_name VectorTile
extends RefCounted
## Reads a Mapbox Vector Tile, the format OpenFreeMap serves. Only the layers
## asked for are decoded. See https://github.com/mapbox/vector-tile-spec

enum Shape { UNKNOWN, POINT, LINE, POLYGON }

## Layer name -> { "extent": int, "features": Array of
## { "shape": Shape, "props": Dictionary, "parts": Array[PackedVector2Array] } }.
## Points are in tile units with y pointing down. Polygon parts are rings, and
## outer rings come before the holes they contain.
var layers := {}


## With a budget, the work is spread over frames, so call it with await.
static func decode(bytes: PackedByteArray, wanted: PackedStringArray, budget: FrameBudget = null) -> VectorTile:
	var tile := VectorTile.new()
	var reader := _Reader.new(bytes, 0, bytes.size())
	while not reader.done():
		var key := reader.varint()
		if key == (3 << 3 | 2):
			var layer: Dictionary = await _read_layer(reader.message(), wanted, budget)
			if not layer.is_empty():
				tile.layers[layer.name] = layer
		else:
			reader.skip(key & 7)
	return tile


## True when a ring is an outer ring rather than a hole (clockwise with y down).
static func is_outer_ring(ring: PackedVector2Array) -> bool:
	var twice_area := 0.0
	for i in ring.size():
		var a := ring[i - 1]
		var b := ring[i]
		twice_area += a.x * b.y - b.x * a.y
	return twice_area > 0.0


static func _read_layer(reader: _Reader, wanted: PackedStringArray, budget: FrameBudget) -> Dictionary:
	var name := ""
	var extent := 4096
	var keys := PackedStringArray()
	var values := []
	var raw_features: Array[_Reader] = []
	while not reader.done():
		var key := reader.varint()
		match key:
			(1 << 3 | 2):
				name = reader.text()
				if not wanted.has(name):
					return {}
			(2 << 3 | 2):
				raw_features.append(reader.message())
				if budget and raw_features.size() % 128 == 0:
					await budget.check()
			(3 << 3 | 2):
				keys.append(reader.text())
			(4 << 3 | 2):
				values.append(_read_value(reader.message()))
			(5 << 3 | 0):
				extent = reader.varint()
			_:
				reader.skip(key & 7)
	if not wanted.has(name):
		return {}
	var features := []
	for raw in raw_features:
		features.append(await _read_feature(raw, keys, values, budget))
		if budget:
			await budget.check()
	return { "name": name, "extent": extent, "features": features }


static func _read_feature(reader: _Reader, keys: PackedStringArray, values: Array, budget: FrameBudget) -> Dictionary:
	var props := {}
	var shape := Shape.UNKNOWN
	var commands := PackedInt64Array()
	while not reader.done():
		var key := reader.varint()
		match key:
			(2 << 3 | 2):
				var tags := reader.packed()
				for i in range(0, tags.size() - 1, 2):
					props[keys[tags[i]]] = values[tags[i + 1]]
			(3 << 3 | 0):
				shape = reader.varint() as Shape
			(4 << 3 | 2):
				# All the houses of a town can be a single feature.
				var inner := reader.message()
				while not inner.done():
					commands.append(inner.varint())
					if budget and commands.size() % 512 == 0:
						await budget.check()
			_:
				reader.skip(key & 7)
	return { "shape": shape, "props": props, "parts": await _read_geometry(commands, budget) }


static func _read_geometry(commands: PackedInt64Array, budget: FrameBudget) -> Array[PackedVector2Array]:
	var parts: Array[PackedVector2Array] = []
	var part := PackedVector2Array()
	var x := 0
	var y := 0
	var i := 0
	while i < commands.size():
		var command := commands[i] & 7
		var count := commands[i] >> 3
		i += 1
		if command == 1 or command == 2: # move to, line to
			for n in count:
				x += _unzigzag(commands[i])
				y += _unzigzag(commands[i + 1])
				i += 2
				if command == 1 and not part.is_empty():
					parts.append(part)
					part = PackedVector2Array()
				part.append(Vector2(x, y))
		# Command 7 closes a ring, which needs nothing here.
		if budget and command == 1:
			await budget.check()
	if not part.is_empty():
		parts.append(part)
	return parts


static func _read_value(reader: _Reader) -> Variant:
	var result: Variant = null
	while not reader.done():
		var key := reader.varint()
		match key:
			(1 << 3 | 2):
				result = reader.text()
			(2 << 3 | 5):
				result = reader.fixed32_float()
			(3 << 3 | 1):
				result = reader.fixed64_double()
			(4 << 3 | 0), (5 << 3 | 0):
				result = reader.varint()
			(6 << 3 | 0):
				result = _unzigzag(reader.varint())
			(7 << 3 | 0):
				result = reader.varint() != 0
			_:
				reader.skip(key & 7)
	return result


static func _unzigzag(n: int) -> int:
	return (n >> 1) ^ -(n & 1)


## Walks protobuf fields in a slice of bytes without copying them.
class _Reader:
	var bytes: PackedByteArray
	var pos: int
	var end: int

	func _init(data: PackedByteArray, from: int, to: int) -> void:
		bytes = data
		pos = from
		end = to

	func done() -> bool:
		return pos >= end

	func varint() -> int:
		var result := 0
		var shift := 0
		while true:
			var byte := bytes[pos]
			pos += 1
			result |= (byte & 0x7f) << shift
			if byte < 0x80:
				return result
			shift += 7
		return result

	func message() -> _Reader:
		var length := varint()
		var inner := _Reader.new(bytes, pos, pos + length)
		pos += length
		return inner

	func text() -> String:
		var length := varint()
		var result := bytes.slice(pos, pos + length).get_string_from_utf8()
		pos += length
		return result

	func packed() -> PackedInt64Array:
		var inner := message()
		var result := PackedInt64Array()
		while not inner.done():
			result.append(inner.varint())
		return result

	func fixed32_float() -> float:
		pos += 4
		return bytes.decode_float(pos - 4)

	func fixed64_double() -> float:
		pos += 8
		return bytes.decode_double(pos - 8)

	func skip(wire_type: int) -> void:
		match wire_type:
			0:
				varint()
			1:
				pos += 8
			2:
				pos += varint()
			5:
				pos += 4
			_:
				push_error("Unknown protobuf wire type %d" % wire_type)
				pos = end
