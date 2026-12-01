# Инструкция по проверке безопасности дистрибутива приложения

**Назначение:** проверка стороннего ПО перед допуском в корпоративную инфраструктуру.  
**Среда:** Kali Linux / Debian / Ubuntu, Bash.  
**Объект:** распакованный дистрибутив (включая Node.js, JavaScript, TypeScript, конфигурации и контейнерные файлы).  
**Редакция:** 30.11.2026.

## 1. Порядок работы и меры безопасности

- Работать на выделенной машине анализа, с разрешения владельца ПО. Не запускать исследуемый сервис на рабочей станции.
- Не выполнять `npm install`, `npm ci`, скрипты сборки или другие команды из исследуемого проекта: они могут изменить файлы или исполнить сторонний код.
- Хранить оригинал дистрибутива неизменным. Отчёты и извлечённые исходники сохранять вне проекта.
- Не отключать проверку TLS при загрузке инструментов и баз. Использовать доверенный корпоративный CA.
- Отчёты могут содержать секреты, персональные данные и исходный код. Ограничить доступ; перед передачей обезличивать.
- Команды выполнять последовательно; ненулевой код завершения анализировать согласно документации инструмента. Отсутствие находок не доказывает безопасность.

## 2. Подготовка системы и установка инструментов

### 2.1. Базовые пакеты

```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg jq ripgrep python3 pipx \
  nodejs npm git openssl tree clamav clamav-freshclam
```

### 2.2. Trivy — SCA, секреты, конфигурации, SBOM

Для Debian/Ubuntu официальный репозиторий; на Kali проверить совместимость пакета или использовать официальный релиз для своей архитектуры.

```bash
curl -fsSL https://aquasecurity.github.io/trivy-repo/deb/public.key \
  | sudo gpg --dearmor -o /usr/share/keyrings/trivy.gpg
printf '%s\n' 'deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main' \
  | sudo tee /etc/apt/sources.list.d/trivy.list
sudo apt update
sudo apt install -y trivy
trivy --version
```

