extends SceneTree

func _initialize():
	var file = FileAccess.open("res://dist/Engine-Licenses.txt",FileAccess.WRITE)
	file.store_line(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		file.store_line("\n"+component.name)
		for part in component.parts:
			for credit in part.copyright:
				file.store_line(credit)
			file.store_line(part.license)
	for key in Engine.get_license_info():
		file.store_line("\n"+key+"\n"+Engine.get_license_info()[key])
	file.close()
	quit()
