<#
  Hace las imágenes del README con cuentas inventadas, para que nunca salgan correos de verdad.

  Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File .\docs\Hacer-Imagenes.ps1

  Prepara un perfil de Windows y un Claude Code falsos en una carpeta temporal y dibuja la ventana
  con ellos. Guárdalo en UTF-8 con BOM.
#>
$ErrorActionPreference = 'Stop'
$raiz = Split-Path $PSScriptRoot -Parent
$base = Join-Path ([IO.Path]::GetTempPath()) "moreclaudes-imagenes-$([guid]::NewGuid().ToString('N').Substring(0, 6))"

function Write-Texto([string]$Ruta, [string]$Texto) {
    [void][IO.Directory]::CreateDirectory((Split-Path $Ruta -Parent))
    [IO.File]::WriteAllText($Ruta, $Texto, (New-Object Text.UTF8Encoding $false))
}

$cuentas = @(
    @{ id = 'cuenta1'; nombre = 'Personal'; color = '#D97757'; correo = 'ana@example.com'; tipo = 'claude_pro'; nivel = ''; sesion = 34; semana = 21; horas = 2; dias = 3 }
    @{ id = 'cuenta2'; nombre = 'Work'; color = '#6EA4EA'; correo = 'ana@company.example'; tipo = 'claude_max'; nivel = 'default_claude_max_5x'; sesion = 92; semana = 58; horas = 1; dias = 5 }
)

$antes = @{}
foreach ($nombre in 'USERPROFILE', 'APPDATA', 'MORECLAUDES_CONFIG', 'MORECLAUDES_GITHUB') { $antes[$nombre] = [Environment]::GetEnvironmentVariable($nombre) }
try {
    $ingles = [cultureinfo]::InvariantCulture
    $lista = foreach ($c in $cuentas) {
        $normal = $c.id -eq 'cuenta1'
        $config = if ($normal) { $base } else { "$base\.claude-cuentas\$($c.id)\claude" }
        $sitio = if ($normal) { "$base\normal" } else { $config }
        Write-Texto "$config\.claude.json" (@{ oauthAccount = @{
            emailAddress = $c.correo; organizationType = $c.tipo; organizationRateLimitTier = $c.nivel; organizationUuid = $c.id
            profileFetchedAt = [DateTimeOffset]::Now.ToUnixTimeMilliseconds()
        } } | ConvertTo-Json)
        $reinicios = (Get-Date).AddHours($c.horas), (Get-Date).Date.AddDays($c.dias).AddHours(9) | ForEach-Object { $_.ToString('MMM d, yyyy, h:mmtt', $ingles).ToLower() }
        $reinicios = $reinicios | ForEach-Object { $_.Substring(0, 1).ToUpper() + $_.Substring(1) }
        Write-Texto "$sitio\uso.txt" "Current session: $($c.sesion)% used - resets $($reinicios[0]) (X)`nCurrent week (all models): $($c.semana)% used - resets $($reinicios[1]) (X)`n"
        Write-Texto "$sitio\estado.json" (@{ loggedIn = $true; email = $c.correo; orgId = $c.id; subscriptionType = 'max' } | ConvertTo-Json)
        @{ id = $c.id; nombre = $c.nombre; color = $c.color; carpetaTrabajo = $base; carpetaConfig = $(if ($normal) { '' } else { $config }) }
    }
    [IO.File]::WriteAllText("$base\claude.cmd", (@'
@echo off
set "SITIO=%CLAUDE_CONFIG_DIR%"
if not defined SITIO set "SITIO=%~dp0normal"
if "%~1"=="--version" echo 9.9.9 (Claude Code)
if "%~1"=="auth" type "%SITIO%\estado.json"
if "%~2"=="/usage" type "%SITIO%\uso.txt"
exit /b 0
'@ -replace "`r?`n", "`r`n"), [Text.Encoding]::ASCII)
    Write-Texto "$base\cuentas.json" (@{ version = 1; rutaClaude = "$base\claude.cmd"; abrirEn = 'app'; idioma = 'en'; github = 'ana-example'; cuentas = @($lista) } | ConvertTo-Json -Depth 4)

    # Un año de contribuciones inventado, siempre el mismo: poco al principio y más al final, con los fines de semana flojos.
    $azar = New-Object Random 7
    $domingo = (Get-Date).Date.AddDays(-[int](Get-Date).DayOfWeek - 52 * 7)
    $dias = for ($n = 0; $domingo.AddDays($n) -le (Get-Date).Date; $n++) {
        $finde = $n % 7 -in 0, 6
        $cuantas = 0
        if ($azar.NextDouble() -lt (0.35 + 0.45 * $n / 371) * $(if ($finde) { 0.4 } else { 1 })) { $cuantas = $azar.Next(1, 13) }
        '<td data-date="{0:yyyy-MM-dd}" id="d{1}" data-level="{2}"></td><tool-tip for="d{1}">{3} contributions</tool-tip>' -f $domingo.AddDays($n), $n, [math]::Ceiling($cuantas / 3), $cuantas
    }
    Write-Texto "$base\github.html" ($dias -join "`n")

    [void][IO.Directory]::CreateDirectory("$base\AppData\Local")     # sin ella, PowerShell deja su caché en la carpeta actual
    $env:USERPROFILE = $base
    $env:APPDATA = "$base\AppData\Roaming"
    $env:MORECLAUDES_CONFIG = "$base\cuentas.json"
    $env:MORECLAUDES_GITHUB = "$base\github.html"
    & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$raiz\app\Interfaz.ps1" -Captura "$PSScriptRoot\ventana.png"
    if ($LASTEXITCODE) { throw 'No se ha podido dibujar la ventana.' }

    # Esquinas redondeadas, para que quede bien en el GitHub claro y en el oscuro.
    Add-Type -AssemblyName System.Drawing
    $foto = New-Object Drawing.Bitmap "$PSScriptRoot\ventana.png"
    $nueva = New-Object Drawing.Bitmap $foto.Width, $foto.Height
    $borde = New-Object Drawing.Drawing2D.GraphicsPath
    $d = 32; $x = $foto.Width - $d; $y = $foto.Height - $d
    $borde.AddArc(0, 0, $d, $d, 180, 90); $borde.AddArc($x, 0, $d, $d, 270, 90)
    $borde.AddArc($x, $y, $d, $d, 0, 90); $borde.AddArc(0, $y, $d, $d, 90, 90)
    $borde.CloseFigure()
    $lienzo = [Drawing.Graphics]::FromImage($nueva)
    $lienzo.SmoothingMode = 'AntiAlias'
    $foto.SetResolution($nueva.HorizontalResolution, $nueva.VerticalResolution)
    $relleno = New-Object Drawing.TextureBrush $foto
    $lienzo.FillPath($relleno, $borde)
    # Hasta soltar los tres, Windows no deja guardar encima del archivo.
    $relleno.Dispose(); $lienzo.Dispose(); $foto.Dispose()
    $nueva.Save("$PSScriptRoot\ventana.png", [Drawing.Imaging.ImageFormat]::Png)
    $nueva.Dispose()
}
finally {
    foreach ($nombre in $antes.Keys) { [Environment]::SetEnvironmentVariable($nombre, $antes[$nombre]) }
    Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "Listo: $PSScriptRoot\ventana.png"
