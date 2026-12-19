-- Run from the vrp resource directory with lua54 tests\ox_gui_test.lua.
local handlers, calls, opened, callbacks = {}, {}, {}, {}
local cfg = {ox_menus = true, static_menu_types = {}, static_menus = {}, css = ""}
local next_id = 0
local tools = {
  newIDGenerator = function()
    return {
      gen = function() local id = next_id; next_id = next_id + 1; return id end,
      free = function() end
    }
  end
}

function module(name)
  if name == "lib/Tools" then return tools end
  if name == "cfg/gui" then return cfg end
  error("unexpected module " .. name)
end
function SetTimeout() end
function AddEventHandler(name, cb) handlers[name] = cb end
vRP, tvRP = {}, {}
vRPclient = {
  openMenuData = function(player, args) opened[player] = args[1] end,
  closeMenu = function() end
}
lib = {
  callback = function(name, player, cb, title, default)
    assert(name == "vrp:prompt")
    callbacks[#callbacks + 1] = {player = player, cb = cb, title = title, default = default}
  end
}

assert(loadfile("modules/gui.lua"))()
local old_closed, new_closed, chosen = 0, 0, nil
vRP.openMenu(1,{
  name = "Old",
  onclose = function() old_closed = old_closed + 1 end,
  Zebra = {function() end},
  Alpha = {function(player, choice, mod) chosen = {player, choice, mod} end}
})
local first = opened[1]
assert(first.choices[1][1] == "Alpha" and not first.legacy)
source = 2
tvRP.validMenuChoice(first.id,"Alpha",0)
assert(not chosen)
source = 1
tvRP.validMenuChoice(first.id,"Alpha",0)
assert(chosen[1] == 1 and chosen[2] == "Alpha" and chosen[3] == 0)
vRP.openMenu(1,{name = "New", onclose = function() new_closed = new_closed + 1 end, Item = {function() end}})
tvRP.closeMenu(first.id)
assert(old_closed == 1)
handlers["vRP:playerLeave"](101,1)
assert(new_closed == 1, "closing an old menu must not orphan the current menu")

vRP.openMenu(1,{name = "Skin", legacy = true, Item = {function() end}})
assert(opened[1].legacy and #opened[1].choices == 1)
cfg.ox_menus = false
vRP.openMenu(2,{Item = {function() end}})
assert(opened[2].legacy)
cfg.ox_menus = true

local results = {}
vRP.prompt(1,"First","one",function(_, value) results[#results + 1] = value end)
vRP.prompt(1,"Second","two",function(_, value) results[#results + 1] = value end)
callbacks[1].cb("stale")
callbacks[2].cb("accepted")
assert(#results == 1 and results[1] == "accepted")
vRP.prompt(1,"Third","",function() error("disconnected prompt must not run") end)
handlers["vRP:playerLeave"](101,1)
callbacks[3].cb("late")

local registered, selection_cb, shown, prompt_cb, input_result, nui = nil, nil, nil, nil, nil, {}
local closed, selections = {}, {}
local client_callbacks = {register = function(name, cb) assert(name == "vrp:prompt"); prompt_cb = cb end}
lib = {
  callback = client_callbacks,
  registerMenu = function(data, cb) registered, selection_cb = data, cb end,
  showMenu = function(id, index) shown = id; calls[#calls + 1] = {id, index} end,
  getOpenMenu = function() return shown end,
  getOpenContextMenu = function() return nil end,
  hideMenu = function() shown = nil end,
  inputDialog = function() return input_result end,
  closeInputDialog = function() end
}
tvRP = {}
vRPserver = {
  closeMenu = function(args) closed[#closed + 1] = args[1] end,
  validMenuChoice = function(args) selections[#selections + 1] = args end
}
Citizen = {CreateThread = function() end}
_G.cfg = {gui = {}}
function RegisterNUICallback() end
function RegisterNetEvent() end
function RegisterKeyMapping() end
function RegisterCommand() end
function SendNUIMessage(message) nui[#nui + 1] = message end
assert(loadfile("client/gui.lua"))()

tvRP.openMenuData({id = 10, name = "<b>Menu</b>", choices = {{"One","line<br />two"},{"Two","~r~red"}}})
assert(shown == "vrp:dynamic" and registered.title == "Menu")
assert(registered.options[1].description == "line\ntwo" and registered.options[2].description == "red")
selection_cb(2)
assert(selections[1][1] == 10 and selections[1][2] == "Two" and selections[1][3] == 0)
registered.onSelected(2)
input_result = {"answer"}
assert(prompt_cb("Question","default") == "answer")
assert(shown == "vrp:dynamic" and calls[#calls][2] == 2)
input_result = nil
assert(prompt_cb("Question","default") == "")
shown = nil
registered.onClose()
assert(closed[#closed] == 10)

tvRP.openMenuData({id = 14, name = "Menu", choices = {{"One"}}})
lib.inputDialog = function() return coroutine.yield() end
local dialog = coroutine.create(function() return prompt_cb("Question","") end)
assert(coroutine.resume(dialog))
assert(shown == nil)
tvRP.closeMenu()
local resumed, result = coroutine.resume(dialog,{"answer"})
assert(resumed and result == "answer" and shown == nil, "a closed menu must not reopen after a prompt")

tvRP.openMenuData({id = 11, name = "Menu", choices = {{"One"}}})
tvRP.openMenuData({id = 12, name = "Legacy", choices = {{"Old"}}, legacy = true})
assert(closed[#closed] == 11 and nui[#nui].act == "open_menu")
tvRP.openMenuData({id = 13, name = "Menu", choices = {{"One"}}})
shown = "other-resource"
tvRP.closeMenu()
assert(shown == "other-resource" and closed[#closed] == 13)

print("ox GUI tests passed")
