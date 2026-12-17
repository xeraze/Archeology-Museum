--!strict

-- Параметры сохранения данных (ТЗ §1, §3). Все значения можно менять без правки логики.

local DataConfig = {
	StoreName = "PlayerData_v1",

	-- Сессионная блокировка: блокировка старше этого времени считается «протухшей»
	SessionStaleSeconds = 60,
	-- Как часто обновлять метку живой сессии
	SessionHeartbeatSeconds = 30,
	-- В Studio повторный запуск Play не должен упираться в блокировку предыдущего запуска
	IgnoreSessionLockInStudio = true,

	LoadAttempts = 3,
	LoadRetryDelay = 5,

	SaveAttempts = 3,
	SaveRetryDelay = 2,

	AutoSaveInterval = 120,

	-- Сколько секунд ждём сохранения всех игроков при закрытии сервера
	ShutdownSaveTimeout = 25,

	-- Если в Studio нет доступа к API, играем на временных данных без сохранения
	StudioFallbackWithoutSave = true,

	KickMessageLocked = "Загрузка данных: сессия уже активна. Попробуйте войти через минуту.",
	KickMessageFailed = "Не удалось загрузить данные. Попробуйте зайти позже.",
}

return DataConfig
