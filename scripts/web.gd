class_name Web
extends RefCounted
## Connects the game with the page around it, web/shell.html. Does nothing outside of browsers.

static var _back: JavaScriptObject
static var _hide: JavaScriptObject


static func _page() -> JavaScriptObject:
	return JavaScriptBridge.get_interface("pandora")


static func active() -> bool:
	return OS.has_feature("web")


## Browsers on iPads pretend to be a Mac, but no Mac has a touchscreen.
static func is_tablet() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile") \
			or OS.has_feature("web_macos") and DisplayServer.is_touchscreen_available()


## `back` answers the back gesture and returns false when the browser may leave the game.
## `hide` is called when the page disappears behind another app.
static func listen(back: Callable, hide: Callable) -> void:
	if not active():
		return
	var page := _page()
	_back = JavaScriptBridge.create_callback(func(_args: Array) -> void:
		if not back.call():
			page.leave())
	_hide = JavaScriptBridge.create_callback(func(_args: Array) -> void: hide.call())
	page.onBack = _back
	page.onHide = _hide


static func can_install() -> bool:
	return active() and _page().canInstall()


static func install() -> void:
	_page().install()


static func can_fill_screen() -> bool:
	return active() and _page().canFillScreen()


static func fill_screen() -> void:
	_page().fillScreen()
