# Auto-push do gakuran.lua do CV-hub-mobile (PowerShell)
# Uso:  powershell -ExecutionPolicy Bypass -File C:\Users\lpper\CV-hub-mobile\auto-push.ps1
Set-Location -LiteralPath "C:\Users\lpper\CV-hub-mobile"
$env:GIT_TERMINAL_PROMPT = "0"
$ultimo = (Get-FileHash gakuran.lua -Algorithm SHA256).Hash
Write-Host "Vigiando gakuran.lua... (Ctrl+C para sair)"
while ($true) {
    Start-Sleep -Seconds 10
    $agora = (Get-FileHash gakuran.lua -Algorithm SHA256).Hash
    if ($agora -ne $ultimo) {
        git add gakuran.lua
        git commit -m "auto: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        git pull --rebase origin main
        if ($LASTEXITCODE -ne 0) { git rebase --abort; git pull origin main }
        git push origin main
        $ultimo = (Get-FileHash gakuran.lua -Algorithm SHA256).Hash
        Write-Host "Push feito: $(Get-Date -Format 'HH:mm:ss')"
    }
}
