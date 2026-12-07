extends RefCounted
## Exploration is stored against absolute Basin map coordinates. A single
## checkpoint can move between the 40 and 160 square mile maps without
## scaling or relocating any previously explored land.

const CELL := 128.0
const SIDE := 256
const BYTE_COUNT := SIDE*SIDE/8
const OFFSET := Vector2i(128,128)
const UNKNOWN := 1.0 # No terrain silhouettes through untouched fog.
const PARTIAL := .57
const FOG_INK := Color("#19212e")
const WALK_REVEAL := 274.0
const SETTLEMENT_REVEAL := 344.0
const SECURED_REVEAL := 846.0

var _explored := PackedByteArray()
var _image: Image
var _texture: ImageTexture
var _dirty := false
var _last_cell := Vector2i(-1,-1)
var _friendly: Array[Vector2] = []

func _init() -> void:
	_explored.resize(BYTE_COUNT)

func restore(record: Variant) -> void:
	_explored = record.duplicate() if record is PackedByteArray and record.size()==BYTE_COUNT else PackedByteArray()
	_explored.resize(BYTE_COUNT)
	_last_cell = Vector2i(-1,-1)
	_rebuild_image()

func checkpoint() -> PackedByteArray:
	return _explored.duplicate()

func seed_known_places(places: Array[Vector2]) -> void:
	if places==_friendly:
		return
	_friendly = places.duplicate()
	_rebuild_image()

func is_explored(at: Vector2) -> bool:
	if not at.is_finite():
		return false
	var cell := _cell(at)
	return _valid(cell) and _known(cell)

func note_position(at: Vector2) -> bool:
	if not at.is_finite():
		return false
	var center := _cell(at)
	if not _valid(center) or center==_last_cell:
		return false
	_last_cell = center
	return _reveal(center,WALK_REVEAL)

func reveal_survey(at: Vector2) -> bool:
	return _reveal(_cell(at),SECURED_REVEAL) if at.is_finite() else false

func _reveal(center: Vector2i,radius: float) -> bool:
	if not _valid(center):
		return false
	# Snap to cell centers. Repeat activations and old saves are idempotent.
	var changed := false
	var steps := floori(radius/CELL)
	for y in range(-steps,steps+1):
		for x in range(-steps,steps+1):
			var offset := Vector2i(x,y)
			var cell := center+offset
			if not _valid(cell) or Vector2(offset).length_squared()*CELL*CELL>radius*radius:
				continue
			var index := _index(cell)
			var mask := 1<<(index%8)
			if _explored[index>>3]&mask:
				continue
			_explored[index>>3] |= mask
			if _image!=null:
				_ink(cell,0.0)
			changed = true
	_dirty = _dirty or changed
	return changed

func overlay() -> ImageTexture:
	if _image==null:
		_rebuild_image()
	if _texture==null:
		_texture = ImageTexture.create_from_image(_image)
	elif _dirty:
		_texture.update(_image)
	_dirty = false
	return _texture

func texture_region(bounds: Rect2) -> Rect2:
	return Rect2(Vector2(OFFSET.x+bounds.position.x/CELL,OFFSET.y-bounds.end.y/CELL),bounds.size/CELL)

func _rebuild_image() -> void:
	_image = Image.create_empty(SIDE,SIDE,false,Image.FORMAT_RGBA8)
	_image.fill(Color(FOG_INK,UNKNOWN))
	for town: Vector2 in _friendly:
		var center := _cell(town)
		for y in range(-3,4):
			for x in range(-3,4):
				var cell := center+Vector2i(x,y)
				if not _valid(cell):
					continue
				var distance := (Vector2(cell-OFFSET)*CELL+Vector2.ONE*CELL*.5).distance_to(town)
				if distance>SETTLEMENT_REVEAL:
					continue
				var depth := lerpf(PARTIAL,UNKNOWN,smoothstep(100.0,SETTLEMENT_REVEAL,distance))
				_ink(cell,minf(depth,_image.get_pixel(cell.x,SIDE-1-cell.y).a))
	for i in _explored.size():
		var bits := int(_explored[i])
		if bits==0:
			continue
		for bit in 8:
			if bits&(1<<bit):
				var index := i*8+bit
				_ink(Vector2i(index%SIDE,index>>8),0.0)
	_dirty = true

func _ink(cell: Vector2i, alpha: float) -> void:
	_image.set_pixel(cell.x,SIDE-1-cell.y,Color(FOG_INK,alpha))

func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at/CELL).floor())+OFFSET

func _valid(cell: Vector2i) -> bool:
	return cell.x>=0 and cell.x<SIDE and cell.y>=0 and cell.y<SIDE

func _index(cell: Vector2i) -> int:
	return cell.y*SIDE+cell.x

func _known(cell: Vector2i) -> bool:
	var index := _index(cell)
	return bool(_explored[index>>3]&(1<<(index%8)))
