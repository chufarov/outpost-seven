extends SceneTree
# Godot's official PCKPacker; input files are already Godot-exported resources.
func _initialize()->void:
	var manifest:="";var destination:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--manifest="):manifest=a.trim_prefix("--manifest=")
		if a.begins_with("--output="):destination=a.trim_prefix("--output=")
	var files=JSON.parse_string(FileAccess.get_file_as_string(manifest))
	if not files is Array or destination.is_empty():push_error("Bad pack manifest");quit(2);return
	var packer:=PCKPacker.new()
	var error:=packer.pck_start(destination,32)
	if error!=OK:push_error("PCKPacker start "+str(error));quit(2);return
	for f in files:
		error=packer.add_file("res://"+str(f.path),str(f.source))
		if error!=OK:push_error("PCKPacker add "+str(f.path)+" "+str(error));quit(2);return
	error=packer.flush(false)
	if error!=OK:push_error("PCKPacker flush "+str(error));quit(2);return
	print("STAGE31_PACKED ",files.size()," entries");quit()
