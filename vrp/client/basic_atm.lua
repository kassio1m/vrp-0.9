local menu_id = "vrp_atm"

function tvRP.openAtmMenu(data)
  lib.registerContext({
    id = menu_id,
    title = data.title,
    options = {
      {title = data.info, description = data.balance, icon = "building-columns", readOnly = true},
      {
        title = data.deposit,
        description = data.deposit_description,
        icon = "money-bill-transfer",
        onSelect = function() vRPserver.atmChoice({"deposit"}) end
      },
      {
        title = data.withdraw,
        description = data.withdraw_description,
        icon = "money-bill",
        onSelect = function() vRPserver.atmChoice({"withdraw"}) end
      }
    }
  })
  lib.showContext(menu_id)
end

function tvRP.closeAtmMenu()
  if lib.getOpenContextMenu() == menu_id then
    lib.hideContext()
  end
end
