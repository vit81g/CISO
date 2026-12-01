# Rsyslog → KUMA

Сохранены исходные параметры: `imfile`, `local6`, `info`, `tag_audit_log:`. Выберите **один** шаблон: [legacy](audit-legacy.conf.example) из предоставленной инструкции либо [RainerScript](audit.conf.example) с очередью. Не используйте обе конфигурации одновременно. TCP — пример транспорта, UDP в legacy обозначается одним `@`. TCP не шифрует события; TLS требует согласованной конфигурации коллектора и сертификатов.

## Доступ к журналу

```bash
sudo namei -l /var/log/audit/audit.log
ps -eo user,group,comm | grep rsyslog
sudo grep -E '^(log_group|log_file)' /etc/audit/auditd.conf
```

Если rsyslog работает под непривилегированной учётной записью, предоставьте минимальный доступ через выделенную группу (например, audit-readers): настройте `log_group` в auditd.conf и право прохода по каталогу, добавьте фактического пользователя rsyslog в группу. Проверьте права после ротации. Не используйте chmod 777 или публичное чтение. Проверьте также AppArmor при отказах. Конкретный способ зависит от действующей политики и прав служб.

## Установка конфигурации

Проверьте наличие `imfile` и других маршрутов:

```bash
sudo grep -R -nE 'imfile|local6|omfwd|WorkDirectory|workDirectory' /etc/rsyslog.conf /etc/rsyslog.d/
```

Скопируйте выбранный шаблон в `/etc/rsyslog.d/audit.conf` (сделайте резервную копию существующего файла), замените адрес и порт, удалите повторную загрузку модуля, если необходимо. Для очереди требуется доступная рабочая директория rsyslog, обычно `/var/spool/rsyslog`. Проверьте её существование и права.

```bash
sudo rsyslogd -N1 && sudo systemctl restart rsyslog
sudo journalctl -u rsyslog -n 50 --no-pager
logger -p local6.info -t tag_audit_log 'KUMA_RSYSLOG_TEST'
sudo auditctl -m 'KUMA_AUDIT_TEST'
sudo grep KUMA_AUDIT_TEST /var/log/audit/audit.log
sudo ss -tnp | grep rsyslog
```

Очередь снижает риск потери, но не гарантирует доставку. Проверяйте восстановление связи, заполнение очереди, дубли и ротацию. Правило local6 отправляет все сообщения этой facility, а не только auditd. При наличии общих маршрутов избегайте дублирования.

[imfile](https://www.rsyslog.com/doc/configuration/modules/imfile.html) · [omfwd](https://www.rsyslog.com/doc/configuration/modules/omfwd.html)
