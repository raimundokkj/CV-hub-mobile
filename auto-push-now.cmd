@echo off
cd /d C:\Users\lpper\CV-hub-mobile
git add -A
git commit -m "auto: %date% %time%"
git pull --rebase origin main
git push origin main
pause
