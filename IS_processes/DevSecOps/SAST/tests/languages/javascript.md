# JavaScript / TypeScript

[← SAST](../01-sast.md) · [Установка](../../installation/01-sast.md)

```bash
semgrep scan --config p/javascript --config p/typescript --config p/security-audit --exclude node_modules --metrics=off --json --output "$REPORTS/semgrep-js.json" "$PROJECT"
```

Дополнительно после установки совместимой версии Bearer:

```bash
bearer scan "$PROJECT" --format json --output "$REPORTS/bearer.json"
```

Проверять JWT, middleware, XSS, SSRF, prototype pollution, TLS, CORS, загрузку файлов, WebSocket, вызовы child_process. ESLint Security — дополнительный инструмент, но конфигурация ESLint может быть исполняемым JS: не загружать конфиг неизвестного проекта вне sandbox. Собранный JS проверять отдельно: [Frontend](../07-frontend.md).
