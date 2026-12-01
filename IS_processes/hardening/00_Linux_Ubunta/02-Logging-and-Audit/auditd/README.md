# Auditd

## Правила

Существующая инструкция рекомендует [Neo23x0/auditd](https://github.com/Neo23x0/auditd) и [KUMA Community](https://github.com/KUMA-Community/kuma_auditd). Не загружайте правила из master непосредственно в рабочую конфигурацию: закрепите проверенный commit, изучите директивы `-D`, `-e`, исключения и дубли. В архиве — самостоятельный базовый шаблон и адаптированные дополнительные правила из предоставленного документа, а не полный набор Neo23x0.

```bash
sudo cp -a /etc/audit/rules.d "/root/audit-rules-backup-$(date +%F-%H%M%S)"
sudo auditctl -s
sudo auditctl -l
```

Если enabled=2, изменение правил возможно только после перезагрузки. Проверьте действующие правила до добавления новых. Не заменяйте существующие правила без анализа.

Из каталога auditd сформируйте кандидатов, пропуская отсутствующие пути наблюдения:

```bash
for f in *.rules.example; do
  while IFS= read -r line; do
    if [[ "$line" == '-w '* ]]; then
      read -r flag path rest <<< "$line"
      if [[ ! -e "$path" ]]; then
        printf 'Пропущен отсутствующий путь: %s\n' "$path" >&2
        continue
      fi
    fi
    printf '%s\n' "$line"
  done < "$f" > "${f%.example}"
done
```

Вручную проверьте архитектуру (`uname -m`), наличие `/usr/bin/shred` и поддержку b32 на x86-64. Для ARM адаптируйте syscall-правила; не загружайте их без проверки. Контроль cp, find, dd, модулей и execve может давать большой поток событий. Сравните с существующими правилами, исключите дубли и проверьте порядок относительно финального `-e 2`.

После проверки кандидатов:

```bash
sudo install -m 0640 30-baseline.rules 40-kuma-extra.rules /etc/audit/rules.d/
sudo augenrules --check
sudo augenrules --load
sudo auditctl -l
sudo auditctl -s
```

`--check` проверяет необходимость пересборки, а не гарантирует корректность синтаксиса. При ошибке восстановите резервную конфигурацию в согласованное окно. Не добавляйте immutable-режим до завершения испытаний.

### SSH-ключи пользователей

Для существующей директории добавьте правило в отдельный файл (замените username):

```text
-w /home/username/.ssh/ -p wa -k ssh_keys
```

Затем повторите загрузку. Wildcard в watch-пути не поддерживается. Для root дополнительно контролируйте каталог .ssh, если он существует: это позволит отслеживать замену файла. После создания новых пользователей актуализируйте правила.

## Хранение

В `/etc/audit/auditd.conf` согласуйте значения, не перезаписывая остальные настройки:

```ini
write_logs = yes
log_format = RAW
max_log_file = 100
num_logs = 10
max_log_file_action = ROTATE
space_left = 500
space_left_action = SYSLOG
admin_space_left = 200
admin_space_left_action = SYSLOG
disk_full_action = SYSLOG
disk_error_action = SYSLOG
```

Это пример для подходящего размера раздела. SYSLOG при заполнении диска означает риск потери аудита; политику необходимо согласовать. Перезапуск — по процедуре KESL, если установлен антивирус.

```bash
sudo auditctl -m 'KUMA_AUDIT_TEST'
sudo ausearch -ts recent -m USER -i
sudo ausearch -k identity -i
sudo ausearch -k privileged_commands -i
sudo auditctl -s
```

Проверяйте `lost` и `backlog`, свободное место, ротацию. Аргументы команд могут содержать секреты. [auditctl](https://man7.org/linux/man-pages/man8/auditctl.8.html) · [auditd.conf](https://man7.org/linux/man-pages/man5/auditd.conf.5.html)
