class_name ObjectiveMarker
extends Label3D


static func attach(anchor: Node3D, caption: String, height: float = 1.5) -> ObjectiveMarker:
	var marker: ObjectiveMarker = ObjectiveMarker.new()
	marker.text = TranslationServer.translate(caption)
	marker.position.y = height
	marker.pixel_size = 0.006
	marker.font_size = 42
	marker.outline_size = 12
	marker.modulate = Color(1.0, 0.8, 0.41)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.visible = false
	anchor.add_child(marker)
	return marker
