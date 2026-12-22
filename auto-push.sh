#!/usr/bin/env bash
# Auto-push do README.md do CV-hub-mobile (Git Bash)
# Uso:  cd /c/Users/lpper/CV-hub-mobile && bash auto-push.sh
cd /c/Users/lpper/CV-hub-mobile || exit 1
ultimo=$(sha256sum README.md | cut -d' ' -f1)
echo "Vigiando README.md... (Ctrl+C para sair)"
while true; do
  sleep 10
  agora=$(sha256sum README.md | cut -d' ' -f1)
  if [ "$agora" != "$ultimo" ]; then
    git add README.md
    git commit -m "auto: $(date '+%Y-%m-%d %H:%M:%S')" || true
    git pull --rebase origin main || { git rebase --abort 2>/dev/null; git pull origin main; }
    git push origin main
    ultimo=$(sha256sum README.md | cut -d' ' -f1)
    echo "Push feito: $(date '+%H:%M:%S')"
  fi
done
