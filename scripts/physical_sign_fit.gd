extends RefCounted
## Fit physical labels to their assigned plaque, including outline and margins.
static func dimensions(sign: Label3D) -> Vector2:
	var font: Font = sign.font if sign.font!=null else ThemeDB.fallback_font
	var copy := sign.text.to_upper() if sign.uppercase else sign.text
	if sign.autowrap_mode!=TextServer.AUTOWRAP_OFF and sign.width>0.0:
		var paragraph := TextParagraph.new()
		paragraph.width = sign.width
		paragraph.direction = sign.text_direction as TextServer.Direction
		paragraph.break_flags = TextServer.BREAK_MANDATORY
		match sign.autowrap_mode:
			TextServer.AUTOWRAP_ARBITRARY: paragraph.break_flags |= TextServer.BREAK_GRAPHEME_BOUND
			TextServer.AUTOWRAP_WORD: paragraph.break_flags |= TextServer.BREAK_WORD_BOUND
			TextServer.AUTOWRAP_WORD_SMART: paragraph.break_flags |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		paragraph.add_string(copy,font,sign.font_size,sign.language)
		var measured := paragraph.get_size()
		# Label3D applies spacing to each rendered line. Include it plus the
		# outline so ascenders on wrapped captions stay within the safe face.
		measured.y += maxf(sign.line_spacing,0.0)*paragraph.get_line_count()
		return (measured+Vector2.ONE*float(sign.outline_size*2))*sign.pixel_size
	var lines := copy.split("\n")
	var width := 0.0
	for line in lines:
		width=maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,sign.font_size).x)
	var height := font.get_height(sign.font_size)*lines.size()+sign.line_spacing*maxi(0,lines.size()-1)
	return (Vector2(width,height)+Vector2.ONE*float(sign.outline_size*2))*sign.pixel_size

static func fit(sign: Label3D,space: Vector2) -> Label3D:
	# Every refit starts from the authored scale, not the previous fitted scale.
	# Dynamic labels may grow back to their original size after a long caption.
	if space.x<=0.0 or space.y<=0.0 or not space.is_finite():
		return sign
	if not sign.has_meta(&"sign_authored_pixel_size"):
		sign.set_meta(&"sign_authored_pixel_size",sign.pixel_size)
	sign.pixel_size=float(sign.get_meta(&"sign_authored_pixel_size"))
	var measured := dimensions(sign)
	var factor := minf(1.0,minf(space.x/maxf(.0001,measured.x),space.y/maxf(.0001,measured.y)))
	sign.pixel_size*=factor
	sign.set_meta(&"sign_safe_area",space)
	return sign
