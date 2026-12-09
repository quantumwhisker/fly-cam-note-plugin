class_name FlyNotesRay
extends RefCounted

const REACH := 100000.0
const NEAR_COUNT := 3

var triangles := {}


func cast(camera: Camera3D, screen_point: Vector2, skip: Array[Node] = []) -> Dictionary:
	var from := camera.project_ray_origin(screen_point)
	var direction := camera.project_ray_normal(screen_point)
	var best := _physics(camera, from, direction)
	var tree := camera.get_tree()
	for mesh: MeshInstance3D in _meshes(tree.root, skip):
		var hit := _mesh_hit(mesh, from, direction)
		if not hit.is_empty() and (best.is_empty() or hit["distance"] < best["distance"]):
			best = hit
	if best.is_empty():
		return {}
	best["near"] = near(tree.root, best["position"], best.get("node"), skip)
	return best


func near(root: Node, point: Vector3, hit: Variant, skip: Array[Node]) -> Array[Node3D]:
	var boxes: Array = []
	root.find_children("*", "GeometryInstance3D", true, false).filter(func(v: Node) -> bool: return v != hit and not _skipped(v, skip)).map(func(v: GeometryInstance3D) -> void:
		var box := v.global_transform * v.get_aabb()
		if box.size.length() > 0.0 and box.grow(box.size.length() * 0.02).has_point(point):
			boxes.append([box.size.length(), v]))
	boxes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var found: Array[Node3D] = []
	boxes.slice(0, NEAR_COUNT).map(func(pair: Array) -> void: found.append(pair[1]))
	return found


func _physics(camera: Camera3D, from: Vector3, direction: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * camera.far)
	query.collide_with_areas = false
	query.collision_mask = 0xFFFFFFFF
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	return {"position": hit["position"], "normal": hit["normal"], "node": hit["collider"], "distance": from.distance_to(hit["position"])}


func _meshes(root: Node, skip: Array[Node]) -> Array:
	return root.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
		return m.mesh != null and m.is_visible_in_tree() and not _skipped(m, skip) and not m.mesh is ImmediateMesh and m.mesh.custom_aabb.size == Vector3.ZERO and m.extra_cull_margin < REACH * 0.1)


func _skipped(node: Node, skip: Array[Node]) -> bool:
	return skip.any(func(s: Node) -> bool: return s == node or s.is_ancestor_of(node))


func _mesh_hit(mesh: MeshInstance3D, from: Vector3, direction: Vector3) -> Dictionary:
	var box := mesh.global_transform * mesh.get_aabb()
	if box.size.length() > REACH or box.intersects_ray(from, direction) == null:
		return {}
	var shape := _triangles(mesh.mesh)
	if shape == null:
		return {}
	var inverse := mesh.global_transform.affine_inverse()
	var hit := shape.intersect_ray(inverse * from, (inverse.basis * direction).normalized())
	if hit.is_empty():
		return {}
	var point: Vector3 = mesh.global_transform * (hit["position"] as Vector3)
	var normal := (mesh.global_transform.basis.inverse().transposed() * (hit["normal"] as Vector3)).normalized()
	if normal.dot(direction) > 0.0:
		normal = -normal
	return {"position": point, "normal": normal, "node": mesh, "distance": from.distance_to(point)}


func _triangles(mesh: Mesh) -> TriangleMesh:
	if triangles.has(mesh):
		return triangles[mesh]
	var made: TriangleMesh = null
	if range(mesh.get_surface_count()).all(func(k: int) -> bool: return not mesh is ArrayMesh or (mesh as ArrayMesh).surface_get_primitive_type(k) == Mesh.PRIMITIVE_TRIANGLES or (mesh as ArrayMesh).surface_get_primitive_type(k) == Mesh.PRIMITIVE_TRIANGLE_STRIP):
		made = mesh.generate_triangle_mesh()
	triangles[mesh] = made
	return made
