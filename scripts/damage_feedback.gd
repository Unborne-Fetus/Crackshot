extends Control
## Player wounds, not outgoing hit markers; a short peripheral flash and up
## to four independently fading bearings. Low health keeps a restrained rim.
const HIT_TIME := 0.53
const LIMIT := 4
const LOW_HP := 35.0
var life := 100.0
var pulse := 0.0
var bearings: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	set_process(false)

func set_life(value: float) -> void:
	life = value
	queue_redraw()

func impact(amount: float, bearing: Vector2) -> void:
	if amount<=0.0:
		return
	pulse = maxf(pulse,clampf(0.52+amount*.023,.52,1.0))
	if bearing.length_squared()>0.04:
		var direction := bearing.normalized()
		for hit: Dictionary in bearings:
			if (hit.dir as Vector2).dot(direction)>0.87:
				hit.remaining = HIT_TIME
				hit.dir = direction
				set_process(true)
				queue_redraw()
				return
		if bearings.size()>=LIMIT:
			bearings.pop_front()
		bearings.append({"dir":direction,"remaining":HIT_TIME})
	queue_redraw()
	set_process(true)

func clear_impacts() -> void:
	bearings.clear()
	pulse = 0.0
	queue_redraw()
	set_process(false)

func _process(delta: float) -> void:
	tick(delta)

func tick(delta: float) -> void:
	pulse = maxf(0.0,pulse-delta*2.08)
	for i in range(bearings.size()-1,-1,-1):
		bearings[i].remaining -= delta
		if bearings[i].remaining<=0.0:
			bearings.remove_at(i)
	queue_redraw()
	if is_inside_tree() and is_zero_approx(pulse) and bearings.is_empty():
		set_process(false)

func _draw() -> void:
	var threat := smoothstep(LOW_HP,0.0,life)*.31 if life>0.0 else 0.0
	var strength := maxf(threat,pulse*.86)
	if strength>.004:
		var outer := [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]
		var inset := Vector2(minf(size.x,size.y)*.24,minf(size.x,size.y)*.16)
		var inner := [inset,Vector2(size.x-inset.x,inset.y),size-inset,Vector2(inset.x,size.y-inset.y)]
		var red := Color(.83,.10,.12,strength)
		var fade := Color(.60,.06,.08,0.0)
		for i in 4:
			var j := (i+1)%4
			draw_polygon(PackedVector2Array([outer[i],outer[j],inner[j],inner[i]]),PackedColorArray([red,red,fade,fade]))
	var radius := clampf(minf(size.x,size.y)*.175,65.0,130.0)
	var center := size*.5
	for hit: Dictionary in bearings:
		var v: Vector2 = hit.dir
		var alpha := clampf(float(hit.remaining)/.30,0.0,1.0)
		var angle := v.angle()
		draw_arc(center,radius,angle-.31,angle+.31,14,Color(.94,.20,.12,.92*alpha),5.0,true)
		# Bright chevron is readable even with color vision difficulty.
		var at := center + v*(radius+10.0)
		var t := v.orthogonal()*10.0
		draw_polyline(PackedVector2Array([at-v*7.0+t,at,at-v*7.0-t]),Color(1.0,.91,.76,alpha),2.5,true)
