# Ручная верификация

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)


Ripgrep в приведённых примерах выводит только пути или совпавшие конструкции с номерами строк. Это вспомогательная инвентаризация, а не доказательство уязвимости. Исключения `node_modules` и `.git` уменьшают шум; их содержимое исследуется отдельно.

### 10.1. Конфигурации и секреты

```bash
find "$PROJECT" -type d -name node_modules -prune -o -type f \( \
  -iname '.env*' -o -iname '*secret*' -o -iname '*credential*' \
  -o -iname '*config*' -o -iname '*.pem' -o -iname '*.key' \
  -o -iname '*.pfx' -o -iname '*.p12' -o -iname '*.jks' \
  -o -iname '*.crt' -o -iname '*.cer' -o -iname '.npmrc' \) -print \
  > "$REPORTS/secret-files.txt"

rg -l -i --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  -g '!**/package-lock.json' \
  '(password|passwd|pwd|secret|api[_-]?key|access[_-]?key|client[_-]?secret|private[_-]?key|token|credential)\s*["\x27]?\s*[:=]' \
  "$PROJECT" > "$REPORTS/secret-candidates.txt"

rg -l -i --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  '(mongodb(\+srv)?://|postgres(ql)?://|mysql://|mssql://|redis://|connectionstring|database_url|db_password)' \
  "$PROJECT" > "$REPORTS/database-connections.txt"

rg -l --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  -- '-----BEGIN ([A-Z0-9 ]+ )?PRIVATE KEY-----' "$PROJECT" \
  > "$REPORTS/private-key-files.txt"
```

### 10.2. Выполнение команд и динамического кода

```bash
rg -n -o --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  -g '*.{js,ts,jsx,tsx,mjs,cjs}' \
  'child_process|execSync\(|exec\(|spawn\(|spawnSync\(|execFile\(|eval\(|new Function\(' \
  "$PROJECT" > "$REPORTS/dangerous-functions.txt"
```

`exec()` может быть методом регулярного выражения, а не запуском системной команды. Проверять контекст и источник аргументов.

### 10.3. TLS и криптография

```bash
rg -n -o --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  'rejectUnauthorized\s*:\s*false|NODE_TLS_REJECT_UNAUTHORIZED|strictSSL\s*:\s*false' \
  "$PROJECT" > "$REPORTS/tls-check.txt"

rg -n -o -i --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  'createHash|createCipher|createDecipher|md5|sha1|des-ede|aes-128-ecb|Math\.random' \
  "$PROJECT" > "$REPORTS/crypto-check.txt"
```

Проверять назначение алгоритма и применимость: хеширование для контрольной суммы не тождественно хранению паролей.

### 10.4. Аутентификация и авторизация

```bash
rg -n -o -i --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  -g '!**/package-lock.json' \
  'jwt\.verify|jwt\.sign|jwt\.decode|jwt_secret|jwtSecret|secretOrKey|isAdmin|authorization|authenticate|passport|authGuard|requireAuth|bcrypt|argon2' \
  "$PROJECT" > "$REPORTS/auth-check.txt"
```

Проверять подпись, допустимые алгоритмы и срок действия JWT до принятия решений о доступе; разграничение ролей; проверку владельца объекта на сервере; обработку WebSocket-сессий. `jwt.decode()` сам по себе не проверяет подпись.

### 10.5. Файловая система и загрузка файлов

```bash
rg -n -o --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  'readFile|writeFile|createReadStream|createWriteStream|unlink|sendFile|multer|busboy|path\.join|path\.resolve|tar\.extract' \
  "$PROJECT" > "$REPORTS/filesystem-check.txt"
```

Проверять ограничения пути, авторизацию чтения и скачивания, разрешённые форматы и размеры файлов, обработку архивов, символических ссылок и права каталогов.

### 10.6. CORS, прокси и Docker

```bash
rg -n -o -i --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  'cors\(|Access-Control-Allow-Origin|trust proxy|X-Forwarded-For|credentials:\s*true' \
  "$PROJECT" > "$REPORTS/cors-check.txt"

rg -n -o --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  -g '*Dockerfile*' -g '*compose*.yml' -g '*compose*.yaml' \
  'USER\s+root|privileged:\s*true|/var/run/docker\.sock|network_mode:\s*host|cap_add|security_opt|volumes:' \
  "$PROJECT" > "$REPORTS/container-check.txt"
```

Проверить конечного пользователя контейнера, capabilities, монтирование хоста, доступ к Docker Socket, политику CORS и доверенные прокси.

### 10.7. SQL-скрипты и данные

```bash
rg -n -o -i --hidden --no-ignore -g '*.sql' -g '!**/.git/**' \
  'INSERT INTO|COPY\s|passport|password|argon2|bcrypt|CREATE ROLE|CREATE USER' \
  "$PROJECT" > "$REPORTS/sql-check.txt"
```

Наличие совпадений не доказывает наличие реальных персональных данных. Проверить локально, являются ли записи тестовыми, обезличенными или промышленными. Не передавать дампы и хеши паролей без согласования.
## Сетевые зависимости


```bash
rg -l --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  -g '!**/package-lock.json' \
  'https?://|wss?://|ldap[s]?://|mongodb://|postgresql://|redis://|amqp[s]?://' \
  "$PROJECT" > "$REPORTS/network-files.txt"

rg -n -o --hidden --no-ignore -g '!**/node_modules/**' -g '!**/.git/**' \
  -g '*.{js,ts,json,yaml,yml,conf}' \
  'listen\(|0\.0\.0\.0|localhost|127\.0\.0\.1|PORT|HOST|bindAddress' \
  "$PROJECT" > "$REPORTS/network-listeners.txt"
```

При анализе исключить шум от SVG, минифицированных библиотек, lock-файлов и шаблонов; определить фактические адреса и порты по конфигурациям, документации и динамической проверке.

Шаблон матрицы сетевых доступов:

| Источник | Назначение | Протокол | Порт | Обоснование | Подтверждено |
|---|---|---|---|---|---|
| Введите сами | Введите сами | Введите сами | Введите сами | Введите сами | Нет |
## Проверки логики

| Область | Что подтвердить |
|---|---|
| JWT | Подпись, допустимый алгоритм, issuer/audience, expiry; decode не равен verify |
| RBAC / BOLA | Проверка полномочий и принадлежности объекта на сервере |
| Файлы | Ограничение путей, размера, типа, доступа, безопасное хранение |
| TLS | Проверка цепочки, имени, доверенного CA; запрет обхода проверки |
| Секреты | Разделение сред, минимальные права, ротация, отсутствие в клиентском коде |
| SQL-дампы | Наличие реальных данных и хешей проверять локально, не передавать наружу |
| CORS | Разрешённые origin, credentials, серверный контроль доступа |

Не считать совпадение regex доказательством уязвимости. Записать файл, строку, поток данных, условие проявления, влияние и способ безопасной верификации. Не включать секреты в доказательства.
