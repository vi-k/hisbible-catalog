#!/bin/bash
# Сверяет перед выкладкой, что сайт собран из того, что сейчас лежит в main.
# Повтор одной упавшей выкладки берёт старую сборку, и без сверки она вернула
# бы на сайт прежнюю политику.
#
# bash site/fresh.sh <коммит сборки>   — из корня репозитория, на вершине main
set -euo pipefail

if ! git diff --quiet "$1" HEAD -- site 'PRIVACY*.md' 'SUPPORT*.md' index/index.json; then
  echo "::error::main has changed since this site was built. Re-run all jobs, not only the failed one."
  exit 1
fi
