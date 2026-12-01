# Диагностика

[← Главная](README.md)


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
## Другие случаи

- Retire.js: проверить `errors`, а не только `data`; см. [локальную базу](tests/07-frontend.md).
- Пустой Semgrep: проверить число `.paths.scanned`, правила, исключения, ошибки и отдельный каталог восстановленного кода.
- ZAP: проверить доступность разрешённого стенда из контейнера и права записи `/zap/wrk`; не использовать chmod 777.
- Не применять универсальное `|| true` для всех сканеров: сохранять код завершения и stderr.
