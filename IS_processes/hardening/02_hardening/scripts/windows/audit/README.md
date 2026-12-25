# Аудит реестра Windows

[Главная](../../../README.md)

Каталог checks.json: 228 правил Windows, из них **97** с однозначным числовым критерием, **131** с ручной проверкой. Сравнения выполняются только для параметров реестра, путь которых совпал с текстом требования. Это независимый аудит, не исходный исполнительный движок.

Запуск из корня распакованного репозитория (Windows PowerShell 5.1 или PowerShell 7 на Windows, рекомендуется администратор):

```powershell
.\scripts\windows\audit\Invoke-RegistryAudit.ps1 -OutputDirectory "$env:TEMP\hardening-audit"
```

Для отдельного профиля: добавьте `-Profile 'C Basic'` (доступны также D Basic, KSC, ФСТЭК № 21/31/117/239). Результат сохраняется в отдельной папке с CSV и JSON. Фактические значения по умолчанию не включаются; для локальной диагностики можно указать `-IncludeValues`. Содержимое локальных отчётов не публикуйте без проверки.

| Статус | Значение |
|---|---|
| Match | Числовое значение соответствует извлеченному критерию; это не вывод о полной защищенности |
| Mismatch | Числовое значение не соответствует критерию |
| Unknown | Ключ/параметр отсутствует, тип нечисловой или ошибка доступа |
| Review | Требуется ручная оценка; автоматический критерий не получен |

Проверяется 64-битное представление HKLM. Не оцениваются значения по умолчанию ОС при отсутствии ключа, результирующие доменные политики, исключения, полная применимость и дополнительные условия OVAL. Сопоставьте с ролью системы и GPO.

Движок только читает реестр и записывает файлы отчёта в указанную директорию. Проверка на целевой Windows не проводилась.

Документация: [RegistryKey.OpenBaseKey](https://learn.microsoft.com/dotnet/api/microsoft.win32.registrykey.openbasekey), [RegistryView](https://learn.microsoft.com/dotnet/api/microsoft.win32.registryview), [auditpol](https://learn.microsoft.com/windows-server/administration/windows-commands/auditpol-get), [gpresult](https://learn.microsoft.com/windows-server/administration/windows-commands/gpresult).
