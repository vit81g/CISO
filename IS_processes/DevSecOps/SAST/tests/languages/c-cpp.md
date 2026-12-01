# C / C++

[← SAST](../01-sast.md) · [Установка](../../installation/01-sast.md)

```bash
cppcheck --enable=warning,style,performance,portability --xml --xml-version=2 "$PROJECT" 2> "$REPORTS/cppcheck.xml"
flawfinder --csv "$PROJECT" > "$REPORTS/flawfinder.csv"
```

Cppcheck — общий статический анализ, Flawfinder — эвристический поиск опасных конструкций. Для более точного анализа использовать проверенную базу `compile_commands.json` и Clang Static Analyzer в sandbox; сборка неизвестного кода может исполнять скрипты. Проверять границы буферов, lifetime, integer overflow, форматные строки и обработку ошибок.
