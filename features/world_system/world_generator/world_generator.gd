class_name WorldGenerator
extends RefCounted


static func generate(settings: WorldGenerationSetting) -> HexMapData:
	var map := HexMapData.new(settings.width, settings.height)
	return map
