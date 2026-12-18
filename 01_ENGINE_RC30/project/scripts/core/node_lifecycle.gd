extends RefCounted
## QA004: explicitly detach mesh resources before destroying headless-only trees.
## Keep real-renderer mesh lifetime unchanged. Shared mesh resources are not freed directly.

static func detach_headless_meshes(root: Node) -> void:
	if not is_instance_valid(root) or DisplayServer.get_name() != "headless":
		return
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var n: Node = pending.pop_back()
		for ch: Node in n.get_children():
			pending.append(ch)
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null:
				mi.mesh = null


static func free_tree(root: Node) -> void:
	if is_instance_valid(root):
		detach_headless_meshes(root)
		root.free()


static func queue_tree(root: Node) -> void:
	if is_instance_valid(root) and not root.is_queued_for_deletion():
		detach_headless_meshes(root)
		root.queue_free()
