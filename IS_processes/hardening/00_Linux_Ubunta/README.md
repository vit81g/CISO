# Настройка OpenSSH и Fail2ban на Ubuntu Server

Инструкция для Ubuntu 22.04 / 24.04 LTS и клиентских компьютеров Windows (PowerShell). Предназначена для организации защищённого SSH-доступа, управления пользователями и регистрации публичных ключей.

## Содержание

- [Установка SSH](#1-установка-ssh)
- [Создание пользователей](#2-создание-пользователей)
- [Настройка SSH](#3-настройка-ssh)
- [Копирование ключей](#4-копирование-ключей-с-windows)
- [Проверка подключения](#5-проверка-подключения)
- [Отключение паролей](#6-отключение-паролей)
- [Fail2ban](#7-настройка-fail2ban)
- [Firewall](#8-настройка-firewall)
- [Управление доступом](#9-управление-доступом)
- [Диагностика](#10-диагностика-и-аудит)
- [Чек-лист](#11-чек-лист-приёмки)

## Исходные параметры

Замените демонстрационные значения на фактические. В примерах используются адреса из документационного диапазона RFC 5737, а не адреса корпоративной инфраструктуры.

| Параметр | Пример |
|---|---|
| IP сервера | `192.0.2.10` |
| SSH-порт | `22/tcp` |
| Пользователь | `admin01` |
| Группа SSH | `ssh-users` |
| Доверенный IP администратора | `192.0.2.20` |
| Пример доверенной подсети | `192.0.2.0/24` |

> [!IMPORTANT]
> Перед изменением конфигурации обеспечьте доступ через локальную консоль или гипервизор. Не закрывайте действующую административную сессию, пока не проверите новое подключение. Не публикуйте приватные ключи, реальные адреса и учётные данные в GitHub.

## 1. Установка SSH

На Ubuntu:

```bash
sudo apt update
sudo apt install openssh-server -y
sudo systemctl enable --now ssh
sudo systemctl status ssh --no-pager
sudo ss -tlnp | grep ':22'
ip -br a
```

На Ubuntu 24.04 может использоваться socket activation; дополнительно проверьте `systemctl status ssh.socket`. Слушающий порт может принадлежать systemd.

На Windows:

```powershell
Test-NetConnection 192.0.2.10 -Port 22
```

Ожидаемый результат: `TcpTestSucceeded : True`.

## 2. Создание пользователей

```bash
sudo adduser admin01
sudo groupadd -f ssh-users
sudo usermod -aG ssh-users admin01
id admin01
getent group ssh-users
```

Для администратора, которому действительно нужны полные полномочия sudo:

```bash
sudo usermod -aG sudo admin01
```

Обычным пользователям группу `sudo` не назначать. Также добавьте действующую административную учётную запись в `ssh-users` до включения ограничения `AllowGroups`.

## 3. Настройка SSH

Проверьте существующие настройки, включая drop-in-файлы и блоки `Match`:

```bash
sudo ls -la /etc/ssh/sshd_config.d/
sudo sshd -T
sudo grep -nE '^[[:space:]]*(Include|Match|AllowGroups|AllowUsers|DenyGroups|DenyUsers)' /etc/ssh/sshd_config
```

Создайте файл (если существует — предварительно сделайте резервную копию):

```bash
sudo nano /etc/ssh/sshd_config.d/00-hardening.conf
```

Первичная конфигурация для регистрации ключей по паролю:

```ini
PermitRootLogin no
PermitEmptyPasswords no
PubkeyAuthentication yes
PasswordAuthentication yes
KbdInteractiveAuthentication no
MaxAuthTries 3
LoginGraceTime 30
MaxSessions 5
X11Forwarding no
AllowAgentForwarding no
AllowTcpForwarding no
PermitTunnel no
AllowGroups ssh-users
StrictModes yes
LogLevel VERBOSE
```

Если парольный вход уже отключён, не включайте его ради регистрации ключа: используйте ручной способ из раздела 4.5. Если используется PAM/MFA, предварительно проверьте совместимость ограничений, особенно `KbdInteractiveAuthentication` и `AllowTcpForwarding`.

| Параметр | Назначение |
|---|---|
| `PermitRootLogin no` | Запрет прямого входа root |
| `AllowGroups` | Допуск только членов указанной группы |
| `MaxAuthTries` | Предел попыток аутентификации на соединение |
| `MaxSessions` | Предел сессий внутри одного соединения |
| `StrictModes` | Проверка прав и владельцев файлов пользователя |
| `LogLevel VERBOSE` | Подробное журналирование |

```bash
sudo sshd -t && sudo systemctl reload ssh
sudo sshd -T | grep -E 'allowgroups|passwordauthentication|pubkeyauthentication|permitrootlogin'
```

OpenSSH обычно использует первое полученное значение параметра; проверьте фактическую конфигурацию, а не только содержимое созданного файла. Для конкретного подключения с `Match` используйте `sshd -T -C user=admin01,host=client,addr=192.0.2.20`.

## 4. Копирование ключей с Windows

### 4.1. Поиск существующего ключа

```powershell
Get-ChildItem "$env:USERPROFILE\.ssh"
```

| Файл | Назначение |
|---|---|
| `id_rsa` / `id_ed25519` | Приватный ключ — остаётся у владельца |
| `id_rsa.pub` / `id_ed25519.pub` | Публичный ключ — передаётся на сервер |

Если ключа нет, владелец может создать его командой `ssh-keygen -t ed25519 -a 100`, указав парольную фразу. Не перезаписывайте существующие ключи.

```mermaid
flowchart LR
    A[Windows: приватный ключ] --> B[Остаётся у владельца]
    C[Windows: публичный ключ .pub] --> D[SSH или администратор]
    D --> E[Ubuntu: authorized_keys пользователя]
    E --> F[Проверка входа по ключу]
```

Перед первым соединением сверяйте отпечаток ключа сервера по доверенному каналу. На сервере, например: `sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`.

### 4.2. Из стандартного каталога Windows

```powershell
Get-Content -LiteralPath "$env:USERPROFILE\.ssh\id_rsa.pub" |
ssh admin01@192.0.2.10 'umask 077; mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
```

Для Ed25519 замените `id_rsa.pub` на `id_ed25519.pub`.

### 4.3. Из относительного каталога ./env

```powershell
Get-Location
Get-ChildItem .\env
Get-Content -LiteralPath ".\env\id_rsa.pub" |
ssh admin01@192.0.2.10 'umask 077; mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
```

В PowerShell также допустим путь `./env/id_rsa.pub`. Если ключ находится прямо в текущем каталоге, используйте `./id_rsa.pub`.

### 4.4. Из произвольной папки

```powershell
Get-Content -LiteralPath "C:\SSH\user_ssh\id_rsa.pub" |
ssh admin01@192.0.2.10 'umask 077; mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
```

Перед `C:\` символ `$` не нужен. Команды предполагают, что пользователь уже может аутентифицироваться на сервере. Оператор `>>` дописывает ключ, не удаляя предыдущие. Повторное выполнение может создать дубликат. Каждый ключ должен занимать отдельную строку; убедитесь, что предыдущая запись заканчивается переводом строки.

### 4.5. Ручная регистрация администратором

Если парольный вход отключён, на Windows:

```powershell
Get-Content -LiteralPath "C:\SSH\user_ssh\id_rsa.pub" | Set-Clipboard
```

На Ubuntu (пример предполагает стандартный домашний каталог и одноимённую основную группу):

```bash
getent passwd admin01
id admin01
sudo -u admin01 mkdir -p /home/admin01/.ssh
sudo -u admin01 chmod 700 /home/admin01/.ssh
sudo -u admin01 nano /home/admin01/.ssh/authorized_keys
sudo -u admin01 chmod 600 /home/admin01/.ssh/authorized_keys
sudo ls -ld /home/admin01/.ssh /home/admin01/.ssh/authorized_keys
```

Вставьте публичный ключ целиком на отдельной строке, сохранив другие записи. Если файл ранее создал root и пользователь не может его редактировать, исправьте владельца после проверки пути:

```bash
sudo chown admin01:admin01 /home/admin01/.ssh /home/admin01/.ssh/authorized_keys
```

## 5. Проверка подключения

На Windows — указывается приватный ключ без `.pub`:

```powershell
ssh -o IdentitiesOnly=yes -i "$env:USERPROFILE\.ssh\id_rsa" admin01@192.0.2.10
ssh -o IdentitiesOnly=yes -i ".\env\id_rsa" admin01@192.0.2.10
ssh -o IdentitiesOnly=yes -i "C:\SSH\user_ssh\id_rsa" admin01@192.0.2.10
```

Проверка исключительно по публичному ключу:

```powershell
ssh -o IdentitiesOnly=yes -o PreferredAuthentications=publickey -o PasswordAuthentication=no -i ".\env\id_rsa" admin01@192.0.2.10
```

Проверка отпечатка на Windows:

```powershell
ssh-keygen -lf ".\env\id_rsa.pub"
```

На Ubuntu:

```bash
sudo ssh-keygen -lf /home/admin01/.ssh/authorized_keys
sudo journalctl -u ssh | grep 'Accepted publickey'
```

Сопоставьте отпечаток с ключом пользователя. `IdentitiesOnly=yes` ограничивает предлагаемые клиентом ключи и помогает избежать лишних попыток аутентификации.

## 6. Отключение паролей

Только после проверки ключей всех необходимых пользователей измените параметры в `00-hardening.conf`:

```ini
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
AuthenticationMethods publickey
PermitRootLogin no
AuthorizedKeysFile .ssh/authorized_keys
```

Остальные параметры раздела 3 сохраните. Для инфраструктуры с SSH MFA требуется отдельная конфигурация; вход по ключу сам по себе не является MFA.

```bash
sudo sshd -t && sudo systemctl reload ssh
sudo sshd -T | grep -E 'pubkeyauthentication|passwordauthentication|kbdinteractiveauthentication|authenticationmethods|permitrootlogin|allowgroups'
```

Проверьте вход в новой сессии, не закрывая старую.

## 7. Настройка Fail2ban

### 7.1. Установка

```bash
sudo apt update
sudo apt install fail2ban python3-systemd -y
sudo nano /etc/fail2ban/jail.d/sshd.local
```

### 7.2. Конфигурация

Не редактируйте пакетный `jail.conf`. Пример локальной конфигурации:

```ini
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1
bantime = 3600
findtime = 600
maxretry = 5

[sshd]
enabled = true
port = 22
filter = sshd
backend = systemd
mode = normal
ignoreip = 127.0.0.1/8 ::1 192.0.2.20
```

Если действительно требуется исключить выделенную сеть управления, замените строку `ignoreip` в секции `[sshd]`:

```ini
ignoreip = 127.0.0.1/8 ::1 192.0.2.0/24
```

| Параметр | Назначение |
|---|---|
| `bantime` | 3600 секунд (1 час) |
| `findtime` | 600 секунд (10 минут) |
| `maxretry` | 5 учитываемых ошибок за интервал |
| `backend` | systemd journal |
| `mode` | normal |
| `ignoreip` | Исключения из блокировок |

`ignoreip` в `[sshd]` переопределяет значение `[DEFAULT]` для SSH. Исключение не даёт права входа и не отменяет аутентификацию. Предпочтительны отдельные доверенные адреса, а не целые пользовательские сети. Учитывайте фактический IP источника, видимый серверу после NAT/PAM.

```mermaid
flowchart TD
    A[Попытка SSH-аутентификации] --> B[systemd journal]
    B --> C[Фильтр sshd Fail2ban]
    C --> D{IP исключён?}
    D -- Да --> E[Без блокировки]
    D -- Нет --> F{Достигнут maxretry за findtime?}
    F -- Нет --> G[Продолжение мониторинга]
    F -- Да --> H[Блокировка IP на bantime]
```

### 7.3. Применение и проверка

```bash
sudo fail2ban-client -t
sudo systemctl enable --now fail2ban
sudo systemctl restart fail2ban
sudo systemctl status fail2ban --no-pager
sudo fail2ban-client status
sudo fail2ban-client status sshd
sudo fail2ban-client get sshd ignoreip
sudo fail2ban-client get sshd bantime
sudo fail2ban-client get sshd findtime
sudo fail2ban-client get sshd maxretry
```

Если проверка конфигурации завершилась ошибкой, не перезапускайте службу до исправления. Убедитесь, что jail получает реальные события SSH и применяет правила блокировки. При необходимости проведите контролируемый тест с отдельного не исключённого IP, имея доступ к консоли.

### 7.4. Управление блокировками

```bash
# Список заблокированных IP
sudo fail2ban-client status sshd
# Разблокировка конкретного IP
sudo fail2ban-client set sshd unbanip 192.0.2.20
# Ручная блокировка (пример отдельного тестового IP)
sudo fail2ban-client set sshd banip 192.0.2.30
# Временное исключение
sudo fail2ban-client set sshd addignoreip 192.0.2.20
sudo fail2ban-client set sshd delignoreip 192.0.2.20
```

Для постоянного изменения исключений отредактируйте `sshd.local`. Уже заблокированный адрес при необходимости разблокируйте отдельно.

Временное отключение защиты исключительно для диагностики:

```bash
sudo systemctl stop fail2ban
# После диагностики обязательно восстановить защиту:
sudo systemctl start fail2ban
```

## 8. Настройка Firewall

Если используется UFW:

```bash
sudo ufw status numbered
sudo ufw allow from 192.0.2.20 to any port 22 proto tcp
```

Для выделенной сети управления вместо отдельного IP:

```bash
sudo ufw allow from 192.0.2.0/24 to any port 22 proto tcp
```

Проверьте существующие общие разрешающие правила SSH и удалите лишние после проверки нового доступа (`sudo ufw delete НОМЕР_ПРАВИЛА`). Перед первым включением UFW согласуйте все необходимые входящие сервисы и действующие правила firewall. Не включайте его вслепую на продуктивном сервере.

## 9. Управление доступом

| Действие | Команда |
|---|---|
| Создать пользователя | `sudo adduser username` |
| Изменить пароль | `sudo passwd username` |
| Разрешить SSH | `sudo usermod -aG ssh-users username` |
| Отозвать SSH | `sudo gpasswd -d username ssh-users` |
| Предоставить sudo | `sudo usermod -aG sudo username` |
| Отозвать sudo | `sudo gpasswd -d username sudo` |
| Заблокировать пароль | `sudo passwd -l username` |
| Разблокировать пароль | `sudo passwd -u username` |
| Проверить группы | `id username` |
| Удалить пользователя | `sudo deluser username` |
| Удалить с домашним каталогом | `sudo deluser --remove-home username` |

Для отзыва конкретного ключа удалите соответствующую строку из `authorized_keys`. Перезапуск SSH не требуется. Блокировка пароля сама по себе не гарантирует запрет входа по ключу. Исключение из группы запрещает новые подключения при действующем `AllowGroups`, но не завершает текущие сессии.

Для немедленного отзыва доступа дополнительно завершите сессии и процессы пользователя после оценки влияния:

```bash
sudo pkill -TERM -u admin01
```

Команда затрагивает все процессы пользователя, включая фоновые задачи. При необходимости принудительное завершение выполняется с `-KILL`.

## 10. Диагностика и аудит

На Ubuntu:

```bash
sudo systemctl status ssh --no-pager
sudo sshd -t
sudo ss -tlnp | grep ':22'
sudo fail2ban-client status sshd
sudo fail2ban-client get sshd ignoreip
sudo ufw status
sudo journalctl -u ssh -n 50 --no-pager
sudo journalctl -u fail2ban -n 50 --no-pager
sudo tail -n 50 /var/log/fail2ban.log
```

Последняя команда применима, если Fail2ban пишет в данный файл.

На Windows:

```powershell
Test-NetConnection 192.0.2.10 -Port 22
ssh -vvv -o IdentitiesOnly=yes -i ".\env\id_rsa" admin01@192.0.2.10
```

| Ошибка | Возможная причина |
|---|---|
| `Connection timed out` | Маршрутизация, firewall, Fail2ban |
| `Connection refused` | Нет слушающего сервиса или активный отказ |
| `Permission denied (publickey)` | Ключ, права, группа или параметры SSH |
| `Too many authentication failures` | Клиент предлагает лишние ключи |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Изменился ключ сервера; проверить подлинность до изменения known_hosts |

Аудит:

```bash
sudo journalctl -u ssh -f
sudo journalctl -u ssh | grep 'Accepted'
sudo journalctl -u ssh | grep -E 'Failed|Invalid user|authentication failure'
sudo journalctl _COMM=sudo
sudo grep -E 'Ban |Unban ' /var/log/fail2ban.log
who
w
last -ai
```

Для корпоративного контура рекомендуется централизованный сбор событий SSH, sudo и Fail2ban в SIEM, а также контроль изменений `/etc/ssh/`, `/etc/fail2ban/`, `/etc/passwd`, `/etc/shadow`, `/etc/group`, `/etc/sudoers.d/` и `authorized_keys` пользователей.

```mermaid
flowchart LR
    A[Администратор] --> B[VPN + MFA]
    B --> C[PAM]
    C --> D[Firewall: TCP/22]
    D --> E[Ubuntu: OpenSSH + Fail2ban]
    E -. Журналы .-> F[SIEM]
    C -. Аудит .-> F
```

Целевая архитектура предполагает ограничение прямого доступа в обход PAM, индивидуальные учётные записи и регламентированный аварийный доступ.

## 11. Чек-лист приёмки

- [ ] OpenSSH установлен, порт прослушивается.
- [ ] Автозагрузка SSH или socket activation проверена.
- [ ] Созданы именные учётные записи.
- [ ] Права sudo предоставлены только необходимым пользователям.
- [ ] Доступ ограничен группой ssh-users.
- [ ] Публичные ключи зарегистрированы, права `.ssh` — 700, `authorized_keys` — 600.
- [ ] Отпечатки ключей проверены.
- [ ] Подключение по ключам проверено в новой сессии.
- [ ] Парольная аутентификация и прямой вход root запрещены.
- [ ] Ограничения перенаправления проверены на совместимость с PAM.
- [ ] Fail2ban запущен, jail sshd активен, исключения проверены.
- [ ] Проверены сетевые ограничения и контролируемая блокировка.
- [ ] Настроен сбор журналов и предусмотрен аварийный доступ.
- [ ] Приватные ключи не попали в репозиторий.

## 12. Защита репозитория GitHub

Если локальные ключи находятся в `env/` внутри репозитория, добавьте в `.gitignore`:

```gitignore
/env/
/.env
**/id_rsa
**/id_ed25519
**/id_ecdsa
**/id_dsa
*.pem
*.key
*.ppk
```

Это дополнительная мера, а не гарантия обнаружения всех секретов. `.gitignore` не удаляет уже отслеживаемые файлы или историю Git. Если приватный ключ был опубликован, считайте его скомпрометированным: отзовите его на серверах и выпустите новый.

## 13. Документация и ограничения

- [Ubuntu — OpenSSH Server](https://documentation.ubuntu.com/server/how-to/security/openssh-server/)
- [Ubuntu — User management](https://documentation.ubuntu.com/server/how-to/security/user-management/)
- [Ubuntu — Firewall](https://documentation.ubuntu.com/server/how-to/security/firewalls/)
- [OpenSSH — sshd_config](https://man.openbsd.org/sshd_config)
- [OpenSSH — ssh](https://man.openbsd.org/ssh)
- [Microsoft — OpenSSH key management](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_keymanagement)
- [Fail2ban — официальный репозиторий](https://github.com/fail2ban/fail2ban)
- [Fail2ban — jail.conf](https://github.com/fail2ban/fail2ban/blob/master/config/jail.conf)
- [RFC 5737 — IPv4 Address Blocks Reserved for Documentation](https://www.rfc-editor.org/rfc/rfc5737)

Конфигурация является базовой рекомендацией, а не обязательным регуляторным профилем. Команды не исполнялись на целевом сервере. Приоритеты конфигурации, версии пакетов, совместимость PAM/MFA и правила firewall необходимо проверить в конкретной инфраструктуре.
