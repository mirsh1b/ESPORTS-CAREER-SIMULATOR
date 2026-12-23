extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")
const Calendar = preload("res://scripts/link_sections/calendar.gd")
const Chat = preload("res://scripts/link_sections/chat.gd")
const Editor = preload("res://scripts/link_sections/editor.gd")
const Groups = preload("res://scripts/link_sections/groups.gd")
const Identity = preload("res://scripts/link_sections/identity.gd")

static func profile(ui, parent: Control, p: Dictionary, detail: String) -> void:
	Chat.profile(ui, parent, p, detail)

static func emblem(parent: Control, initials: String, tint: Color, extent: int = 42) -> void:
	Chat.emblem(parent, initials, tint, extent)

static func server_card(ui, parent: Control, name: String, count: int, selected: bool, action: Callable) -> Button:
	return Chat.server_card(ui, parent, name, count, selected, action)

static func classic(ui, parent: Control, _s: Dictionary) -> void:
	Chat.classic(ui, parent, _s)

static func message_body(ui, parent: Control, msg: Dictionary) -> void:
	Chat.message_body(ui, parent, msg)

static func remember_chat_scroll(ui, scroll: ScrollContainer, key: String) -> void:
	Chat.remember_chat_scroll(ui, scroll, key)

static func general(ui, body: Control, s: Dictionary, group: String, joined: bool) -> void:
	Chat.general(ui, body, s, group, joined)

static func faceit_connection(c: Dictionary,profile: Dictionary,verification: Variant=null) -> bool:
	return AccountsModule.faceit_connection(c, profile, verification)

static func _identity_banner(index: int,design: int=0,motif: int=0) -> Texture2D:
	return AccountsModule._identity_banner(index, design, motif)

static func _profile_cover(hero: VBoxContainer, texture: Texture2D) -> TextureRect:
	return Identity._profile_cover(hero, texture)

static func public_identity(ui,parent: Control,id: String) -> void:
	Identity.public_identity(ui, parent, id)

static func _calendar_data(c: Dictionary,id: String,p: Dictionary,first: int,today: int,faceit_matches: Array=[]) -> Dictionary:
	return Calendar._calendar_data(c, id, p, first, today, faceit_matches)

static func _calendar_level(entry: Dictionary,mode: int) -> int:
	return Calendar._calendar_level(entry, mode)

static func _calendar_detail(ui,day: int,entry: Dictionary) -> String:
	return Calendar._calendar_detail(ui, day, entry)

static func identity(ui, parent: Control) -> void:
	Editor.identity(ui, parent)

static func hq(ui, parent: Control) -> void:
	Groups.hq(ui, parent)

static func career_opportunities(ui,parent: Control) -> void:
	Groups.career_opportunities(ui, parent)

static func lfg(ui,parent: Control) -> void:
	Groups.lfg(ui, parent)

static func communication_guide(ui, parent: Control) -> void:
	Groups.communication_guide(ui, parent)
