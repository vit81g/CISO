#!/usr/bin/env bash
# Source this file from Bash; no changes to the target.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  echo 'Выполните: source scripts/init-workspace.sh' >&2
  exit 1
fi
_appsec_init() {
  local input project work base guide
  guide=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P) || return 1
  read -r -p 'Введите путь к каталогу проекта: ' input || return 1
  [[ -n "$input" ]] || { echo 'Пустой путь' >&2; return 1; }
  project=$(realpath -e -- "$input") || return 1
  [[ -d "$project" && "$project" != / ]] || { echo 'Некорректный каталог' >&2; return 1; }
  read -r -p 'Введите каталог для рабочих данных (Enter = /tmp): ' base || return 1
  base=$(realpath -e -- "${base:-/tmp}") || return 1
  [[ -d "$base" && "$base/" != "$project/"* ]] || { echo 'Рабочая область должна быть вне проекта' >&2; return 1; }
  work=$(umask 077; mktemp -d -- "$base/appsec-XXXXXXXX") || return 1
  umask 077
  mkdir -p -- "$work/reports" "$work/extracted_sources" "$work/db" || return 1
  export GUIDE_ROOT="$guide" PROJECT="$project" WORK="$work" REPORTS="$work/reports" EXTRACTED="$work/extracted_sources"
  export PATH="$HOME/.local/bin:$PATH"
  printf 'PROJECT=%s\nWORK=%s\nREPORTS=%s\n' "$PROJECT" "$WORK" "$REPORTS"
  echo 'Для длительного хранения выбирайте защищённый постоянный каталог, а не /tmp.'
}
unset PROJECT WORK REPORTS EXTRACTED GUIDE_ROOT
_appsec_init
