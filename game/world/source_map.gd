class_name SourceMap extends RefCounted

# Source 2007 VBSP, ordinary world faces only. Read local data without executing entities.
const UNIT := 0.0254
const WIDTHS := {1:20, 2:32, 3:12, 6:72, 7:56, 12:4, 13:4, 14:48, 44:4}
var data: PackedByteArray
var offsets := {}
var counts := {}
var spawns: Array[Vector3] = []
var triangles := PackedVector3Array()
var colors := PackedColorArray()
var error := ""
var fingerprint := ""
var title := ""

func point(p: int) -> Vector3:
	return Vector3(data.decode_float(p), data.decode_float(p+8), -data.decode_float(p+4)) * UNIT

func load_file(path: String) -> bool:
	title = path.get_file().get_basename()
	if path.get_extension().to_lower() == "zip":
		var zip := ZIPReader.new()
		if zip.open(path) != OK:
			error = "Не удалось открыть ZIP"
			return false
		for entry in zip.get_files():
			if entry.to_lower().ends_with(".bsp"):
				data = zip.read_file(entry)
				title = entry.get_file().get_basename()
				break
		zip.close()
	else:
		data = FileAccess.get_file_as_bytes(path)
	if data.size() < 1036 or data.slice(0,4).get_string_from_ascii() != "VBSP" or data.decode_u32(4) != 20:
		error = "Нужна карта VBSP версии 20"
		return false
	for i in 64:
		var h := 8+i*16
		var start := data.decode_s32(h)
		var n := data.decode_s32(h+4)
		if start < 0 or n < 0 or start+n > data.size():
			error = "Повреждена таблица BSP"
			return false
		offsets[i] = start
		counts[i] = n / int(WIDTHS.get(i, 1))
	if counts[14] == 0:
		return false
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(data)
	fingerprint = hash_context.finish().hex_encode()
	read_spawns()
	var first := data.decode_s32(offsets[14]+40)
	var count := data.decode_s32(offsets[14]+44)
	if first < 0 or count < 1 or first+count > counts[7]:
		return false
	for i in range(first, first+count):
		read_face(offsets[7]+56*i)
	data.clear()
	if spawns.is_empty() or triangles.is_empty():
		error = "У карты нет геометрии или точек появления"
		return false
	return true

func read_spawns():
	var entities := data.slice(offsets[0], offsets[0]+counts[0]).get_string_from_ascii()
	var origin := RegEx.new()
	origin.compile('"origin"\\s+"([^"]+)"')
	for ent in entities.split("}"):
		if not ent.contains('"info_player_'):
			continue
		var hit := origin.search(ent)
		if hit:
			var xyz := hit.get_string(1).split_floats(" ", false)
			if xyz.size() == 3:
				spawns.append(Vector3(xyz[0], xyz[2], -xyz[1])*UNIT + Vector3.UP*0.08)

func read_face(f: int):
	var plane := data.decode_u16(f)
	var first := data.decode_s32(f+4)
	var n := data.decode_s16(f+8)
	var ti := data.decode_s16(f+10)
	if plane >= counts[1] or n < 3 or n > 512 or first < 0 or first+n > counts[13] or ti < 0 or ti >= counts[6]:
		return
	var tex: int = offsets[6]+72*ti
	if data.decode_u32(tex+64) & (2|4|128): # sky and nodraw
		return
	var normal := point(offsets[1]+20*plane).normalized()
	if data[f+2]:
		normal = -normal
	var verts := PackedVector3Array()
	for k in n:
		var edge := data.decode_s32(offsets[13]+4*(first+k))
		if absi(edge) >= counts[12]:
			return
		var vi := data.decode_u16(offsets[12]+4*absi(edge)+(2 if edge < 0 else 0))
		if vi >= counts[3]:
			return
		verts.append(point(offsets[3]+12*vi))
	var tint := Color("#cdb38a") if normal.y < 0.65 else Color("#dec7a4")
	tint = tint.darkened(float(posmod(data.decode_s32(tex+68), 7))*0.028)
	for k in range(1,n-1):
		var a := verts[0]
		var b := verts[k]
		var c := verts[k+1]
		var flip := (c-a).cross(b-a).dot(normal) < 0
		triangles.append_array(PackedVector3Array([a,c,b] if flip else [a,b,c]))
		colors.append_array(PackedColorArray([tint,tint,tint]))

func build(parent: Node3D):
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in triangles.size():
		if i%3 == 0:
			tool.set_normal((triangles[i+2]-triangles[i]).cross(triangles[i+1]-triangles[i]).normalized())
		tool.set_color(colors[i])
		tool.add_vertex(triangles[i])
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	instance.material_override = mat
	parent.add_child(instance)
	instance.create_trimesh_collision()
