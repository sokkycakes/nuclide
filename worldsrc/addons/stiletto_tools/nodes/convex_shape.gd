@tool
extends ConvexPolygonShape3D
class_name FTEConvexShape3D
## Convex collision imported from FTEW. Edit outward planes (n.dot(p) <= d)
## or transform the owning CollisionShape3D. Includes native hull bevels.
@export var planes: Array[Plane] = []:
	set(value):
		planes = value
		var hull := Geometry3D.compute_convex_mesh_points(planes) if planes.size() >= 4 else PackedVector3Array()
		# Keep the previous gizmo while editing incomplete planes; export rejects
		# incomplete hulls. Sending an empty shape to Godot physics raises errors.
		if hull.size() >= 4: points = hull

func _validate_property(property: Dictionary) -> void:
	# Planes are authoritative; avoid a second, conflicting points editor.
	if property.name == "points": property.usage &= ~PROPERTY_USAGE_EDITOR
