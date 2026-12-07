extends RefCounted

const GIB := 1073741824
const SUPPORTED_MODELS := ["sd15", "sdxl"]
const RELEASE := "master-1203-da1c031"
const RELEASE_URL := "https://github.com/leejet/stable-diffusion.cpp/releases/tag/" + RELEASE
const DOWNLOAD := "https://github.com/leejet/stable-diffusion.cpp/releases/download/" + RELEASE + "/"
const RUNTIMES := {
	"vulkan": {"title": "Graphics card (Vulkan)", "file": "sd-master-da1c031-bin-win-vulkan-x64.zip", "bytes": 32527297,
		"sha256": "01146642e16092308ac55cb1a34bd214ac177c4ec44d40023c605eea8bb4b36f", "installed_bytes": 96000000},
	"cpu": {"title": "Computer processor (CPU)", "file": "sd-master-da1c031-bin-win-cpu-x64.zip", "bytes": 20493419,
		"sha256": "7f19e922fc5d0648b80db506397c6652e36d4eb1bef9564dc43fa270799d0827", "installed_bytes": 63000000},
}
const MODELS := {
	"sd15": {"title": "Stable Diffusion 1.5", "description": "The lighter model for trying ideas. Small details, lettering, and anatomy can be uneven.",
		"file": "v1-5-pruned-emaonly.safetensors", "bytes": 4265146304,
		"sha256": "6ce0161689b3853acaa03779ec93eafe75a02f4ced659bee03f50797806fa2fa",
		"repo": "stable-diffusion-v1-5/stable-diffusion-v1-5", "revision": "451f4fe16113bff5a5d2269ed5ad43b0592e9a14",
		"license": "CreativeML Open RAIL-M", "license_url": "https://huggingface.co/spaces/CompVis/stable-diffusion-license",
		"ram_gib": 12, "available_gib": 4, "vram_gib": 4,
		"sizes": [Vector2i(512, 512), Vector2i(640, 448), Vector2i(448, 640)], "steps": [12, 20, 28]},
	"sdxl": {"title": "Stable Diffusion XL", "description": "A higher-resolution model for detailed scenes. Its compact download saves storage. Creating the picture still needs more memory and time.",
		"file": "sd_xl_base_1.0_0_Q4_0.gguf", "bytes": 2709379488,
		"sha256": "1f64d77cbd8aee3ee1a0ae6e58ea64ba39308721150f38cfaa5ee57e9d4fd106",
		"repo": "kostakoff/stable-diffusion-xl-base-1.0-GGUF", "revision": "ca58fb3aced770f3dffddabf01725b29207305ef",
		"license": "CreativeML Open RAIL++-M", "license_url": "https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/blob/462165984030d82259a11f4367a4eed129e94a7b/LICENSE.md",
		"ram_gib": 16, "available_gib": 7, "vram_gib": 7,
		"sizes": [Vector2i(1024, 1024), Vector2i(1152, 896), Vector2i(896, 1152)], "steps": [12, 20, 28]},
}


static func runtime_package(backend: String) -> Dictionary:
	var data: Dictionary = RUNTIMES[backend].duplicate()
	data.url = DOWNLOAD + data.file
	data.id = backend
	data.kind = "runtime"
	return data


static func model_package(id: String) -> Dictionary:
	var data: Dictionary = MODELS[id].duplicate()
	data.url = "https://huggingface.co/%s/resolve/%s/%s?download=true" % [data.repo, data.revision, data.file]
	data.id = id
	data.kind = "model"
	return data


static func gib(bytes: int) -> String:
	return "%.2f GiB" % (bytes / float(GIB))


static func package_size(bytes: int) -> String:
	return "%.2f GB" % (bytes / 1000000000.0) if bytes >= 1000000000 else "%.1f MB" % (bytes / 1000000.0)
