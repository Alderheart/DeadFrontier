class_name Invitation
extends Node
## Sends the address of the game to a friend: with what the phone offers for sharing, or
## else by copying it. Whoever opens it is in the same game.

## What to tell the player came of it.
signal told(text: String)

## Kept, since the page forgets a callback that nothing holds.
var _answer: JavaScriptObject


func _ready() -> void:
	if OS.has_feature("web"):
		_answer = JavaScriptBridge.create_callback(_on_answer)


## Only right after a tap, or browsers do not allow it.
func send() -> void:
	if not OS.has_feature("web"):
		told.emit("Inviting friends works in the browser.")
		return
	var window := JavaScriptBridge.get_interface("window")
	window.deadFrontierInvited = _answer
	# A computer's own window for sharing is more trouble than a link to paste.
	JavaScriptBridge.eval("""(async () => {
		const query = new URLSearchParams(location.search);
		query.delete('admin');
		const url = location.origin + location.pathname + '?' + query;
		const say = window.deadFrontierInvited;
		if (navigator.share && matchMedia('(pointer: coarse)').matches) {
			try {
				await navigator.share({ title: 'Dead Frontier', text: 'Join me in Dead Frontier', url });
				return say('shared');
			} catch (error) {
				if (error.name === 'AbortError') return say('');
			}
		}
		try {
			await navigator.clipboard.writeText(url);
			say('copied');
		} catch (error) {
			say('failed');
		}
	})()""")


func _on_answer(said: Array) -> void:
	match said[0]:
		"shared":
			told.emit("Your friend joins you by opening the link.")
		"copied":
			told.emit("The link is copied. Send it to a friend, who joins you by opening it.")
		"failed":
			told.emit("Copy this page's address and send it to a friend.")
