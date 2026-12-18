# Разделение учётных записей: SSH → su - admin01

[Назад к инструкции SSH](README.md) · [Главная](../README.md)

## 1. Целевая модель

| Учётная запись | SSH | Права |
|---|---|---|
| user01 | Только по личному ключу | Обычный пользователь без административных групп |
| admin01 | Прямой SSH запрещён | Отдельная привилегированная учётная запись (sudo) |
| root | Прямой SSH запрещён | UID 0; команды через sudo при необходимости |

Имена и адреса условные. Для каждого администратора рекомендуется собственная пара обычной и административной учётных записей; не использовать общий пароль admin01 для нескольких сотрудников.

```mermaid
flowchart TD
    A["Windows: личный приватный ключ"] -->|"SSH publickey"| B["Ubuntu: user01"]
    B -->|"su - admin01: пароль admin01"| C["admin01: отдельная сессия"]
    C -->|"sudo: авторизация"| D["Команда с правами root"]
    C -->|"exit"| B
    B -->|"exit"| E["Завершение SSH"]
    F["Прямой SSH: admin01 / root"] --> G["Запрещено"]
```

SSH-ключ проверяет sshd, а su использует локальную политику PAM. Это не то же самое, что обязательная MFA в SSH. Знание пароля admin01 обычно позволяет перейти на неё и другим локальным пользователям, если PAM не ограничивает переход. Не выдавайте пароль неавторизованным лицам.

## 2. Создание учётных записей

Работайте от действующей учётной записи с sudo. Если пользователи существуют, не создавайте их повторно; сначала проверьте текущие группы, полномочия, состояние пароля и домашние каталоги.

```bash
sudo adduser user01
sudo adduser admin01
sudo groupadd -f ssh-users
sudo usermod -aG ssh-users user01
sudo usermod -aG sudo admin01
id user01
id admin01
sudo -l -U user01
sudo -l -U admin01
```

При необходимости установите пароль admin01 интерактивно:

```bash
sudo passwd admin01
sudo passwd -S admin01
```

Не передавайте пароль в командной строке. Не добавляйте user01 в sudo. Если там уже есть полномочия, после проверки и согласования отзовите ненужные (например, sudo gpasswd -d user01 sudo). Проверьте индивидуальные sudoers, группы docker/lxd и другие эквивалентные root привилегии. Само отсутствие группы sudo не гарантирует непривилегированный статус. Для admin01 пароль должен оставаться действующим для su; не блокируйте его.

## 3. Регистрация ключа только для user01

Если парольный SSH ещё разрешён, на Windows выполните одну из команд, используя личный публичный ключ:

```powershell
Get-Content -LiteralPath "$env:USERPROFILE\.ssh\id_rsa.pub" |
ssh user01@192.0.2.10 'umask 077; mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
```

Для ключа из ./env:

```powershell
Get-Content -LiteralPath ".\env\id_rsa.pub" |
ssh user01@192.0.2.10 'umask 077; mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
```

Из произвольной папки:

```powershell
Get-Content -LiteralPath "C:\SSH\user_ssh\id_rsa.pub" |
ssh user01@192.0.2.10 'umask 077; mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
```

