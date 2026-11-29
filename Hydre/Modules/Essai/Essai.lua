-- Hydre : modules d'essai, visibles seulement en mode développeur (/hydre dev).
-- Ils servent à tester l'écran « Modules » avant le premier vrai module ; retirés à l'étape 2.
--   « Essai »         : s'applique tout de suite, ajoute une rubrique, compte les changements de cible.
--   « Essai /reload » : ne s'applique qu'après un rechargement de l'interface.
local Hydre = _G.Hydre
local L = Hydre.L
local Widgets = Hydre.Widgets

local count, countText = 0, nil

local function update()
	if countText then countText:SetText(L.ESSAI_COUNT:format(count)) end
end

Hydre:RegisterModule({
	key = "essai",
	name = L.ESSAI_NAME,
	desc = L.ESSAI_DESC,
	defaultOn = true,
	devOnly = true,
	order = 900,
	pages = {
		{
			key = "essai",
			label = L.ESSAI_NAME,
			tooltip = L.ESSAI_TIP,
			group = 1,
			order = 99,
			build = function(frame)
				local title = Widgets:Label(frame, L.ESSAI_NAME)
				title:SetPoint("TOPLEFT", 0, -26)
				local text = Widgets:Text(frame, "text", "text", L.ESSAI_PAGE)
				text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -14)
				countText = Widgets:Text(frame, "small", "text2")
				countText:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -8)
				update()
			end,
			onShow = update,
		},
	},
	OnEnable = function(self)
		count = 0
		update()
		self:On("PLAYER_TARGET_CHANGED", function()
			count = count + 1
			update()
		end)
	end,
})

Hydre:RegisterModule({
	key = "essai_reload",
	name = L.ESSAI_RELOAD_NAME,
	desc = L.ESSAI_RELOAD_DESC,
	defaultOn = false,
	needsReload = true,
	devOnly = true,
	order = 901,
	OnEnable = function(self)
		self:Print(L.ESSAI_RELOAD_ON)
	end,
})
