<#
  Pruebas del motor. Usan un claude falso y una carpeta temporal, así que no tocan tus cuentas
  y funcionan aunque en el PC no haya Claude Code ni ninguna sesión iniciada.

  Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\Probar-Motor.ps1
        Añade -Terminal para abrir además Windows Terminal de verdad con las cuentas de prueba.

  Guárdalo en UTF-8 con BOM.
#>
param([switch]$Terminal)

$ErrorActionPreference = 'Stop'
$app = Join-Path (Split-Path $PSScriptRoot -Parent) 'app'
$script:Bien = 0
$script:Mal = 0

function Test-Caso([string]$Nombre, [scriptblock]$Caso) {
    try { [void](& $Caso); Write-Host "  bien  $Nombre" -ForegroundColor Green; $script:Bien++ }
    catch { Write-Host "  MAL   $Nombre`n        $($_.Exception.Message)" -ForegroundColor Red; $script:Mal++ }
}

function Assert-Igual($Obtenido, $Esperado) {
    $a = @($Obtenido) -join ' | '
    $b = @($Esperado) -join ' | '
    if ($a -cne $b) { throw "Se esperaba «$b» y ha salido «$a»." }
}

function Assert-Falla([scriptblock]$Que, [string]$Diciendo) {
    $mensaje = ''
    try { [void](& $Que) } catch { $mensaje = $_.Exception.Message }
    if (-not $mensaje) { throw 'Tenía que dar un error y no lo ha dado.' }
    if ($mensaje -notlike "*$Diciendo*") { throw "El error tenía que decir «$Diciendo» y dice «$mensaje»." }
}

function Write-Texto([string]$Ruta, [string]$Texto) {
    [void][IO.Directory]::CreateDirectory((Split-Path $Ruta -Parent))
    [IO.File]::WriteAllText($Ruta, $Texto, (New-Object Text.UTF8Encoding $false))
}

function Read-Texto([string]$Ruta) { [IO.File]::ReadAllText($Ruta, [Text.Encoding]::UTF8) }

# Lo que apuntó el claude falso al abrirse: sus variables y su carpeta.
function Read-Entorno([string]$Sitio) {
    $variables = @{}
    foreach ($linea in (Read-Texto "$Sitio\entorno.txt") -split "`r?`n") {
        if ($linea -match '^([^=]+)=(.*)$') { $variables[$Matches[1]] = $Matches[2] }
    }
    @{ Variables = $variables; Carpeta = (Read-Texto "$Sitio\carpeta.txt").Trim() }
}


# --- Preparación ----------------------------------------------------------------

# Una ruta incómoda a propósito: espacios, ñ, tilde y &.
$base = Join-Path ([IO.Path]::GetTempPath()) "moreclaudes ñandú & co $([guid]::NewGuid().ToString('N').Substring(0, 6))"
$perfil = "$base\perfil"
$falso = "$base\falso"
$config1 = "$perfil\.claude"
$config2 = "$perfil\.claude-cuentas\cuenta2\claude"
$trabajo1 = "$base\Proyecto uno"
$trabajo2 = "$base\Año nuevo; dos"
foreach ($carpeta in $config1, $config2, "$falso\normal", $trabajo1, $trabajo2) { [void][IO.Directory]::CreateDirectory($carpeta) }

