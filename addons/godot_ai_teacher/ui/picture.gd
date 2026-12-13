@tool
class_name TutorPicture
extends Control
## Un'immagine adattata allo spazio che ha: intera, centrata, con le sue
## proporzioni e mai ingrandita oltre il 100% (un pixel dell'immagine per
## pixel dello schermo). La usano l'anteprima di un allegato e la scelta di una
## parte dell'immagine (TutorCropView).

var texture: Texture2D: set = set_texture


func _init() -> void:
	resized.connect(queue_redraw)


func set_texture(t: Texture2D) -> void:
	texture = t
	queue_redraw()


## Dove l'immagine è disegnata, in coordinate locali (vuoto senza immagine).
func picture_rect() -> Rect2:
	return fit_rect(texture.get_size(), size) if texture != null else Rect2()


static func fit_rect(picture: Vector2, area: Vector2) -> Rect2:
	if picture.x <= 0.0 or picture.y <= 0.0 or area.x <= 0.0 or area.y <= 0.0:
		return Rect2()
	var k := minf(1.0, minf(area.x / picture.x, area.y / picture.y))
	var shown := picture * k
	return Rect2(((area - shown) / 2.0).floor(), shown)


func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, picture_rect(), false)
