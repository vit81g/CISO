# Базовая среда

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg jq ripgrep python3 pipx git openssl tree file unzip
pipx ensurepath
export PATH="$HOME/.local/bin:$PATH"
```

При необходимости Node.js для Retire.js: `sudo apt install nodejs npm`. Проверить `node --version`, `npm --version` и требования версии Retire.js. Не запускать `npm install` в проверяемом репозитории. Для работы в Kali из zsh запустить `bash`.

Сетевой доступ машины анализа ограничьте обновлением утверждённых инструментов и баз. Для offline-режима подготовьте базы, правила, пакеты и контрольные суммы заранее. Системные доверенные CA добавляйте только по согласованию; см. [диагностику](../troubleshooting.md).
