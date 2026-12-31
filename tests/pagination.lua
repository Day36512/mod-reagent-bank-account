-- Run from the module root with: lua tests/pagination.lua
-- Exercise the addon's real command builders and event handler without a WoW client.
local config = assert(io.open("conf/mod_reagent_bank_account.conf.dist", "r"))
local pageSize = tonumber(config:read("*a"):match("ReagentBankAccount%.MaxItemsPerPage%s*=%s*(%d+)"))
config:close()
assert(pageSize == 15, "The distributed page size must match the 15 visible rows")

local events, scripts, sent = {}, {}, {}
local filter
SlashCmdList = {}
ReagentBankUIDB = {}

function CreateFrame()
    return {
        RegisterEvent = function(_, event) events[event] = true end,
        SetScript = function(_, event, fn) scripts[event] = fn end,
    }
end

function ChatFrame_AddMessageEventFilter(event, fn)
    assert(event == "CHAT_MSG_SYSTEM")
    filter = fn
end

function GetTime() return 1 end
function SendChatMessage(message) table.insert(sent, message) end

dofile("ReagentBankUI/ReagentBankUI.lua")
dofile("ReagentBankUI/ReagentBankUI_Share.lua")
local bank = ReagentBankUI
function bank:RenderCategory() self.currentView = "category" end
function bank:GetOptimisticWithdrawAmount() return 0 end
function bank:GetExactWithdrawAmount() return 3 end

local function receive(message)
    local event = "CHAT_MSG_SYSTEM"
    assert(events[event])
    scripts.OnEvent(bank, event, message)
    -- Two chat windows receive the same system message.
    assert(filter({}, event, message))
    assert(filter({}, event, message))
end

assert(not filter({}, "CHAT_MSG_SYSTEM", "Ordinary system message"))
for page = 0, 2 do
    receive("RBANK:BEGIN:CATEGORY:5:" .. page .. ":3:32:320:id")
    local first = page * pageSize + 1
    local last = math.min(first + pageSize - 1, 32)
    for entry = first, last do
        receive("RBANK:ITEM:" .. entry .. ":10")
    end
    receive("RBANK:END:CATEGORY")
    assert(bank.currentPage == page and bank.totalPages == 3)
    assert(#bank.items == last - first + 1)
    for index, item in ipairs(bank.items) do
        assert(item.entry == first + index - 1)
    end
end

-- Issue #12 showed 29 meat types and 747 reagents. Use synthetic counts for the hidden rows.
local counts = { 1, 1, 1, 1, 2, 2, 4, 6, 6, 7, 9, 11, 13, 16, 19, 21, 25, 29, 31, 35, 38, 39, 39, 44, 45, 51, 59, 93, 99 }
for _, sort in ipairs({ "amount_asc", "amount" }) do
    local seen, types, total = {}, 0, 0
    for page = 0, 1 do
        receive("RBANK:BEGIN:CATEGORY:8:" .. page .. ":2:29:747:" .. sort)
        local first = page * pageSize + 1
        local last = math.min(first + pageSize - 1, #counts)
        for rank = first, last do
            local entry = sort == "amount_asc" and rank or #counts + 1 - rank
            local message = "RBANK:ITEM:" .. entry .. ":" .. counts[entry]
            receive(message)
            receive(message)
        end
        receive("RBANK:END:CATEGORY")
        assert(bank.currentPage == page and bank.totalPages == 2 and bank.currentSortMode == sort)
        assert(#bank.items == last - first + 1, "Replayed items must not consume visible rows")
        for index, item in ipairs(bank.items) do
            local rank = first + index - 1
            assert(item.entry == (sort == "amount_asc" and rank or #counts + 1 - rank))
            assert(not seen[item.entry] and item.amount == counts[item.entry])
            seen[item.entry] = true
            types, total = types + 1, total + item.amount
        end
    end
    assert(types == 29 and total == 747)
end

-- A later count for the same entry replaces the previous snapshot in place.
receive("RBANK:BEGIN:CATEGORY:8:0:1:2:10:id")
receive("RBANK:ITEM:3712:5")
receive("RBANK:ITEM:3713:4")
receive("RBANK:ITEM:3712:6")
receive("RBANK:END:CATEGORY")
assert(#bank.items == 2 and bank.items[1].entry == 3712 and bank.items[1].amount == 6)
assert(bank.items[2].entry == 3713 and bank:GetCachedBankItemCount(3712) == 6)

receive("RBANK:BEGIN:CATEGORY:8:0:1:1:4:id")
receive("RBANK:ITEM:3712:6")
receive("RBANK:ITEM:3713:4")
receive("RBANK:ITEM:3712:0")
receive("RBANK:ITEM:3713:bad")
receive("RBANK:END:CATEGORY")
assert(#bank.items == 1 and bank.items[1].entry == 3713 and bank.items[1].amount == 4)
assert(bank:GetCachedBankItemCount(3712) == 0 and bank:GetCachedBankItemCount(3713) == 4)

local function expect(prefix, sort)
    local expected = ".rbank " .. prefix .. " 5 1 " .. sort
    assert(#sent == 1 and sent[1] == expected, "Expected " .. expected .. ", got " .. table.concat(sent, ", "))
    sent = {}
end

bank.currentCategoryId, bank.currentPage = 5, 1
bank.detailItem = { entry = 16, amount = 10 }
for _, sort in ipairs({ "id", "name", "amount", "amount_asc" }) do
    ReagentBankUIDB.sortMode = sort
    bank:RequestCategory(5, 1)
    expect("list", sort)
    for _, mode in ipairs({ "one", "stack", "all" }) do
        bank:WithdrawItem(mode)
        expect("withdraw item 16 " .. mode, sort)
    end
    bank:WithdrawItemExact()
    expect("withdraw item 16 exact 3", sort)
    bank:WithdrawItemExactFromPrompt(bank.detailItem, 4)
    expect("withdraw item 16 exact 4", sort)
    bank:RunDeposit("category", 5)
    expect("deposit category", sort)
    bank:WithdrawCategory()
    expect("withdraw category", sort)
end
print("Reagent Bank pagination and sort checks passed")