# El claude falso: dice su versión, da el estado de la cuenta y, al abrirse, apunta lo que ha recibido.
[IO.File]::WriteAllText("$falso\claude.cmd", (@'
@echo off
chcp 65001 >nul
set "SITIO=%CLAUDE_CONFIG_DIR%"
if not defined SITIO set "SITIO=%~dp0normal"
if "%~1"=="--version" goto version
if "%~1"=="auth" goto estado
set > "%SITIO%\entorno.txt"
cd > "%SITIO%\carpeta.txt"
exit /b 0
:version
echo 9.9.9 (Claude Code)
exit /b 0
:estado
if exist "%SITIO%\estado.json" type "%SITIO%\estado.json"
exit /b 0
'@ -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)

function Set-Estado([string]$Sitio, [string]$Correo, [string]$Carpeta) {
    Write-Texto "$Sitio\estado.json" (@{ loggedIn = [bool]$Correo; authMethod = 'claude.ai'; email = $Correo; orgId = "org-$Correo"; subscriptionType = 'max'; configDirectory = $Carpeta } | ConvertTo-Json)
}

function Reset-Cuentas {
    Write-Texto $env:MORECLAUDES_CONFIG (@{
        version = 1; rutaClaude = "$falso\claude.cmd"; cuentas = @(
            @{ id = 'cuenta1'; nombre = 'Personal'; color = '#D97757'; carpetaConfig = ''; carpetaTrabajo = $trabajo1 }
            @{ id = 'cuenta2'; nombre = 'Trabajo; "Ñu" & más'; color = '#5B8DEF'; carpetaConfig = '%USERPROFILE%\.claude-cuentas\cuenta2\claude'; carpetaTrabajo = $trabajo2 }
        )
    } | ConvertTo-Json -Depth 4)
    Set-Estado "$falso\normal" 'ana@example.com' $config1
    Set-Estado $config2 'ana.trabajo@example.com' $config2
}

# Variables que no deben llegar nunca a una cuenta, como si la app se abriera desde otra sesión.
$ajenas = @{
    ANTHROPIC_API_KEY = 'clave-falsa'; ANTHROPIC_AUTH_TOKEN = 'token-falso'; ANTHROPIC_BASE_URL = 'http://localhost:1'
    CLAUDE_CODE_OAUTH_TOKEN = 'token-falso'; CLAUDE_CODE_SESSION_ID = 'otra-sesion'; CLAUDECODE = '1'
    CLAUDE_CONFIG_DIR = "$base\de otra cuenta"
}

$antes = @{ USERPROFILE = $env:USERPROFILE; MORECLAUDES_CONFIG = $env:MORECLAUDES_CONFIG }
foreach ($nombre in $ajenas.Keys) { $antes[$nombre] = [Environment]::GetEnvironmentVariable($nombre) }

try {
    $env:USERPROFILE = $perfil
    $env:MORECLAUDES_CONFIG = "$base\cuentas.json"
    foreach ($nombre in $ajenas.Keys) { [Environment]::SetEnvironmentVariable($nombre, $ajenas[$nombre]) }
    Import-Module "$app\Motor.psm1" -Force -DisableNameChecking

    Write-Host "`nLista de cuentas"

    Test-Caso 'sin cuentas.json salen las dos de siempre, en la app' {
        Assert-Igual (Get-Cuentas).Id 'cuenta1', 'cuenta2'
        Assert-Igual (Get-Cuentas).EsNormal $true, $false
        Assert-Igual (Get-Modo) 'app'
    }
    Reset-Cuentas
    Test-Caso 'las rutas salen completas y cada cuenta tiene su carpeta' {
        $c = Get-Cuentas
        Assert-Igual $c[0].CarpetaConfig ''
        Assert-Igual $c[1].CarpetaConfig $config2
        Assert-Igual $c[1].CarpetaEscritorio "$perfil\.claude-cuentas\cuenta2\escritorio"
    }
    Test-Caso 'un nombre con tildes, comillas y signos se guarda y se lee igual' {
        $raro = 'Año "ñu" & cía; 100 % \ fin'
        Assert-Igual (Set-Cuenta -Id cuenta2 -Nombre "  $raro  ").Nombre $raro
        Assert-Igual (Get-Cuentas)[1].Nombre $raro
    }
    Test-Caso 'las rutas del perfil se guardan con %USERPROFILE%' {
        [void](Set-Cuenta -Id cuenta1 -CarpetaTrabajo "$perfil\.claude\")
        Assert-Igual ((Read-Texto $env:MORECLAUDES_CONFIG | ConvertFrom-Json).cuentas[0].carpetaTrabajo) '%USERPROFILE%\.claude'
        Assert-Igual (Get-Cuentas)[0].CarpetaTrabajo $config1
    }
    Test-Caso 'rechaza nombres vacíos, colores raros y carpetas que no existen' {
        $antesDe = Read-Texto $env:MORECLAUDES_CONFIG
        Assert-Falla { Set-Cuenta -Id cuenta1 -Nombre '   ' } 'Escribe un nombre'
        Assert-Falla { Set-Cuenta -Id cuenta1 -Color 'rojo' } 'no vale'
        Assert-Falla { Set-Cuenta -Id cuenta1 -CarpetaTrabajo "$base\no está" } 'no existe'
        Assert-Falla { Set-Cuenta -Id cuenta9 -Nombre 'X' } 'Ya no hay'
        Assert-Igual (Read-Texto $env:MORECLAUDES_CONFIG) $antesDe
    }
    Test-Caso 'añadir da un id y una carpeta nuevos, y quitar no borra datos' {
        [void][IO.Directory]::CreateDirectory("$perfil\.claude-cuentas\cuenta3")   # restos de una cuenta quitada
        $nueva = Add-Cuenta -Nombre 'Tercera'
        Assert-Igual $nueva.Id 'cuenta4'
        Assert-Igual $nueva.CarpetaConfig "$perfil\.claude-cuentas\cuenta4\claude"
        Remove-Cuenta -Id cuenta2
        Assert-Igual (Get-Cuentas).Id 'cuenta1', 'cuenta4'
        if (-not (Test-Path -LiteralPath $config2)) { throw 'Ha borrado la carpeta de la cuenta.' }
    }
    Test-Caso 'recuerda si se abre en la app o en la terminal' {
        Set-Modo terminal
        Assert-Igual (Get-Modo) 'terminal'
        Set-Modo app
        Assert-Igual (Get-Modo) 'app'
        Assert-Igual @(Get-Cuentas).Count 2
    }
    Test-Caso 'un cuentas.json estropeado se explica y no se toca' {
        Write-Texto $env:MORECLAUDES_CONFIG '{ "cuentas": [ {'
        Assert-Falla { Get-Cuentas } 'mal escrito'
        Assert-Falla { Add-Cuenta -Nombre 'X' } 'mal escrito'
        Assert-Igual (Read-Texto $env:MORECLAUDES_CONFIG) '{ "cuentas": [ {'
    }

    Write-Host "`nSesiones"
    Reset-Cuentas

    Test-Caso 'encuentra el Claude indicado en cuentas.json' {
        $c = Find-Claude
        Assert-Igual $c.Ruta "$falso\claude.cmd"
        Assert-Igual $c.Version '9.9.9'
    }
    Test-Caso 'cada cuenta responde con su propia sesión' {
        $e = 'cuenta1', 'cuenta2' | ForEach-Object { Get-EstadoCuenta $_ }
        Assert-Igual $e.Correo 'ana@example.com', 'ana.trabajo@example.com'
        Assert-Igual $e.Plan 'Max', 'Max'
    }
    Test-Caso 'sin sesión lo dice, y si Claude mira otra carpeta da error' {
        Set-Estado $config2 '' $config2
        Assert-Igual (Get-EstadoCuenta cuenta2).Iniciada $false
        Set-Estado $config2 'ana@example.com' $config1
        Assert-Falla { Get-EstadoCuenta cuenta2 } 'debería usar la carpeta'
        Reset-Cuentas
    }
    Test-Caso 'avisa de carpeta de trabajo repetida, de sesión repetida y de datos dentro de la app' {
        [void](Set-Cuenta -Id cuenta2 -CarpetaTrabajo $trabajo1)
        if (-not (@(Get-Avisos) -like '*misma carpeta*')) { throw 'No avisa de la carpeta repetida.' }
        if (@(Get-Avisos -Modo app)) { throw 'En la app no debería avisar de la carpeta de trabajo.' }
        $e = [pscustomobject]@{ Id = 'cuenta1'; Iniciada = $true; Correo = 'a@example.com'; Organizacion = 'o' }
        $f = [pscustomobject]@{ Id = 'cuenta2'; Iniciada = $true; Correo = 'a@example.com'; Organizacion = 'o' }
        if (-not (@(Get-Avisos -Estados $e, $f) -like '*misma cuenta de Claude*')) { throw 'No avisa de la sesión repetida.' }
        $datos = Read-Texto $env:MORECLAUDES_CONFIG | ConvertFrom-Json
        $datos.cuentas[1].carpetaConfig = "$(Split-Path $app -Parent)\datos"
        Write-Texto $env:MORECLAUDES_CONFIG ($datos | ConvertTo-Json -Depth 4)
        if (-not (@(Get-Avisos -Modo app) -like '*dentro de la carpeta de la app*')) { throw 'No avisa de los datos dentro de la app.' }
        Reset-Cuentas
    }

    Write-Host "`nAbrir cada cuenta"

    function Assert-Apertura([string]$Sitio, [string]$Config, [string]$Trabajo) {
        $e = Read-Entorno $Sitio
        Assert-Igual "$($e.Variables['CLAUDE_CONFIG_DIR'])" $Config
        Assert-Igual $e.Carpeta $Trabajo
        $coladas = @($ajenas.Keys | Where-Object { $_ -ne 'CLAUDE_CONFIG_DIR' -and $e.Variables.ContainsKey($_) })
        if ($coladas) { throw "Se han colado variables de otra cuenta: $($coladas -join ', ')." }
    }
    function Clear-Apertura {
        Remove-Item -LiteralPath "$falso\normal\entorno.txt", "$falso\normal\carpeta.txt", "$config2\entorno.txt", "$config2\carpeta.txt" -ErrorAction SilentlyContinue
    }

    foreach ($cual in @{ Id = 'cuenta1'; Sitio = "$falso\normal"; Config = ''; Trabajo = $trabajo1 }, @{ Id = 'cuenta2'; Sitio = $config2; Config = $config2; Trabajo = $trabajo2 }) {
        Test-Caso "$($cual.Id) recibe su carpeta y nada de otra cuenta" {
            Clear-Apertura
            $salida = '' | powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$app\Sesion.ps1" -Id $cual.Id -Config $env:MORECLAUDES_CONFIG
            if ($LASTEXITCODE -ne 0) { throw "Sesion.ps1 ha terminado con el código $LASTEXITCODE. $($salida -join ' ')" }
            Assert-Apertura $cual.Sitio $cual.Config $cual.Trabajo
        }
    }

    if ($Terminal) {
        Test-Caso 'Windows Terminal abre las dos a la vez, cada una con lo suyo' {
            Clear-Apertura
            Start-TodasLasCuentas
            $limite = (Get-Date).AddSeconds(40)
            while (-not ((Test-Path -LiteralPath "$falso\normal\carpeta.txt") -and (Test-Path -LiteralPath "$config2\carpeta.txt"))) {
                if ((Get-Date) -gt $limite) { throw 'Pasados 40 segundos no se han abierto las dos.' }
                Start-Sleep -Milliseconds 300
            }
            Start-Sleep -Seconds 1
            Assert-Apertura "$falso\normal" '' $trabajo1
            Assert-Apertura $config2 $config2 $trabajo2
        }
    }
}
finally {
    foreach ($nombre in $antes.Keys) { [Environment]::SetEnvironmentVariable($nombre, $antes[$nombre]) }
    Remove-Module Motor -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "`n$($script:Bien) bien, $($script:Mal) mal`n"
if ($script:Mal) { exit 1 }
