
-- a basic ATM implementation

local lang = vRP.lang
local cfg = module("cfg/atms")
local atms = cfg.atms
local active_atms = {}
local pending_atms = {}

local function notify_atm(player, message, notification_type)
  if cfg.use_ox_lib then
    TriggerClientEvent("ox_lib:notify",player,{
      description = message:gsub("~[^~]+~",""),
      type = notification_type
    })
  else
    vRPclient.notify(player,{message})
  end
end

local function at_active_atm(player)
  local atm = atms[active_atms[player]]
  if not atm then return false end

  local ped = GetPlayerPed(player)
  if ped == 0 then return false end

  local pos = GetEntityCoords(ped)
  local dx,dy,dz = pos.x-atm[1],pos.y-atm[2],pos.z-atm[3]
  return dx*dx+dy*dy <= 4 and math.abs(dz) <= 2
end

local function open_ox_atm(player, user_id)
  vRPclient.openAtmMenu(player,{{
    title = lang.atm.title(),
    info = lang.atm.info.title(),
    balance = lang.atm.info.bank({vRP.getBankMoney(user_id)}),
    deposit = lang.atm.deposit.title(),
    deposit_description = lang.atm.deposit.description(),
    withdraw = lang.atm.withdraw.title(),
    withdraw_description = lang.atm.withdraw.description()
  }})
end

local function play_atm_enter(player)
  vRPclient.playAnim(player,{false,{{"amb@prop_human_atm@male@enter","enter"},{"amb@prop_human_atm@male@idle_a","idle_a"}},false})
end

local function play_atm_exit(player)
  vRPclient.playAnim(player,{false,{{"amb@prop_human_atm@male@exit","exit"}},false})
end

local function atm_choice_deposit(player,choice)
  play_atm_enter(player) --anim

  local user_id = vRP.getUserId(player)
  local pending = {}
  if cfg.use_ox_lib then pending_atms[player] = pending end
  vRP.prompt(player,lang.atm.deposit.prompt(),"",function(player,v)
    play_atm_exit(player)

    if cfg.use_ox_lib then
      if pending_atms[player] ~= pending then return end
      pending_atms[player] = nil
      if not at_active_atm(player) or vRP.getUserId(player) ~= user_id then return end
    end
    v = parseInt(v)

    if v > 0 then
      local user_id = vRP.getUserId(player)
      if user_id ~= nil then
        if vRP.tryDeposit(user_id,v) then
          notify_atm(player,lang.atm.deposit.deposited({v}),"success")
        else
          notify_atm(player,lang.money.not_enough(),"error")
        end
      end
    else
      notify_atm(player,lang.common.invalid_value(),"error")
    end
    if cfg.use_ox_lib and user_id then open_ox_atm(player,user_id) end
  end)
end

local function atm_choice_withdraw(player,choice)
  play_atm_enter(player)

  local user_id = vRP.getUserId(player)
  local pending = {}
  if cfg.use_ox_lib then pending_atms[player] = pending end
  vRP.prompt(player,lang.atm.withdraw.prompt(),"",function(player,v)
    play_atm_exit(player) --anim

    if cfg.use_ox_lib then
      if pending_atms[player] ~= pending then return end
      pending_atms[player] = nil
      if not at_active_atm(player) or vRP.getUserId(player) ~= user_id then return end
    end
    v = parseInt(v)

    if v > 0 then
      local user_id = vRP.getUserId(player)
      if user_id ~= nil then
        if vRP.tryWithdraw(user_id,v) then
          notify_atm(player,lang.atm.withdraw.withdrawn({v}),"success")
        else
          notify_atm(player,lang.atm.withdraw.not_enough(),"error")
        end
      end
    else
      notify_atm(player,lang.common.invalid_value(),"error")
    end
    if cfg.use_ox_lib and user_id then open_ox_atm(player,user_id) end
  end)
end

local atm_menu = {
  name=lang.atm.title(),
  css={top = "75px", header_color="rgba(0,255,125,0.75)"}
}

atm_menu[lang.atm.deposit.title()] = {atm_choice_deposit,lang.atm.deposit.description()}
atm_menu[lang.atm.withdraw.title()] = {atm_choice_withdraw,lang.atm.withdraw.description()}

local function atm_enter(player,area)
  local user_id = vRP.getUserId(player)
  if user_id ~= nil then
    if cfg.use_ox_lib then
      active_atms[player] = tonumber(area:match("^vRP:atm(%d+)$"))
      if at_active_atm(player) then open_ox_atm(player,user_id) end
    else
      local menu = {
        name = atm_menu.name,
        css = atm_menu.css,
        [lang.atm.info.title()] = {function()end,lang.atm.info.bank({vRP.getBankMoney(user_id)})},
        [lang.atm.deposit.title()] = atm_menu[lang.atm.deposit.title()],
        [lang.atm.withdraw.title()] = atm_menu[lang.atm.withdraw.title()]
      }
      vRP.openMenu(player,menu)
    end
  end
end

local function atm_leave(player)
  if cfg.use_ox_lib then
    active_atms[player] = nil
    pending_atms[player] = nil
    vRPclient.closeAtmMenu(player,{})
  else
    vRP.closeMenu(player)
  end
end

function tvRP.atmChoice(choice)
  local player = source
  if not cfg.use_ox_lib or pending_atms[player] or not at_active_atm(player) or not vRP.getUserId(player) then return end

  if choice == "deposit" then
    atm_choice_deposit(player,choice)
  elseif choice == "withdraw" then
    atm_choice_withdraw(player,choice)
  end
end

local function build_client_atms(source)
  local user_id = vRP.getUserId(source)
  if user_id ~= nil then
    for k,v in pairs(atms) do
      local x,y,z = table.unpack(v)

      vRPclient.addBlip(source,{x,y,z,108,4,lang.atm.title()})
      vRPclient.addMarker(source,{x,y,z-1,0.7,0.7,0.5,0,255,125,125,150})

      vRP.setArea(source,"vRP:atm"..k,x,y,z,1,1.5,atm_enter,atm_leave)
    end
  end
end

AddEventHandler("vRP:playerSpawn",function(user_id,source,first_spawn)
  if first_spawn then
    build_client_atms(source)
  end
end)

AddEventHandler("vRP:playerLeave",function(user_id,player)
  active_atms[player] = nil
  pending_atms[player] = nil
end)
