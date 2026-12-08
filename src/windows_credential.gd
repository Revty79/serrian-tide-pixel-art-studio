extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const MAX_BLOB := 4096
const DPAPI := "Add-Type -AssemblyName System.Security; $ErrorActionPreference='Stop'; try { $value=[Convert]::FromBase64String([Console]::ReadLine()); $result=[Security.Cryptography.ProtectedData]::%s($value,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser); [Console]::WriteLine([Convert]::ToBase64String($result)) } catch { exit 1 }"

var path: String


func _init(location: String) -> void:
	path = location


func available() -> bool:
	return OS.get_name() == "Windows" and not path.is_empty() and FileAccess.file_exists(_shell())


func exists() -> bool:
	return not path.is_empty() and FileAccess.file_exists(path)


func keep(key: String) -> bool:
	var encrypted := _transform(key.to_utf8_buffer(), true)
	return not encrypted.is_empty() and DirAccess.make_dir_recursive_absolute(path.get_base_dir()) == OK and Artwork.write_local(path, encrypted) == OK


func restore() -> String:
	if not exists():
		return ""
	var saved := Artwork.read_local(path, MAX_BLOB)
	return _transform(saved.bytes, false).get_string_from_utf8() if saved.has("bytes") else ""


func forget() -> bool:
	return not exists() or DirAccess.remove_absolute(path) == OK


func _shell() -> String:
	return OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")


func _transform(data: PackedByteArray, protect: bool) -> PackedByteArray:
	if not available() or data.is_empty() or data.size() > MAX_BLOB:
		return PackedByteArray()
	# The command is fixed. The key never enters an argument, environment variable,
	# console, or plaintext file. Only the user's Windows account can decrypt it.
	var child := OS.execute_with_pipe(_shell(), ["-NoLogo", "-NoProfile", "-NonInteractive", "-Command", DPAPI % ("Protect" if protect else "Unprotect")], false)
	if child.is_empty():
		return PackedByteArray()
	var pipe: FileAccess = child.stdio
	pipe.store_buffer((Marshalls.raw_to_base64(data) + "\n").to_ascii_buffer())
	if pipe.get_error() != OK:
		OS.kill(child.pid)
		return PackedByteArray()
	var received := PackedByteArray()
	var deadline := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < deadline and received.size() <= MAX_BLOB * 2:
		var bytes := pipe.get_buffer(256)
		if not bytes.is_empty():
			received.append_array(bytes)
			if 10 in received:
				return Marshalls.base64_to_raw(received.get_string_from_ascii().strip_edges())
		# A Windows child can exit between a nonblocking read and the process
		# status check, with its last line still waiting in the pipe.
		if pipe.get_error() == ERR_FILE_EOF:
			break
		OS.delay_msec(4)
	if OS.is_process_running(child.pid):
		OS.kill(child.pid)
	return PackedByteArray()
