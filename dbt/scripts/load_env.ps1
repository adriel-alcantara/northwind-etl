# Carrega as variáveis do .env da raiz do repositório na sessão atual do PowerShell.
# Uso, a partir da pasta dbt: .\scripts\load_env.ps1

$arquivo = Join-Path $PSScriptRoot "..\..\.env"

if (-not (Test-Path $arquivo)) {
    Write-Error "Arquivo .env não encontrado. Copie o .env.example para .env e preencha as senhas."
    exit 1
}

Get-Content $arquivo | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]*)=(.*)$') {
        [System.Environment]::SetEnvironmentVariable($Matches[1].Trim(), $Matches[2].Trim(), "Process")
    }
}

Write-Host "Variáveis do .env carregadas nesta sessão do PowerShell." -ForegroundColor Green