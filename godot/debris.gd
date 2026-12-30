class_name Debris extends Node3D
const MAXI := 48
const VIE := 40.0
var corps: Array = []
var autos: Array[AnimatableBody3D] = []
var sol := StaticBody3D.new()
var tole := PhysicsMaterial.new()

func _init() -> void:
	tole.friction = 0.55; tole.bounce = 0.22
	var c := CollisionShape3D.new(); c.shape = WorldBoundaryShape3D.new(); sol.add_child(c); sol.collision_layer = 1; sol.collision_mask = 0; var p := PhysicsMaterial.new(); p.friction = 0.8; p.bounce = 0.1; sol.physics_material_override = p; add_child(sol)

func installer(decor: Node3D) -> void:
	var F := PackedVector3Array(); var H := PackedVector3Array()
	for n in decor.find_children("*", "MeshInstance3D", true, false):
		if not n.mesh is ArrayMesh or n.name.begins_with("arbre") or n.name.begins_with("sol"): continue
		var t: Transform3D = n.global_transform
		for i in n.mesh.get_surface_count():
			if n.mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: continue
			var A: Array = n.mesh.surface_get_arrays(i); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var I = A[Mesh.ARRAY_INDEX]; var nb: int = I.size() if I else V.size()
			for k in range(0, nb - 2, 3):
				var a := t * V[I[k] if I else k]; var b := t * V[I[k + 1] if I else k + 1]; var c := t * V[I[k + 2] if I else k + 2]
				if maxf(a.y, maxf(b.y, c.y)) > 1.6: H.append_array([a, b, c])
				if minf(a.y, minf(b.y, c.y)) > 0.6 or absf((b - a).cross(c - a).normalized().y) > 0.5: continue
				F.append_array([a, b, c])
	if H.size(): var m := StaticBody3D.new(); var f := ConcavePolygonShape3D.new(); f.set_faces(H); f.backface_collision = true; var c := CollisionShape3D.new(); c.shape = f; m.add_child(c); m.collision_layer = 16; m.collision_mask = 0; add_child(m)
	if F.size():
		var m := StaticBody3D.new(); var f := ConcavePolygonShape3D.new(); f.set_faces(F); f.backface_collision = true; var c := CollisionShape3D.new(); c.shape = f; m.add_child(c); m.collision_layer = 1; m.collision_mask = 0; add_child(m)
	for k in 20:
		var a := AnimatableBody3D.new(); a.sync_to_physics = false; a.collision_layer = 2; a.collision_mask = 0; var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(1.75, 4.3, 1.0); c.shape = b; c.position = Vector3(0, 0, -0.62); a.add_child(c); add_child(a); a.position = Vector3(0, -40 - k * 3, 0); autos.append(a)

func suivre(voitures: Array) -> void:
	for k in mini(autos.size(), voitures.size()): autos[k].global_transform = voitures[k].global_transform.orthonormalized() if voitures[k].visible else Transform3D(Basis.IDENTITY, Vector3(0, -40 - k * 3, 0))

static func boite(q: Node3D) -> AABB:
	var b := AABB(); var vu := false
	for n in ([q] if q is MeshInstance3D else []) + q.find_children("*", "MeshInstance3D", true, false):
		if n.mesh == null: continue
		var t: Transform3D = Transform3D.IDENTITY; var x: Node = n
		while x != q: t = x.transform * t; x = x.get_parent()
		var a: AABB = t * n.mesh.get_aabb(); b = a if not vu else b.merge(a); vu = true
	return b

func lacher(q: Node3D, vitesse: Vector3) -> void:
	var t := q.global_transform; var e := t.basis.get_scale(); var c := RigidBody3D.new(); var b := boite(q); var f := CollisionShape3D.new(); var x := BoxShape3D.new()
	x.size = (b.size * e).max(Vector3(0.05, 0.05, 0.05)); f.shape = x; f.position = b.get_center() * e; c.add_child(f)
	c.collision_layer = 4; c.collision_mask = 1 | 2 | 4; c.mass = clampf(x.size.x * x.size.y * x.size.z * 60.0, 2.0, 25.0); c.physics_material_override = tole; c.continuous_cd = true; c.linear_damp = 0.15; c.angular_damp = 0.5
	add_child(c); c.global_transform = t.orthonormalized(); q.get_parent().remove_child(q); c.add_child(q); q.transform = Transform3D(Basis.from_scale(e), Vector3.ZERO)
	c.linear_velocity = vitesse; c.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-5, 5), randf_range(-7, 7)); corps.append([c, 0.0])
	if corps.size() > MAXI: corps[0][0].queue_free(); corps.pop_front()

func image(dt: float) -> void:
	for q in corps.duplicate():
		q[1] += dt
		if q[1] > VIE or q[0].global_position.y < -5.0: q[0].queue_free(); corps.erase(q)
