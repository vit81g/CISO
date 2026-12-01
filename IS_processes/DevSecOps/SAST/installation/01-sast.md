# Установка SAST

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

## Python и универсальные сканеры

```bash
pipx install semgrep
pipx install bandit
pipx install ruff
export PATH="$HOME/.local/bin:$PATH"
semgrep --version
bandit --version
ruff --version
```

## Специализированные инструменты

```bash
sudo apt install -y cppcheck flawfinder shellcheck
```

Дополнительные инструменты устанавливаются по необходимости (версии и лицензии согласовать заранее):

| Инструмент | Установка / источник |
|---|---|
| Gosec | [Официальные релизы](https://github.com/securego/gosec/releases) или `go install github.com/securego/gosec/v2/cmd/gosec@latest` вне проекта; для повторяемости заменить latest на согласованную версию |
| Brakeman | `gem install --user-install brakeman` (Ruby/RubyGems); добавить каталог пользовательских gem-бинарников в PATH |
| SpotBugs + Find Security Bugs | [SpotBugs](https://spotbugs.github.io/) и [плагин](https://find-sec-bugs.github.io/); совместимые релизы CLI и JAR плагина |
| Bearer | [Официальные релизы](https://github.com/Bearer/bearer/releases); проверить поддерживаемые языки конкретной версии |
| Pysa | [Инструкция](https://pyre-check.org/docs/pysa-quickstart/); `pipx install pyre-check` для CLI, модели и окружение готовить отдельно |
| CodeQL | [CLI bundle](https://docs.github.com/en/code-security/codeql-cli); проверить право использования для закрытого кода |
| SonarQube | [Документация](https://docs.sonarsource.com/sonarqube-server/); отдельный сервер, проверить доступные правила и лицензию |

Не устанавливайте зависимости исследуемого проекта только ради SAST. Инструменты, требующие сборки или разрешения зависимостей, запускайте после проверки скриптов в отдельной sandbox.
