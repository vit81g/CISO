# Журналирование и аудит

Rsyslog — основной транспорт. Syslog-ng — альтернатива для отдельного тестового коллектора, не обязательная служба на хосте. Не включайте audisp-syslog параллельно с imfile для тех же событий.

```mermaid
flowchart TD
 K[Linux kernel audit] --> A[Auditd]
 A --> L[/var/log/audit/audit.log/]
 L --> I[imfile]
 I --> T[local6 / info / tag_audit_log]
 T --> Q[Очередь rsyslog]
 Q --> S[KUMA TCP collector]
```

## Установка

```bash
sudo apt update
sudo apt install rsyslog auditd audispd-plugins
sudo systemctl enable --now rsyslog auditd
sudo auditctl -s
sudo auditctl -l
```

Если установлен KESL, сначала прочитайте [совместимость](../03-Endpoint-Security/README.md). Не меняйте работающую защиту вне согласованного окна.

## Настройка Auditd

См. [правила и хранение](auditd/README.md).

## Настройка Rsyslog

См. [маршрутизацию и права](rsyslog/README.md).

## Fail2ban

Опционально направьте журнал Fail2ban в syslog через [fail2ban.local](fail2ban/fail2ban.local). Это не изменяет jail sshd, использующий backend systemd. Сначала убедитесь, что настроена маршрутизация соответствующих событий в SIEM; правило local6 само по себе их не отправляет.

```bash
sudo install -m 0644 fail2ban/fail2ban.local /etc/fail2ban/fail2ban.local
sudo fail2ban-client -t && sudo systemctl restart fail2ban
sudo fail2ban-client get logtarget
sudo journalctl -t fail2ban -n 30
```

Если файл уже существует, объедините параметры вручную. Старый файл fail2ban.log может перестать обновляться.

## Syslog-ng (альтернатива)

На отдельном тестовом узле: `sudo apt -s install syslog-ng` — проверьте список удаляемых пакетов, затем при необходимости `sudo apt install syslog-ng`. Проверьте `sudo syslog-ng -s` и `systemctl status syslog-ng`. Для данного профиля KUMA используется именно rsyslog.
