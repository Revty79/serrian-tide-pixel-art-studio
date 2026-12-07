extends RefCounted

const Catalog = preload("res://src/offline_catalog.gd")
const GRAPHICS_QUERY := r"""
$key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
$devices = @(
  Get-ItemProperty -Path (Join-Path $key '*') -ErrorAction SilentlyContinue |
    Where-Object { $_.DriverDesc } | ForEach-Object {
      $memory = $_.'HardwareInformation.qwMemorySize'
      if ($memory -is [byte[]] -and $memory.Length -ge 8) { $memory = [BitConverter]::ToInt64($memory, 0) }
      [pscustomobject]@{ name = $_.DriverDesc; dedicated = [long]$memory }
    }
)
ConvertTo-Json -InputObject $devices -Compress
"""


static func windows_supported() -> bool:
	return OS.get_name() == "Windows" and OS.has_feature("x86_64")


static func inspect(location: String) -> Dictionary:
	var memory := OS.get_memory_info()
	var result := {"supported": windows_supported(), "cpu": OS.get_processor_name(), "ram": int(memory.get("physical", 0)),
		"available": int(memory.get("free", 0)), "storage": free_space(location), "vulkan": false, "graphics": [], "dedicated": 0}
	if not result.supported:
		return result
	var windows := OS.get_environment("SystemRoot")
	result.vulkan = FileAccess.file_exists(windows.path_join("System32/vulkan-1.dll"))
	var output := []
	var powershell := windows.path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var script := "[Console]::OutputEncoding = [System.Text.Encoding]::UTF8\n" + GRAPHICS_QUERY
	var code := OS.execute(powershell, PackedStringArray(["-NoLogo", "-NoProfile", "-NonInteractive", "-EncodedCommand", Marshalls.raw_to_base64(script.to_utf16_buffer())]), output)
	if code == 0 and not output.is_empty():
		var parser := JSON.new()
		if parser.parse(str(output[0]).strip_edges()) == OK and parser.data is Array:
			result.graphics = parser.data
			for adapter: Dictionary in result.graphics:
				result.dedicated = maxi(result.dedicated, int(adapter.get("dedicated", 0)))
	return result


static func free_space(location: String) -> int:
	var next := ProjectSettings.globalize_path(location)
	while not next.is_empty():
		var folder := DirAccess.open(next)
		if folder:
			return folder.get_space_left()
		var parent := next.get_base_dir()
		if next == parent:
			break
		next = parent
	return -1


static func model_problem(id: String, hardware: Dictionary, backend: String) -> String:
	if not hardware.get("supported", false):
		return "Offline models are available on Windows computers with a 64-bit Intel or AMD processor."
	var package: Dictionary = Catalog.MODELS[id]
	if int(hardware.get("ram", 0)) > 0 and hardware.ram < package.ram_gib * Catalog.GIB - Catalog.GIB / 4:
		return "This model needs about %d GiB of system memory. Choose the lighter model if it fits your computer." % package.ram_gib
	if backend == "vulkan" and not hardware.get("vulkan", false):
		return "Windows did not report a Vulkan graphics driver. Update the graphics driver or choose the computer processor."
	if backend == "vulkan" and hardware.get("dedicated", 0) > 0 and hardware.dedicated < package.vram_gib * Catalog.GIB - Catalog.GIB / 4:
		var next := "Choose the computer processor." if id == "sd15" else "Try Stable Diffusion 1.5 or choose the computer processor."
		return "This graphics card reports less than %d GiB of dedicated memory. %s" % [package.vram_gib, next]
	return ""
