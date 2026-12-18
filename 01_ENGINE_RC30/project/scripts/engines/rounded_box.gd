extends RefCounted
## Hop bo tron canh (stylized): luoi lap phuong chia o, moi dinh day ra theo khoang cach toi hop thu nho -> mat cong o canh/goc.
## Co cache theo (size, radius) de dung lai luoi cho moi nhan vat.

static var _cache: Dictionary = {}


static func mesh(size: Vector3, radius: float = -1.0, seg: int = 3) -> Mesh:
	var r: float = radius
	if r < 0.0:
		r = clampf(minf(size.x, minf(size.y, size.z)) * 0.2, 0.008, 0.06)
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.5 - 0.0005)
	var key: String = "%.4f|%.4f|%.4f|%.4f|%d" % [size.x, size.y, size.z, r, seg]
	if _cache.has(key):
		return _cache[key]
	var h: Vector3 = size * 0.5
	var inner: Vector3 = h - Vector3(r, r, r)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = seg * 2
	# 6 mat: (truc phap tuyen, truc u, truc v)
	var faces: Array = [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]
	for f: Array in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var grid: Array = []
		for j: int in range(n + 1):
			var row: Array = []
			for i: int in range(n + 1):
				var a: float = float(i) / float(n) * 2.0 - 1.0
				var b: float = float(j) / float(n) * 2.0 - 1.0
				var p: Vector3 = (nrm + u * a + v * b) * h
				var c: Vector3 = Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
				var d: Vector3 = p - c
				var dn: Vector3 = d.normalized() if d.length() > 0.00001 else nrm
				row.append([c + dn * r, dn])
			grid.append(row)
		for j2: int in range(n):
			for i2: int in range(n):
				var q: Array = [grid[j2][i2], grid[j2][i2 + 1], grid[j2 + 1][i2 + 1], grid[j2 + 1][i2]]
				for idx: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(q[idx][1])
					st.add_vertex(q[idx][0])
	var m: ArrayMesh = st.commit()
	_cache[key] = m
	return m
