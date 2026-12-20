#!/usr/bin/env bash
# Один шаг до GitHub Pages: запусти этот скрипт в этой папке.
# Нужен установленный git и gh (gh.io), уже залогиненные.
set -e
REPO=atlas-relocation
OWNER=kivych

cd "$(dirname "$0")"

# 1. Создать репозиторий, если его нет
if ! gh repo view "$OWNER/$REPO" >/dev/null 2>&1; then
  echo "→ Создаю $OWNER/$REPO на GitHub"
  gh repo create "$OWNER/$REPO" --public \
    --description "Атлас переезда — 85 стран, 19 критериев" \
    --disable-issues --disable-wiki
fi

# 2. Инициализировать git локально
if [ ! -d .git ]; then
  git init -q -b main
  git config user.email "44975006+kivych@users.noreply.github.com"
  git config user.name "Ilya Kerbatov"
fi

# 3. Коммит
git add -A
git diff --cached --quiet || git commit -q -m "Atlas переезда v1.85 + сверка данных"

# 4. Пуш
git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/$OWNER/$REPO.git"
git push -u origin main

# 5. Включить Pages
echo "→ Включаю GitHub Pages"
gh api -X POST "repos/$OWNER/$REPO/pages" \
  -f source[branch]=main -f source[path]=/ 2>/dev/null \
  || echo "  (Pages уже включён или будет включён вручную в Settings → Pages)"

echo
echo "✓ Готово. Открой через 1-2 минуты:"
echo "  https://$OWNER.github.io/$REPO/"
