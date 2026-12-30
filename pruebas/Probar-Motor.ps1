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
if "%~2"=="/usage" goto uso
set > "%SITIO%\entorno.txt"
cd > "%SITIO%\carpeta.txt"
exit /b 0
:version
echo 9.9.9 (Claude Code)
exit /b 0
:estado
if exist "%SITIO%\estado.json" type "%SITIO%\estado.json"
exit /b 0
:uso
if exist "%SITIO%\uso.txt" type "%SITIO%\uso.txt"
if not exist "%SITIO%\apunte.json" exit /b 0
copy /y "%SITIO%\apunte.json" "%SITIO%\.claude.json" >nul
ping -n 40 127.0.0.1 >nul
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

$antes = @{ USERPROFILE = $env:USERPROFILE; APPDATA = $env:APPDATA; LOCALAPPDATA = $env:LOCALAPPDATA; MORECLAUDES_IDIOMA = $env:MORECLAUDES_IDIOMA; MORECLAUDES_CONFIG = $env:MORECLAUDES_CONFIG; MORECLAUDES_GITHUB = $env:MORECLAUDES_GITHUB }
foreach ($nombre in $ajenas.Keys) { $antes[$nombre] = [Environment]::GetEnvironmentVariable($nombre) }

try {
    $env:USERPROFILE = $perfil
    $env:APPDATA = "$perfil\AppData\Roaming"
    $env:LOCALAPPDATA = "$perfil\AppData\Local"
    $env:MORECLAUDES_CONFIG = "$base\cuentas.json"
    $env:MORECLAUDES_GITHUB = "$base\github.html"
    foreach ($nombre in $ajenas.Keys) { [Environment]::SetEnvironmentVariable($nombre, $ajenas[$nombre]) }
    $env:MORECLAUDES_IDIOMA = 'es'
    Import-Module "$app\Idioma.psm1", "$app\Motor.psm1", "$app\Escritorio.psm1" -Force -DisableNameChecking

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

    Write-Host "`nIdiomas"

    Test-Caso 'recuerda el idioma, y un archivo antiguo sigue en español' {
        Reset-Cuentas
        Assert-Igual (Get-Idioma) 'es'
        Set-Idioma en
        Set-Modo app
        Assert-Igual (Get-Idioma) 'en'
        $env:MORECLAUDES_IDIOMA = 'en'
        Assert-Falla { Set-Cuenta -Id cuenta1 -Nombre '   ' } 'Enter a name'
        $env:MORECLAUDES_IDIOMA = 'es'
        Assert-Falla { Set-Cuenta -Id cuenta1 -Nombre '   ' } 'Escribe un nombre'
    }
    Test-Caso 'todos los textos están en inglés y con los mismos huecos' {
        $ingles = & (Get-Module Idioma) { $script:Ingles }
        $faltan = New-Object Collections.ArrayList
        foreach ($archivo in Get-ChildItem "$app\*.ps*1") {
            $arbol = [Management.Automation.Language.Parser]::ParseFile($archivo.FullName, [ref]$null, [ref]$null)
            foreach ($orden in $arbol.FindAll({ param($a) $a -is [Management.Automation.Language.CommandAst] -and $a.GetCommandName() -ceq 'T' }, $true)) {
                $texto = $orden.CommandElements[1]
                if ($texto -is [Management.Automation.Language.StringConstantExpressionAst] -and -not $ingles.ContainsKey($texto.Value)) { [void]$faltan.Add($texto.Value) }
            }
        }
        [xml]$xaml = Read-Texto "$app\Interfaz.xaml"
        foreach ($a in $xaml.SelectNodes("//@Text | //@Content | //@Header | //@ToolTip | //@*[name()='AutomationProperties.Name']")) {
            if ($a.Value -cmatch '[a-z]{2}' -and $a.Value -notmatch '^\{' -and $a.Value -notin 'Terminal', 'English', 'Español' -and -not $ingles.ContainsKey($a.Value)) { [void]$faltan.Add($a.Value) }
        }
        if ($faltan.Count) { throw "Faltan en Idioma.psm1: $($faltan -join ' | ')" }
        foreach ($texto in $ingles.Keys) {
            $huecos = foreach ($t in $texto, $ingles[$texto]) { @([regex]::Matches($t, '\{\d\}').Value | Sort-Object) -join ' ' }
            if ($huecos[0] -ne $huecos[1]) { throw "No coinciden los huecos de «$texto»." }
        }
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

    Write-Host "`nUso del plan"

    function Set-Uso([string]$Carpeta, [object[]]$Muestras) {
        # Cada muestra: horas que hace, % de la sesión y % de la semana.
        $lista = foreach ($m in $Muestras) {
            @{ t = [DateTimeOffset]::Now.AddHours(-$m[0]).ToUnixTimeMilliseconds(); org = 'o'; u = @{ fh = $m[1]; sd = $m[2] } }
        }
        Write-Texto "$Carpeta\plan-usage-history.json" (@{ version = 2; samples = @($lista) } | ConvertTo-Json -Depth 5)
    }
    $datos2 = "$perfil\.claude-cuentas\cuenta2\escritorio"

    Test-Caso 'cada cuenta da su último uso, también si es cero' {
        Set-Uso "$env:APPDATA\Claude" @(@(3, 80, 10), @(1, 0, 12))
        Set-Uso $datos2 @(, @(0.1, 93, 13))
        $u = Get-UsoEscritorio
        Assert-Igual $u.Sesion, $u.Semana 0, 12
        $u = Get-UsoEscritorio -CarpetaDatos $datos2
        Assert-Igual $u.Sesion, $u.Semana 93, 13
    }
    Test-Caso 'un dato viejo no se da por bueno' {
        Set-Uso $datos2 @(, @(6, 93, 13))
        $u = Get-UsoEscritorio -CarpetaDatos $datos2
        Assert-Igual ($null -eq $u.Sesion), $u.Semana $true, 13
        Set-Uso $datos2 @(, @(200, 93, 13))
        Assert-Igual ($null -eq (Get-UsoEscritorio -CarpetaDatos $datos2).Semana) $true
    }
    Test-Caso 'sin archivo, o estropeado, no hay uso ni error' {
        Write-Texto "$datos2\plan-usage-history.json" '{ "samples": ['
        Assert-Igual @(Get-UsoEscritorio -CarpetaDatos $datos2).Count 0
        Assert-Igual @(Get-UsoEscritorio -CarpetaDatos "$base\no está").Count 0
    }

    function Get-Perdido { (Get-FichaEscritorio -CarpetaDatos $datos2 -CarpetaConfig $config2).UsoPerdido }
    Test-Caso 'si Claude cambia el formato del uso, se nota' {
        $archivo = "$datos2\plan-usage-history.json"
        $ahora = [DateTimeOffset]::Now.ToUnixTimeMilliseconds()
        Set-Uso $datos2 @(, @(1, 50, 13))
        Assert-Igual (Get-Perdido) $false
        foreach ($nuevo in '{ "version": 3, "history": [] }', "{ `"samples`": [ { `"t`": $ahora, `"u`": { `"five_hour`": 5 } } ] }") {
            Write-Texto $archivo $nuevo
            Assert-Igual (Get-Perdido) $true
        }
        Write-Texto $archivo '{ "version": 2, "samples": [] }'
        Assert-Igual (Get-Perdido) $false
        # A medio escribir no es un cambio; si se queda así, sí.
        Write-Texto $archivo '{ "samples": ['
        Assert-Igual (Get-Perdido) $false
        (Get-Item -LiteralPath $archivo).LastWriteTime = (Get-Date).AddMinutes(-5)
        Assert-Igual (Get-Perdido) $true
    }

    function Set-Perfil([string]$Carpeta, [string]$Correo, [string]$Tipo, [string]$Nivel, [string]$Organizacion, [double]$Horas) {
        $fecha = [DateTimeOffset]::Now.AddHours(-$Horas).ToUnixTimeMilliseconds()
        # Con dos proyectos que solo cambian en una mayúscula, como en los de verdad.
        Write-Texto "$Carpeta\.claude.json" ('{ "projects": { "C:/a": {}, "c:/a": {} }, "oauthAccount": ' + (@{
            emailAddress = $Correo; organizationType = $Tipo; organizationRateLimitTier = $Nivel; organizationUuid = $Organizacion; profileFetchedAt = $fecha
        } | ConvertTo-Json) + ' }')
    }
    Test-Caso 'cada cuenta da su correo y su plan' {
        Set-Perfil $perfil 'ana@example.com' 'claude_max' 'default_claude_max_5x' 'o' 1
        Set-Perfil $config2 'ana.trabajo@example.com' 'claude_pro' 'default_claude_ai' 'o' 1
        $p = @((Get-PerfilEscritorio), (Get-PerfilEscritorio -CarpetaConfig $config2))
        Assert-Igual $p.Correo 'ana@example.com', 'ana.trabajo@example.com'
        Assert-Igual $p.Plan 'Max 5x', 'Pro'
        Assert-Igual @(Get-PerfilEscritorio -CarpetaConfig "$base\no está").Count 0
    }
    Test-Caso 'no mezcla el correo de una cuenta con el uso de otra' {
        Set-Uso $datos2 @(, @(2, 50, 13))
        $f = Get-FichaEscritorio -CarpetaDatos $datos2 -CarpetaConfig $config2
        Assert-Igual $f.Perfil.Plan, $f.Uso.Sesion 'Pro', 50
        Set-Perfil $config2 'otra@example.com' 'claude_pro' '' 'otra' 1
        $f = Get-FichaEscritorio -CarpetaDatos $datos2 -CarpetaConfig $config2
        Assert-Igual $f.Perfil.Correo, ($null -eq $f.Uso) 'otra@example.com', $true
        Set-Perfil $config2 'otra@example.com' 'claude_pro' '' 'otra' 3
        $f = Get-FichaEscritorio -CarpetaDatos $datos2 -CarpetaConfig $config2
        Assert-Igual ($null -eq $f.Perfil), $f.Uso.Sesion $true, 50
    }

    Test-Caso 'si Claude deja de apuntar el uso, se nota a los 3 días y no antes' {
        Set-Perfil $config2 'otra@example.com' 'claude_pro' '' 'o' 1
        Write-Texto "$datos2\lockfile" ''
        # Horas que tiene el dato, horas que lleva abierta la app y si se da por perdido.
        foreach ($caso in @(5, 4.9, $false), @(30, 2, $false), @(100, 99, $false), @(100, 0.1, $false), @(100, 2, $true)) {
            Set-Uso $datos2 @(, @($caso[0], 50, 13))
            (Get-Item -LiteralPath "$datos2\lockfile").LastWriteTime = (Get-Date).AddHours(-$caso[1])
            if ((Get-Perdido) -ne $caso[2]) { throw "Con un dato de $($caso[0]) h y la app abierta hace $($caso[1]) h debería dar $($caso[2])." }
        }
        # Sin haber iniciado sesión es normal que no haya datos.
        Remove-Item -LiteralPath "$config2\.claude.json"
        Assert-Igual (Get-Perdido) $false
        Remove-Item -LiteralPath "$datos2\lockfile"
    }

    Test-Caso 'Claude Code da el uso y cuándo se reinicia' {
        $anio = (Get-Date).Year
        Write-Texto "$config2\uso.txt" ("You are using your subscription`n`nCurrent session: 23% used $([char]0xB7) resets Dec 23, 11:50pm (America/Bogota)`n" +
            "Current week (all models): 0% used $([char]0xB7) resets Jan 2, $($anio + 1), 4am (America/Bogota)`nCurrent week (Fable): 77% used`n`nLast 24h`n  95% of your usage")
        $u = Get-UsoCuenta cuenta2
        Assert-Igual $u.Sesion, $u.Semana, $u.Organizacion 23, 0, 'org-ana.trabajo@example.com'
        Assert-Igual $u.ReinicioSesion.ToString('yyyy-MM-dd HH:mm') "$anio-12-23 23:50"
        Assert-Igual $u.ReinicioSemana.ToString('yyyy-MM-dd HH:mm') "$($anio + 1)-01-02 04:00"
    }
    Test-Caso 'lee el uso que apunta Claude Code sin esperar a que termine' {
        $ahora = [DateTimeOffset]::Now
        $apunte = '{{ "projects": {{ "C:/a": {{}}, "c:/a": {{}} }}, "oauthAccount": {{ "accountUuid": "a", "organizationUuid": "o" }}, "cachedUsageUtilization": {{ "accountUuid": "{0}", "fetchedAtMs": {1}, "utilization": {{ "five_hour": {{ "utilization": 32.7, "resets_at": "2030-12-24T04:50:00+00:00" }}, "seven_day": {{ "utilization": 0, "resets_at": null }} }} }} }}'
        Write-Texto "$config2\apunte.json" ($apunte -f 'a', $ahora.AddMinutes(1).ToUnixTimeMilliseconds())
        $reloj = [Diagnostics.Stopwatch]::StartNew()
        $u = Get-UsoCuenta cuenta2
        if ($reloj.Elapsed.TotalSeconds -gt 15) { throw "Ha tardado $([int]$reloj.Elapsed.TotalSeconds) segundos." }
        Assert-Igual $u.Sesion, $u.Semana, $u.Organizacion 32, 0, 'o'
        Assert-Igual $u.ReinicioSesion.ToUniversalTime().ToString('yyyy-MM-dd HH:mm') '2030-12-24 04:50'
        # Un apunte de otra cuenta no vale: queda lo que diga /usage.
        Remove-Item -LiteralPath "$config2\apunte.json"
        Write-Texto "$config2\.claude.json" ($apunte -f 'otra', $ahora.ToUnixTimeMilliseconds())
        Assert-Igual (Get-UsoCuenta cuenta2).Sesion 23
        Remove-Item -LiteralPath "$config2\.claude.json"
    }
    Test-Caso 'si Claude Code contesta sin el uso, se nota' {
        Write-Texto "$config2\uso.txt" 'You are using your subscription'
        $u = @(Get-UsoCuenta cuenta2)
        Assert-Igual $u.Count, $u[0].Ilegible 1, $true
    }
    Test-Caso 'sin sesión en la terminal no hay uso ni error' {
        Set-Estado "$falso\normal" '' "$perfil\.claude"
        Set-Estado $config2 '' $config2
        Write-Texto "$config2\uso.txt" 'Total cost: $0.0000'
        Assert-Igual @(Get-UsoCuenta cuenta2).Count 0
        Assert-Igual @(Get-UsoCuenta cuenta1).Count 0
        Reset-Cuentas
    }

    Write-Host "`nGitHub"

    # Como la página de verdad: los números van en una etiqueta aparte y los días, desordenados.
    $pagina = '<td data-date="2026-12-29" id="d-2" data-level="4" class="x"></td> <tool-tip id="t2" for="d-2" class="y">1,204 contributions on December 29th.</tool-tip>
        <td data-date="2026-12-27" id="d-0" data-level="0"></td> <tool-tip for="d-0">No contributions on December 27th.</tool-tip>
        <td data-date="2026-12-28" id="d-1" data-level="1"></td> <tool-tip for="d-1">1 contribution on December 28th.</tool-tip>'
    Test-Caso 'lee los días de la gráfica, en orden y con su número' {
        Write-Texto $env:MORECLAUDES_GITHUB $pagina
        $d = @(Get-ContribucionesGitHub 'ana')
        Assert-Igual $d.Fecha.Day 27, 28, 29
        Assert-Igual $d.Cuantas 0, 1, 1204
        Assert-Igual $d.Nivel 0, 1, 4
    }
    Test-Caso 'guarda el usuario, también pegado como dirección, y se puede quitar' {
        foreach ($escrito in 'ana-9', ' @ana-9 ', 'https://github.com/ana-9/', 'github.com/ana-9?tab=repositories') {
            $r = Set-UsuarioGitHub $escrito
            Assert-Igual $r.Usuario, $r.Dias.Count, (Get-GitHub).Usuario 'ana-9', 3, 'ana-9'
        }
        Assert-Igual @(Get-Cuentas).Count 2
        Assert-Igual (Get-GitHub).Color ''
        Set-ColorGitHub '#a78fe0'
        Assert-Falla { Set-ColorGitHub 'morado' } 'no vale'
        Assert-Igual (Set-UsuarioGitHub '').Dias.Count 0
        # Al quitarla se recuerda el color, por si se vuelve a conectar.
        Assert-Igual (Get-GitHub).Usuario, (Get-GitHub).Color '', '#A78FE0'
    }
    Test-Caso 'un usuario que no vale o una página cambiada dan error y no se guardan' {
        foreach ($malo in 'dos palabras', '@', '../otra') { Assert-Falla { Set-UsuarioGitHub $malo } 'no es un usuario' }
        foreach ($cambiada in '<html></html>', ($pagina -replace 'contribution', 'aporte'), ($pagina -replace 'data-level', 'data-otro')) {
            Write-Texto $env:MORECLAUDES_GITHUB $cambiada
            Assert-Falla { Set-UsuarioGitHub 'ana' } 'sin la gráfica'
        }
        Assert-Igual (Get-GitHub).Usuario ''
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
    Remove-Module Motor, Escritorio, Idioma -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "`n$($script:Bien) bien, $($script:Mal) mal`n"
if ($script:Mal) { exit 1 }
