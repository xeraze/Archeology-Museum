--!strict

-- Экономика (ТЗ §11, §12): все значения — заглушки до баланса от геймдизайнера.

local rarityOrder = {
	"Common", "Uncommon", "Rare", "Epic", "Legendary",
	"Mythic", "Divine", "Cosmic", "Secret", "Celestial",
}

local restorationTime: { [string]: number } = {
	Common = 10,
	Uncommon = 30,
	Rare = 120,
	Epic = 600,
	Legendary = 1800,
	Mythic = 3600,
	Divine = 5400,
	Cosmic = 7200,
	Secret = 10800,
	Celestial = 14400,
}

local baseIncome: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 5,
	Epic = 12,
	Legendary = 30,
	Mythic = 75,
	Divine = 190,
	Cosmic = 480,
	Secret = 1200,
	Celestial = 3000,
}

local biomeIncomeFactor = 1.85

local EconomyConfig = {
	RarityOrder = rarityOrder,

	-- Время реставрации по редкости, секунды (от 10 с до 4 ч)
	RestorationTime = restorationTime,
	-- Множитель скорости реставрации ночью (только онлайн); офлайн и день = 1
	NightRestorationMultiplier = 5,

	-- Доход в секунду очищенного артефакта: BaseIncome[редкость] * BiomeIncomeFactor^(индекс биома - 1)
	BaseIncome = baseIncome,
	BiomeIncomeFactor = biomeIncomeFactor,

	-- Множитель состояния (1:2)
	StateMultiplier = {
		Shell = 0.5,
		Clean = 1.0,
	},

	-- Офлайн-доход
	OfflineIncomeMultiplier = 0.5,
	OfflineCapSeconds = 6 * 60 * 60,

	-- Цена продажи = доход/с * SellSeconds * вес * состояние
	SellSeconds = 60,

	GetIncomePerSec = function(biomeIndex: number, rarity: string): number
		local base = baseIncome[rarity] or 0
		return base * biomeIncomeFactor ^ (math.max(biomeIndex, 1) - 1)
	end,
}

return EconomyConfig
