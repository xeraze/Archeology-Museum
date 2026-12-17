--!strict

-- Лимиты и защита от злоупотреблений (ТЗ §15). Значения подбираются на тесте с 6 игроками.

local LimitsConfig = {
	-- Удалённые события от одного игрока в секунду (общий бюджет)
	RemoteEventsPerSecond = 20,
	-- Сколько секунд подряд можно превышать лимит до игнорирования пакетов
	RemoteBurstSeconds = 2,
	-- На сколько секунд игнорируются все пакеты игрока после превышения
	RemoteMuteSeconds = 5,

	-- Куча и осыпание
	MaxActiveMoundParts = 1500,
	CascadeCellsPerFrame = 200,
	MaxCascadeQueue = 4000,
	MaxSlopeDelta = 1,

	-- Передача данных металлоискателя
	DetectorUpdateInterval = 0.5,
}

return LimitsConfig