При уже отключённых паролях примените ручную регистрацию из [раздела 4.5](README.md#45-ручная-регистрация-администратором), заменив admin01 на user01 в командах. Не включайте парольный SSH. Перед изменениями сделайте резервную копию authorized_keys, если он имеется. Не добавляйте приватный ключ в домашний каталог сервера.

## 4. Проверка перехода перед закрытием прямого SSH

Из Windows:

```powershell
ssh -o IdentitiesOnly=yes -o PreferredAuthentications=publickey -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no -i ".\env\id_rsa" user01@192.0.2.10
```

Внутри Ubuntu:

```bash
whoami
id
su - admin01
```

При стандартной локальной PAM-аутентификации из обычной учётной записи команда su запрашивает **пароль admin01**, а не user01 и не парольную фразу SSH-ключа. При вводе пароль не отображается. Знак "-" запускает login shell с окружением и домашним каталогом целевого пользователя.

После перехода:

```bash
whoami
id
pwd
sudo -l
sudo whoami
```

Ожидается: whoami = admin01, pwd = /home/admin01 при стандартном домашнем каталоге, sudo whoami = root при наличии разрешения. Переход su сам по себе не делает пользователя root. sudo по умолчанию запрашивает пароль текущего пользователя (здесь admin01), но это зависит от sudoers и кэша аутентификации.

Возврат:

```bash
exit
whoami
```

Результат: user01. Следующий exit закроет SSH.

## 5. Запрет прямого SSH для admin01

Только после проверки всей цепочки и подтверждения аварийного доступа через консоль. Если admin01 — действующий администратор, не блокируйте его до завершения проверки в отдельной сессии.

Выполните [раздел 6](README.md#6-отключение-паролей). В глобальной части 00-hardening.conf (до любого Match) добавьте:

```ini
DenyUsers admin01
```

Если DenyUsers уже существует, сохраните все необходимые существующие запреты. Для целевой модели дополнительно исключите admin01 из ssh-users, если он является её дополнительным участником:

```bash
id admin01
sudo gpasswd -d admin01 ssh-users
```

Если он не состоит в группе, команда удаления не требуется. Если ssh-users — основная группа, сначала отдельно согласуйте её изменение. DenyUsers не зависит от членства в ssh-users. Не устанавливайте admin01 shell /usr/sbin/nologin: он нужен для su - admin01.

Проверьте эффективные параметры отдельно для обоих пользователей:

```bash
sudo sshd -t
for u in user01 admin01; do
  sudo sshd -T -C "user=$u,host=client,addr=192.0.2.20,laddr=192.0.2.10,lport=22" |
    grep -E '^(allowgroups|denyusers|passwordauthentication|authenticationmethods|permitrootlogin) '
done
sudo sshd -t && sudo systemctl reload ssh
```

Замените адреса и имя клиента фактическими. Проверьте, что Match не меняет политику. DenyUsers блокирует прямой SSH, но не запрещает su внутри сессии и не завершает уже существующие соединения.

## 6. Приёмка

| Тест | Ожидаемый результат |
|---|---|
| SSH user01 с ключом | Вход разрешён |
| SSH user01 только по паролю | Отказ |
| Прямой SSH admin01 | Отказ даже при наличии действительного ключа |
| Прямой SSH root | Отказ |
| su - admin01 из user01 | Успех только при выполнении локальной PAM-политики |
| sudo whoami из admin01 | root при разрешении sudoers |
| sudo -l из user01 | Нет несогласованных полномочий |
| exit из admin01 | Возврат к user01 |

Не копируйте приватный ключ admin01 ради отрицательного теста. Если действующего ключа admin01 нет, подтвердите запрет по итоговой конфигурации и журналу попытки, а не утверждайте, что проверили вход с действительным ключом. Не выполняйте много неудачных попыток: Fail2ban может заблокировать IP.

## 7. Журналирование и контроль

```bash
sudo journalctl -u ssh --since "30 minutes ago" --no-pager
sudo journalctl _COMM=su --since "30 minutes ago" --no-pager
sudo journalctl _COMM=sudo --since "30 minutes ago" --no-pager
sudo grep -E 'sshd|su\[|sudo' /var/log/auth.log | tail -n 50
sudo ausearch -m USER_AUTH,USER_ACCT,USER_START,USER_END -ts recent -i
sudo ausearch -k privileged_commands -ts recent -i
```

auth.log должен существовать и наполняться (rsyslog); состав событий зависит от PAM, auditd и правил аудита. В Auditd проверяйте auid/loginuid и эффективный UID, чтобы установить первоначальную учётную запись. Для регистрации привилегированных команд используйте имеющийся профиль auditd; су-переход и sudo не гарантируют запись каждой введённой команды. Встроенные команды оболочки могут не вызывать execve. Маршрут local6 в существующем репозитории передаёт Auditd, а SSH/su/sudo из authpriv требуют отдельного согласованного маршрута.

См. [Logging and Audit](../02-Logging-and-Audit/README.md) и [KUMA](../04-SIEM-Integration/README.md).

## 8. Безопасность и альтернативный подход

- Для корпоративной эксплуатации вместо общей admin01 предпочтительны именные привилегированные учётные записи, хранение паролей в PAM и отзыв доступа при увольнении.
- su с паролем целевой записи не обеспечивает сам по себе ограничение по списку исходных пользователей. Если нужна привязка перехода к конкретному user01, используйте согласованную PAM-политику либо sudoers с адресным правилом. Не редактируйте PAM вслепую.
- Возможная альтернатива: sudo -iu admin01 с авторизацией по sudoers и паролем user01. Выдача права на полноценную оболочку admin01, который имеет полный sudo, фактически равносильна делегированию административного доступа; не следует считать user01 непривилегированным в такой схеме.
- Не используйте NOPASSWD, общие пароли и прямой вход root как способ устранения проблем с su.
- При отказе su проверьте passwd -S admin01, chage -l admin01, getent passwd admin01, существующие правила PAM и журнал. Не ослабляйте PAM без анализа. В аварийном случае восстановите исходный SSH-профиль через согласованный консольный доступ.

## Источники

- [Ubuntu su(1), 24.04 LTS](https://manpages.ubuntu.com/manpages/noble/man1/su.1.html)
- [OpenSSH sshd_config](https://man.openbsd.org/sshd_config)
- [Ubuntu OpenSSH](https://documentation.ubuntu.com/server/how-to/security/openssh-server/)
- [Sudoers manual](https://www.sudo.ws/docs/man/sudoers.man/)
- [Ubuntu user management](https://documentation.ubuntu.com/server/how-to/security/user-management/)
- [Linux auditctl](https://man7.org/linux/man-pages/man8/auditctl.8.html)

Конфигурация — шаблон. Перед внедрением проверьте доступы и совместимость с PAM/MFA, Fail2ban и KESL на тестовом узле.