При необходимости скачать пакет из [официальных релизов](https://github.com/aquasecurity/trivy/releases), проверить контрольную сумму и установить через `sudo apt install ./ИМЯ_ПАКЕТА.deb`.

### 2.3. Gitleaks — поиск секретов

```bash
sudo apt install -y gitleaks
gitleaks version
gitleaks dir --help
```

Если пакет отсутствует или не поддерживает `dir` / `git`, использовать [официальные релизы Gitleaks](https://github.com/gitleaks/gitleaks/releases), проверить контрольную сумму, извлечь бинарный файл и установить его в `~/.local/bin` либо `/usr/local/bin`.

### 2.4. Semgrep — SAST

```bash
pipx install semgrep
pipx ensurepath
export PATH="$HOME/.local/bin:$PATH"
semgrep --version
```

### 2.5. Retire.js — клиентские JavaScript-библиотеки

Установить в пользовательский каталог, вне исследуемого проекта:

```bash
npm install --global --prefix "$HOME/.local" retire
export PATH="$HOME/.local/bin:$PATH"
retire --version
retire --help
```

Не использовать `sudo npm install -g`, если установка возможна без административных прав. Для повторяемости согласовать конкретную версию пакета (`retire@ВЕРСИЯ`).

### 2.6. ClamAV — антивирусная проверка

```bash
clamscan --version
sudo freshclam
```

Если `freshclam` сообщает о блокировке, проверить `systemctl status clamav-freshclam`: возможно, обновление выполняет штатная служба. Не запускать два обновления одновременно.

### 2.7. Дополнительные инструменты (опционально)

| Инструмент | Назначение | Установка |
|---|---|---|
| OSV-Scanner | Независимый SCA | [Официальные релизы и инструкция](https://google.github.io/osv-scanner/installation/) |
| Syft | SBOM | [Официальные релизы](https://github.com/anchore/syft/releases) |
| OWASP ZAP | DAST | `sudo apt install zaproxy` (Kali, при наличии пакета) |
| Burp Suite Community | Ручная проверка веб-приложения | `sudo apt install burpsuite` (Kali, при наличии пакета) |
| Nuclei | Шаблонные проверки работающего сервиса | `sudo apt install nuclei` (Kali, при наличии пакета) |
| tcpdump / Wireshark | Анализ сетевого трафика | `sudo apt install tcpdump wireshark` |
| strace / auditd | Анализ поведения | `sudo apt install strace auditd` |
| YARA | Поиск по утверждённым правилам | `sudo apt install yara` |

Для загружаемых бинарных файлов выбирать архитектуру (`uname -m`), проверять контрольные суммы и подписи, если предоставлены.

## 3. Выбор каталога и создание рабочей области

**Введите сами абсолютный или относительный путь к распакованному проекту.** Не нужно менять остальные команды.

В Kali при использовании zsh сначала запустите `bash`. Выполните следующий блок в одном терминале и используйте его для всех последующих команд.

```bash
read -r -p 'Введите путь к каталогу проекта: ' PROJECT
PROJECT=$(realpath -e -- "$PROJECT")
if [[ ! -d "$PROJECT" || "$PROJECT" == / ]]; then
  echo 'Некорректный каталог. Остановите работу и повторите выбор.'
else
  umask 077
  WORK=$(mktemp -d "$HOME/appsec-XXXXXXXX")
  REPORTS="$WORK/reports"
  EXTRACTED="$WORK/extracted_sources"
  mkdir -p "$REPORTS" "$EXTRACTED" "$WORK/db"
  export PROJECT WORK REPORTS EXTRACTED
  printf 'Проект: %s\nОтчёты: %s\n' "$PROJECT" "$REPORTS"
fi
```

Если путь некорректен, не продолжать. При необходимости проверить, что рабочий каталог не вложен в сканируемый проект (например, если выбран весь домашний каталог), и выбрать другой каталог проекта или рабочую область вне него. При открытии нового терминала повторно задать переменные с уже созданными путями.

### Инвентаризация

```bash
ls -lah "$PROJECT"
du -sh "$PROJECT"
tree -L 3 -I 'node_modules|.git' "$PROJECT" > "$REPORTS/tree.txt"
find "$PROJECT" -type f | awk -F. 'NF>1 {print tolower($NF)}' \
  | sort | uniq -c | sort -nr | head -40 > "$REPORTS/extensions.txt"
{
  date -Is
  trivy --version
  gitleaks version
  semgrep --version
  retire --version
  clamscan --version
} > "$REPORTS/tool-versions.txt" 2>&1
```

## 4. Trivy: анализ зависимостей и конфигураций

Trivy не является полноценным SAST-сканером. Уязвимости зависимостей (SCA) и ошибки собственного кода необходимо учитывать раздельно.

```bash
trivy fs --scanners vuln,secret,misconfig,license "$PROJECT"
```

Отдельные отчёты:

```bash
trivy fs --scanners vuln --severity HIGH,CRITICAL \
  --format table --output "$REPORTS/critical-high.txt" "$PROJECT"

trivy fs --scanners vuln --include-dev-deps \
  --format json --output "$REPORTS/vulnerabilities.json" "$PROJECT"

trivy fs --scanners secret \
  --format table --output "$REPORTS/secrets.txt" "$PROJECT"

trivy fs --scanners secret \
  --format json --output "$REPORTS/secrets.json" "$PROJECT"

trivy fs --scanners misconfig \
  --format table --output "$REPORTS/misconfig.txt" "$PROJECT"

trivy fs --scanners license \
  --format json --output "$REPORTS/licenses.json" "$PROJECT"

trivy fs --format cyclonedx \
  --output "$REPORTS/sbom.json" "$PROJECT"
```

### Анализ результатов

```bash
jq '[.Results[]?.Vulnerabilities[]?] | group_by(.Severity) | map({severity: .[0].Severity, count: length})' \
  "$REPORTS/vulnerabilities.json"
jq '[.Results[]?.Vulnerabilities[]?.VulnerabilityID] | unique | length' \
  "$REPORTS/vulnerabilities.json"
jq -r '.Results[]? | .Target as $f | .Secrets[]? | [$f,.RuleID,.Severity,.Title,.StartLine] | @tsv' \
  "$REPORTS/secrets.json"
```

Количество находок и уникальных CVE различается. `fixed` в отчёте означает наличие исправления, а не обновление исследуемого проекта. Для приоритизации проверять фактическое использование библиотек и доступность уязвимых функций. Отдельно учитывать зависимости разработки.

## 5. Gitleaks: поиск секретов

```bash
gitleaks dir "$PROJECT" --redact=100 \
  --report-format json --report-path "$REPORTS/gitleaks.json"
```

Если обнаружен Git-репозиторий, проверить также историю (не выполнять checkout, pull и другие операции изменения проекта):

```bash
if [[ -d "$PROJECT/.git" || -f "$PROJECT/.git" ]]; then
  gitleaks git "$PROJECT" --redact=100 \
    --report-format json --report-path "$REPORTS/gitleaks-history.json"
fi
```

Для старых версий при отсутствии команды `dir`:

```bash
gitleaks detect --source "$PROJECT" --no-git --redact \
  --report-format json --report-path "$REPORTS/gitleaks.json"
```

Код завершения 1 по умолчанию может означать обнаружение секретов. Проверять журнал и наличие корректного JSON. `--redact` не заменяет проверку содержимого отчёта перед передачей.

```bash
jq 'length' "$REPORTS/gitleaks.json"
jq -r '.[].RuleID' "$REPORTS/gitleaks.json" | sort | uniq -c | sort -nr
jq 'map({RuleID,Description,File,StartLine,EndLine,StartColumn,EndColumn,Entropy})' \
  "$REPORTS/gitleaks.json" > "$REPORTS/gitleaks-sanitized.json"
```

Правило `generic-api-key` обозначает потенциальный секрет, а не доказательство действительности ключа. Проверять контекст локально, не использовать обнаруженные секреты для входа в системы.

## 6. Semgrep: статический анализ исходного кода (SAST)

```bash
semgrep scan \
  --config p/javascript \
  --config p/typescript \
  --config p/owasp-top-ten \
  --config p/security-audit \
  --exclude node_modules \
  --metrics=off --json --output "$REPORTS/semgrep.json" \
  "$PROJECT" 2> "$REPORTS/semgrep-stderr.log"
```

Для изолированного анализа заранее загрузить и проверить правила на доверенной машине и указать `--config /путь/к/локальным/правилам`. `--metrics=off` отключает метрики, но не гарантирует отсутствие сетевого взаимодействия. При необходимости использовать `--disable-version-check` (проверить поддержку в `semgrep scan --help`).

```bash
jq '.results | length' "$REPORTS/semgrep.json"
jq -r '.results[].extra.severity' "$REPORTS/semgrep.json" | sort | uniq -c
jq -r '.results[].check_id' "$REPORTS/semgrep.json" | sort | uniq -c | sort -nr
jq '.errors' "$REPORTS/semgrep.json"
jq '.paths.scanned | length' "$REPORTS/semgrep.json"
jq -r '.results[] | [.extra.severity,.check_id,.path,.start.line] | @tsv' \
  "$REPORTS/semgrep.json" > "$REPORTS/semgrep-summary.tsv"
```

Проверить также журнал, пропущенные файлы, размер файлов и покрытие исходного кода. ERROR/WARNING Semgrep не эквивалентны CVSS. Примеры находок: отключение TLS-проверки, встроенный JWT-секрет, небезопасный postMessage, XSS, запуск контейнера от root.

## 7. Извлечение исходников из Source Map

Для скомпилированного frontend проверить наличие `.js.map`:

```bash
find "$PROJECT" -type f -name '*.js.map' -not -path '*/node_modules/*'
```

Извлечь `sourcesContent` в отдельную папку, сохраняя соответствие исходному пути в манифесте. Скрипт не выполняет код проекта, не использует исходные пути для записи и пропускает символические ссылки.

```bash
python3 - <<'PY'
import json, os, re
from pathlib import Path
root = Path(os.environ['PROJECT'])
out = Path(os.environ['EXTRACTED'])
manifest = []
for f in sorted(root.rglob('*.js.map')):
    if 'node_modules' in f.parts or f.is_symlink():
        continue
    try:
        data = json.loads(f.read_text(encoding='utf-8'))
        for name, content in zip(data.get('sources') or [], data.get('sourcesContent') or []):
            if not isinstance(name, str) or not isinstance(content, str) or not content:
                continue
            if 'node_modules' in name:
                continue
            base = re.sub(r'[^A-Za-z0-9_.-]', '_', Path(name).name)[:160] or 'source.js'
            target = out / f'{len(manifest)+1:06d}_{base}'
            target.write_text(content, encoding='utf-8')
            manifest.append({'map': str(f.relative_to(root)), 'source': name, 'output': target.name})
    except (OSError, ValueError, TypeError) as e:
        print(f'Ошибка: {f}: {type(e).__name__}')
Path(os.environ['REPORTS'], 'source-map-manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')
print(f'Извлечено файлов: {len(manifest)}')
PY
```

Скрипт рассчитан на обычные Source Map с `sourcesContent`, не на индексированные карты с `sections`. Повторный запуск лучше выполнять в новой пустой рабочей области.

```bash
find "$EXTRACTED" -type f -exec sha256sum {} + | awk '{print $1}' | sort -u | wc -l
semgrep scan --config p/javascript --config p/typescript --config p/security-audit \
  --metrics=off --json --output "$REPORTS/semgrep-frontend.json" "$EXTRACTED"
gitleaks dir "$EXTRACTED" --redact=100 --report-format json \
  --report-path "$REPORTS/gitleaks-frontend.json"
```

Извлечённый код может содержать сторонние библиотеки, дубликаты и секреты. Количество файлов не равно количеству уникальных исходников. Не публиковать рабочий каталог.

## 8. Retire.js: анализ клиентских библиотек

Введите сами каталог frontend (можно указать весь проект):

```bash
read -r -p 'Введите путь к frontend или всему проекту: ' FRONTEND
FRONTEND=$(realpath -e -- "$FRONTEND")
retire --path "$FRONTEND" --outputformat json \
  --outputpath "$REPORTS/retirejs.json"
jq '{version,errors,messages,findings:(.data|length)}' "$REPORTS/retirejs.json"
```

Если появляется `ECONNRESET` при загрузке базы, получить базу на доверенной машине, перенести её в рабочую область и использовать локальный файл. Для версии 6.1.2 в рассмотренном примере использовалась база `jsrepository-v5.json`:

```bash
curl -fL https://raw.githubusercontent.com/RetireJS/retire.js/master/repository/jsrepository-v5.json \
  -o "$WORK/db/jsrepository-v5.json"
jq -e 'type == "object"' "$WORK/db/jsrepository-v5.json" >/dev/null
retire --path "$FRONTEND" --jsrepo "$WORK/db/jsrepository-v5.json" \
  --outputformat json --outputpath "$REPORTS/retirejs.json"
```

При другой версии сверить имя и формат базы с документацией. Проверить успешность скачивания и свежесть базы. Пустой `data` при наличии `errors` не означает отсутствия уязвимостей.

## 9. ClamAV и дополнительные проверки

```bash
clamscan --recursive --infected --log="$REPORTS/clamav.txt" "$PROJECT"
cat "$REPORTS/clamav.txt"
```

Коды завершения ClamAV: 0 — заражений не обнаружено, 1 — обнаружены, 2 — ошибка. Проверить число обработанных файлов, ошибки и ограничения размера/архивов. Не использовать `--remove` или `--move` для оригинала.

Дополнительно — корпоративный антивирус, YARA с утверждёнными правилами:

```bash
read -r -p 'Введите путь к проверенному файлу правил YARA: ' YARA_RULES
yara -r "$YARA_RULES" "$PROJECT" > "$REPORTS/yara.txt"
```

OSV-Scanner 2.x (после установки; для закрытого проекта предпочтителен поддерживаемый offline-режим):

```bash
osv-scanner scan source --recursive --format json "$PROJECT" > "$REPORTS/osv-scanner.json"
```

При использовании сетевого режима согласовать передачу сведений о зависимостях. Результаты разных SCA не суммировать без дедупликации.

Syft (опционально):

```bash
syft "dir:$PROJECT" -o cyclonedx-json > "$REPORTS/syft-sbom.json"
```

## 10. Ручной поиск потенциально опасных конструкций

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

## 11. Инвентаризация сетевого взаимодействия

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

## 12. Ручная верификация секретов и ключей

### 12.1. Проверка корректности закрытых ключей без их вывода

```bash
read -r -p 'Введите путь к первому PEM-ключу: ' KEY1
read -r -p 'Введите путь ко второму PEM-ключу: ' KEY2
openssl pkey -in "$KEY1" -check -noout
openssl pkey -in "$KEY2" -check -noout
```

`Key is valid` означает структурную/криптографическую корректность ключа, но не подтверждает его применение или действительность сертификата.

### 12.2. Сравнение ключей по отпечаткам открытой части

```bash
( set -o pipefail; openssl pkey -in "$KEY1" -pubout -outform DER | sha256sum )
( set -o pipefail; openssl pkey -in "$KEY2" -pubout -outform DER | sha256sum )
```

Сравнивать только при успешном завершении обеих команд. Одинаковые отпечатки указывают на одну пару; разные — на разные пары.

### 12.3. Проверка сертификата и соответствия ключу

```bash
read -r -p 'Введите путь к сертификату PEM/CRT: ' CERT
openssl x509 -in "$CERT" -noout -subject -issuer -dates -ext subjectAltName
( set -o pipefail; openssl x509 -in "$CERT" -pubkey -noout | openssl pkey -pubin -outform DER | sha256sum )
```

Сравнить отпечаток с предыдущим результатом. Отсутствие сертификата в дистрибутиве не доказывает, что соответствующий ключ нигде не используется. Отдельно проверить файлы ACME `private_key.json` и настройки Certbot, не выводя их содержимое в отчёт.

### 12.4. Сравнение секретов в конфигурациях без раскрытия значений

Пример сравнивает выбранные строки целиком после удаления пробелов по краям; это не полноценный парсер YAML.

```bash
python3 - <<'PY'
from pathlib import Path
from itertools import combinations
values = []
while True:
    path = input('Введите путь к конфигурации (Enter — завершить): ').strip()
    if not path:
        break
    try:
        n = int(input('Введите номер строки: '))
        lines = Path(path).read_text(encoding='utf-8').splitlines()
        if not 1 <= n <= len(lines):
            raise ValueError('номер строки вне диапазона')
        values.append((path, n, lines[n-1].strip()))
    except (OSError, ValueError, IndexError) as e:
        print(f'Ошибка: {type(e).__name__}')
for (a, an, av), (b, bn, bv) in combinations(values, 2):
    print(f'{a}:{an} | {b}:{bn} | ' + ('IDENTICAL' if av == bv else 'DIFFERENT'))
PY
```

Для проверки срабатываний в Source Map изучить локально соответствующий исходник после извлечения по разделу 7. Не переносить действующие значения в отчёт. При обнаружении реальных секретов инициировать ротацию и проверку журналов использования, а также разделение секретов сред.

## 13. Диагностика распространённых ошибок

| Ошибка | Действие |
|---|---|
| `command not found` | Проверить установку и `PATH`: `command -v ИМЯ` |
| `no such file or directory` при записи | Проверить `echo "$REPORTS"` и `ls -ld "$REPORTS"`; создать каталог |
| `x509: certificate signed by unknown authority` | Проверить издателя сертификата, корпоративный CA и прокси |
| Retire.js `ECONNRESET` | Проверить сетевой доступ к базе; использовать локальную базу (раздел 8) |
| Semgrep — неполное покрытие | Проверить `.errors`, `.paths`, журнал, ограничения размеров, ignore-файлы |
| Gitleaks — код 1 | Проверить отчёт: это может означать наличие находок |
| Ripgrep — код 1 | Совпадений не найдено; код 2 означает ошибку |

### 13.1. TLS для Trivy

```bash
curl -v https://mirror.gcr.io/v2/
openssl s_client -connect mirror.gcr.io:443 -servername mirror.gcr.io </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates
```

HTTP 401/403 после успешного TLS может означать ограничения доступа к реестру, а не ошибку доверия. Проверить настройки прокси локально, не передавать возможные секреты из переменных окружения.

При наличии подтверждённого доверенного корпоративного CA:

```bash
read -r -p 'Введите путь к доверенному корпоративному CA (.crt): ' CA_FILE
sudo install -m 0644 "$CA_FILE" /usr/local/share/ca-certificates/corporate-ca.crt
sudo update-ca-certificates
```

При необходимости попробовать альтернативный официальный реестр:

```bash
trivy fs --download-db-only --db-repository ghcr.io/aquasecurity/trivy-db:2
trivy fs --db-repository ghcr.io/aquasecurity/trivy-db:2 --scanners vuln "$PROJECT"
```

Перед установкой CA подтвердить его отпечаток у ответственного администратора. Не применять `--insecure`, `curl -k` или отключение TLS-проверки как штатное решение.

## 14. Динамические проверки (после статического этапа)

Выполнять только в разрешённом изолированном тестовом контуре, с тестовыми данными и учётными записями. Не направлять активные сканеры на промышленный сервис без отдельного разрешения. Согласовать лимиты нагрузки и сценарии. Не запускать неизвестный дистрибутив до первичной оценки рисков.

### 14.1. OWASP ZAP / Burp Suite

Запуск GUI: `zaproxy` или `burpsuite` (в зависимости от установленного пакета). Указать адрес тестового приложения самостоятельно; настроить браузерный прокси, scope и тестовые учётные записи. Сначала пассивный анализ, затем согласованные активные проверки. Экспортировать отчёт через интерфейс инструмента в `$REPORTS`.

Проверять: доступ к API без авторизации, разделение ролей, доступ к объектам другого тестового пользователя, JWT, WebSocket, загрузку файлов, CORS, CSP, cookies и HTTP security headers. Автоматический сканер не заменяет ручную проверку бизнес-логики.

### 14.2. Nuclei

```bash
nuclei -version
nuclei -update-templates
read -r -p 'Введите URL разрешённого тестового сервиса: ' TARGET
read -r -p 'Введите путь к согласованным шаблонам Nuclei: ' TEMPLATES
nuclei -u "$TARGET" -t "$TEMPLATES" -rl 5 -c 2 \
  -jsonl -o "$REPORTS/nuclei.jsonl"
```

Не использовать неизвестные или непроверенные шаблоны. Ограничения частоты не гарантируют отсутствия влияния на сервис.

### 14.3. Сетевой мониторинг и наблюдение за поведением

На выделенной тестовой машине:

```bash
ss -lntup
read -r -p 'Введите сетевой интерфейс для захвата: ' IFACE
sudo tcpdump -i "$IFACE" -nn -w "$REPORTS/traffic.pcap"
```

Завершить захват Ctrl+C. Просмотреть PCAP в Wireshark; сопоставить соединения с согласованной матрицей. PCAP может содержать чувствительные данные. Ограничить доступ к файлу и использовать выделенный интерфейс тестового контура.

Для согласованного анализа запущенного тестового процесса:

```bash
read -r -p 'Введите PID тестового процесса: ' PID
sudo strace -f -e trace=network,file,process -p "$PID" -o "$REPORTS/strace.txt"
```

Завершить Ctrl+C. `strace` может влиять на работу процесса и раскрывать данные; применять только в тестовой среде. При необходимости использовать auditd по согласованной политике аудита.

## 15. Проверка полноты и подготовка заключения

```bash
ls -lah "$REPORTS"
```

| Отчёт | Проверить |
|---|---|
| critical-high.txt / vulnerabilities.json | Количество находок, уникальные CVE, версии, исправления |
| secrets.txt / secrets.json / gitleaks*.json | Секреты, дубликаты, ложные срабатывания, ротация |
| semgrep.json / semgrep-frontend.json | Правила, ошибки, охват, подтверждение по коду |
| retirejs.json | Ошибки загрузки базы, результаты анализа |
| clamav.txt | Число проверенных файлов, ошибки, заражения |
| misconfig.txt / container-check.txt | Применимость конфигурационных рисков |
| sbom.json | Полнота инвентаризации компонентов |
| auth-check.txt / filesystem-check.txt / cors-check.txt | Ручная верификация по исходному коду |
| network-files.txt / network-listeners.txt | Матрица взаимодействия, доступы |
| tls-check.txt / crypto-check.txt / sql-check.txt | Контекст и реальные последствия |
| Отчёты DAST и PCAP | Только при выполнении динамических проверок |

### Шаблон реестра

| ID | Описание | Источник / файл / строка | CWE/CVE | Статус | Приоритет | Требование | Ответственный / срок |
|---|---|---|---|---|---|---|---|
| SEC-001 | Введите сами | Введите сами | Введите сами | Требуется верификация | Введите сами | Введите сами | Введите сами |

Разделять подтверждённые нарушения, автоматические находки, гипотезы и ошибки сканирования. Не суммировать дубликаты из разных инструментов. Не приравнивать ERROR/WARNING к CVSS. При подтверждении раскрытых секретов — инициировать отзыв/ротацию и проверку журналов. После исправлений провести повторное сканирование. Решение о допуске принимать по совокупности рисков и результатов верификации.

### Чек-лист

- [ ] Инвентаризация и версии инструментов сохранены.
- [ ] SCA выполнен, база актуальна, результаты проверены.
- [ ] Secrets Scanning выполнен по файлам и, при наличии, Git-истории.
- [ ] SAST выполнен по собственному коду и восстановленному frontend.
- [ ] Retire.js выполнен без ошибок загрузки базы.
- [ ] Антивирусная проверка выполнена без необъяснённых ошибок.
- [ ] Конфигурации, криптография, авторизация, файлы и сетевые доступы проверены.
- [ ] Находки верифицированы; секреты ротированы при необходимости.
- [ ] DAST выполнен либо документирована причина отсутствия проверки.
- [ ] Сформирован реестр, согласованы сроки и повторная проверка.

## 16. Официальная документация

- Trivy: [установка](https://www.trivy.dev/docs/latest/getting-started/installation/), [filesystem](https://trivy.dev/docs/latest/target/filesystem/), [проект](https://github.com/aquasecurity/trivy).
- Gitleaks: [документация и релизы](https://github.com/gitleaks/gitleaks), [пакет Kali](https://www.kali.org/tools/gitleaks/).
- Semgrep: [CLI](https://semgrep.dev/docs/cli-reference), [проект](https://github.com/semgrep/semgrep).
- Retire.js: [документация](https://github.com/RetireJS/retire.js), [официальный сайт](https://retirejs.github.io/).
- Ripgrep: https://github.com/BurntSushi/ripgrep
- ClamAV: https://docs.clamav.net/
- OpenSSL: https://docs.openssl.org/3.5/man1/openssl-pkey/ и https://docs.openssl.org/3.5/man1/openssl-x509/
- OSV-Scanner: https://google.github.io/osv-scanner/
- Syft: https://github.com/anchore/syft
- OWASP ZAP: https://www.zaproxy.org/docs/
- Burp Suite: https://portswigger.net/burp/documentation
- Nuclei: https://docs.projectdiscovery.io/tools/nuclei/overview
- Wireshark: https://www.wireshark.org/docs/
- OWASP ASVS: https://owasp.org/projects/ASVS/
- OWASP Secrets Management: https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html
- MITRE CWE: https://cwe.mitre.org/

**Ограничения:** инструкция адаптирована из проведённой ранее проверки Node.js-дистрибутива. Реальные пути, адреса и секреты исключены. Команды предназначены для Bash; наличие пакетов и флагов зависит от версий инструментов. Установка и сканирование на целевой машине в рамках подготовки инструкции не выполнялись. Для других языков и форматов потребуются дополнительные специализированные проверки.
