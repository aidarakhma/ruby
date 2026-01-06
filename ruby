-- ==========================================================
--  FISH IT MONITOR | RUBY + SECRET + GEMSTONE FILTER (ONE TIME)
-- ==========================================================
task.spawn(function()
    local Players = game:GetService("Players")
    local RepStorage = game:GetService("ReplicatedStorage")
    local HttpService = game:GetService("HttpService")
    local lp = Players.LocalPlayer

    -- CONFIGURATION
    local WEBHOOK_BASE = "http://43.134.116.2:5000/webhook/fishit"
    local DEBUG = true -- Set true to see prints in console (F9)

    -- MODULES
    local Replion = require(RepStorage.Packages.Replion).Client
    local ItemUtility = require(RepStorage.Shared.ItemUtility)
    local TierUtility = require(RepStorage.Shared.TierUtility)

    local function dprint(...)
        if DEBUG then
            print("[FISH IT]", ...)
        end
    end

    -- ======================================================
    -- 1. GET FISH NAME & RARITY
    -- ======================================================
    local function GetFishNameAndRarity(item)
        local name = item.Identifier or "Unknown"
        local rarity = item.Metadata and item.Metadata.Rarity or "COMMON"
        local itemID = item.Id
        local itemData

        if ItemUtility and itemID then
            pcall(function()
                itemData = ItemUtility:GetItemData(itemID)
                if not itemData then
                    local numericID = tonumber(item.Id) or tonumber(item.Identifier)
                    if numericID then
                        itemData = ItemUtility:GetItemData(numericID)
                    end
                end
            end)
        end

        if itemData and itemData.Data and itemData.Data.Name then
            name = itemData.Data.Name
        end

        if item.Metadata and item.Metadata.Rarity then
            rarity = item.Metadata.Rarity
        elseif itemData and itemData.Probability and TierUtility then
            local tier
            pcall(function()
                tier = TierUtility:GetTierFromRarity(itemData.Probability.Chance)
            end)
            if tier and tier.Name then
                rarity = tier.Name
            end
        end

        return name, rarity
    end

    -- ======================================================
    -- 2. GET MUTATION
    -- ======================================================
    local function GetMutation(item)
        if not item.Metadata then return "None" end

        if item.Metadata.VariantId and item.Metadata.VariantId ~= "" then
            return item.Metadata.VariantId
        end

        if item.Metadata.Shiny == true then
            return "Shiny"
        end

        return "None"
    end

    -- ======================================================
    -- 3. WEBHOOK SENDER
    -- ======================================================
    local function sendToWebhook(playerName, summary)
        dprint("Sending Webhook with Gemstone/Ruby data...")
        local json = HttpService:JSONEncode(summary)
        local encoded = HttpService:UrlEncode(json)
        local url = WEBHOOK_BASE
            .. "?player=" .. HttpService:UrlEncode(playerName)
            .. "&data=" .. encoded

        local ok, err = pcall(function()
            game:HttpGet(url)
        end)

        if ok then
            dprint("Webhook sent successfully!")
        else
            warn("[FISH IT][ERROR] Webhook failed:", err)
        end
    end

    -- ======================================================
    -- 4. ONE-TIME SCAN
    -- ======================================================
    dprint("Running ONE-TIME inventory scan...")

    local data = Replion:WaitReplion("Data")
    local inventory = data:GetExpect("Inventory")

    local summary = {}
    local shouldSend = false

    for _, items in pairs(inventory) do
        for _, item in ipairs(items) do
            local name, rarity = GetFishNameAndRarity(item)
            local mutation = GetMutation(item)

            local isRuby = (name == "Ruby")
            local isSecret = (rarity == "SECRET")
            local isGemstone = string.find(string.lower(mutation), "gemstone") ~= nil

            if isRuby or (isSecret and isGemstone) then
                local displayName = name
                if mutation ~= "None" then
                    displayName = "[" .. mutation .. "] " .. name
                end

                summary[displayName] = (summary[displayName] or 0) + 1
                shouldSend = true

                dprint("FOUND TARGET:", displayName)
            end
        end
    end

    if shouldSend then
        sendToWebhook(lp.Name, summary)
    else
        dprint("No Rubies or Gemstones found. Webhook skipped.")
    end

    dprint("ONE-TIME scan finished.")
end)
