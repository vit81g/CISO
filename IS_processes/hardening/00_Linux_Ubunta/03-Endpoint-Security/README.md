# KESL + MDR + Auditd

Параметры ниже перенесены из предоставленного корпоративного руководства. Версия KESL не указана; перед применением проверьте совместимость с вашей версией и действующей политикой KSC. Дистрибутивы берите из доверенного внутреннего источника; в GitHub они не включены.

## Агент администрирования

```bash
sudo dpkg -i klnagent64_amd64.deb
sudo /opt/kaspersky/klnagent64/lib/bin/setup/postinstall.pl
```

| Параметр | Значение из руководства |
|---|---|
| Лицензионное соглашение | y, после ознакомления |
| Сервер | Введите фактическое имя KSC |
| Порт | 14000 |
| SSL-порт | 13000 |
| SSL | y |
| Режим шлюза | 1 (проверьте значение в вашей версии) |

## KESL

До установки согласуйте необходимые точечные исключения (файлы, каталоги, процессы) с ИБ. Не исключайте все файлы по расширению без обоснования.

```bash
sudo dpkg -i kesl_amd64.deb
sudo /opt/kaspersky/kesl/bin/kesl-setup.pl
```

Исходная инструкция: Light Agent — n; локаль en_US.UTF-8; лицензия — y; передача данных — y; KSN — y; пароль роли администратора — пустой; модуль ядра — n. Эти значения не являются универсальной рекомендацией: согласие на передачу данных, защиту настроек и режим ядра следует сверить с политикой ИБ и версией продукта. После активации и обновления через KSC проверить состояние и перезапустить KESL в согласованное окно.

В предоставленном документе указаны MDR, KSN, защита от файловых угроз, анализ поведения. Проверьте их состояние в KSC, а не только статус systemd.

## Совместимость с Auditd

Используйте `sudo systemctl edit kesl.service` и содержимое [override.conf](systemd/kesl.service.d/override.conf); для auditd — `sudo systemctl edit auditd.service` и [override.conf](systemd/auditd.service.d/override.conf). Если drop-in уже существует, объедините настройки. Это сохраняет параметры источника без изменения файлов пакета. `After=` задаёт порядок при совместном запуске, но не запускает зависимость автоматически.

```bash
sudo systemctl daemon-reload
sudo systemctl show kesl.service -p Environment -p After
sudo systemctl show auditd.service -p Restart
```

В согласованное окно, с контролем восстановления антивируса:

```bash
sudo systemctl stop kesl.service
sudo systemctl restart auditd.service
sudo systemctl start kesl.service
sudo systemctl status kesl auditd
sudo auditctl -s
sudo auditctl -l
```

Если перезапуск auditd запрещён unit-файлом, не отключайте защитную директиву автоматически. Используйте поддерживаемую для вашей версии процедуру обслуживания или согласованную перезагрузку. Даже при ошибке Auditd восстановите KESL и зафиксируйте проблему.

```bash
sudo journalctl -u kesl -u auditd --since '30 minutes ago' --no-pager
```

Проверьте регистрацию в KSC, актуальность баз, работу MDR, события аудита и отсутствие ошибок совместимости.

[Документация Kaspersky](https://support.kaspersky.com/)
