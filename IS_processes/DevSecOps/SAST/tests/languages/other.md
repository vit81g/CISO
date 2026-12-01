# Другие языки

[← SAST](../01-sast.md) · [Установка](../../installation/01-sast.md)

| Язык | Инструмент | Источник |
|---|---|---|
| PHP | Psalm Taint Analysis | [Документация](https://psalm.dev/docs/security_analysis/) |
| Ruby on Rails | Brakeman | [Документация](https://brakemanscanner.org/docs/) |
| .NET | Roslyn security analyzers, Semgrep | [Microsoft](https://learn.microsoft.com/dotnet/fundamentals/code-analysis/categories/security-warnings) |
| Rust | Clippy (линтер, не полноценный SAST) | [Документация](https://doc.rust-lang.org/clippy/) |
| Shell | ShellCheck | [Репозиторий](https://github.com/koalaman/shellcheck) |

```bash
brakeman -p "$PROJECT" -f json -o "$REPORTS/brakeman.json"
```

```bash
find "$PROJECT" -type f -name '*.sh' -not -path '*/.git/*' -print0 | xargs -0 -r shellcheck --format=gcc > "$REPORTS/shellcheck.txt"
```

Для Psalm, Roslyn и Clippy обычно необходимо подготовленное окружение/сборка. Не выполнять Composer, dotnet build или cargo clippy неизвестного проекта на доверенной машине: плагины, сборочные скрипты и proc-macro могут исполнять код. Настраивать отдельную sandbox. Semgrep использовать с подходящим локальным набором правил для языка; покрытие проверять по отчёту.
