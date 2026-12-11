extends Control
## Cena raiz. O mundo 3D roda num SubViewport de baixa resolucao (visual PS1,
## pixels grandes), e a interface (legendas, botoes) e desenhada por cima na
## resolucao real da tela, para o texto ficar nitido em qualquer celular.

const Main := preload("res://main.tscn")

var mundo: SubViewport


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caixa := SubViewportContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.stretch = true
	caixa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caixa)
	mundo = SubViewport.new()
	mundo.audio_listener_enable_3d = true
	mundo.msaa_3d = Viewport.MSAA_DISABLED
	mundo.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	caixa.add_child(mundo)
	var m := Main.instantiate()
	m.camada_ui = self
	mundo.add_child(m)
