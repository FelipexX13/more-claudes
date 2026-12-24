<#
  Sesion.ps1: se ejecuta dentro de la terminal de cada cuenta.
  Quita lo que haya heredado de otra cuenta, inicia sesión si hace falta y abre claude en la carpeta de trabajo.

  Para probarla a mano:  powershell -NoProfile -ExecutionPolicy Bypass -File .\app\Sesion.ps1 -Id cuenta2
#>
param(
    [Parameter(Mandatory)][string]$Id,
    [string]$Config    # otro cuentas.json, para las pruebas
)
$ErrorActionPreference = 'Stop'

function Write-Linea([string]$Texto, [string]$Color = 'Gray') { Write-Host "  $Texto" -ForegroundColor $Color }

function Read-Respuesta([string]$Texto) {
    Write-Host "  $Texto " -ForegroundColor White -NoNewline
    "$([Console]::In.ReadLine())".Trim()
}

function Write-Cabecera($Cuenta, [string]$Carpeta) {
    $marca = ' '
    if ($Host.UI.SupportsVirtualTerminal) {
        # Un cuadro del color de la cuenta, para reconocerla de un vistazo.
        $n = [Convert]::ToInt32($Cuenta.Color.Substring(1), 16)
        $esc = [char]27
        $marca = "$esc[48;2;$($n -shr 16);$(($n -shr 8) -band 255);$($n -band 255)m  $esc[0m"
    }
    Write-Host ''
    Write-Host "  $marca $($Cuenta.Nombre)" -ForegroundColor White
    Write-Linea $Carpeta DarkGray
    Write-Host ''
}

function Get-CuentaRepetida($Estado) {
    # Otra cuenta de la lista que haya entrado con la misma cuenta de Claude, o nada.
    foreach ($otra in @(Get-Cuentas | Where-Object { $_.Id -ne $Estado.Id })) {
        try { if (Test-MismaSesion $Estado (Get-EstadoCuenta $otra.Id)) { return $otra } } catch { }
    }
}

function Set-NavegadorPrivado($Navegador) {
    # Claude Code abre los enlaces con el programa que diga BROWSER.
    $env:BROWSER = "$PSScriptRoot\Navegador.cmd"
    $env:MORECLAUDES_NAVEGADOR = if ($Navegador) { $Navegador.Ruta }
    $env:MORECLAUDES_PRIVADA = if ($Navegador) { $Navegador.Privada }
}

function Invoke-InicioSesion($Cuenta, [string]$Claude) {
    # Un inicio de sesión cada vez: con dos ventanas privadas abiertas se mezclarían las cuentas.
    $turno = New-Object Threading.Mutex $false, 'Local\MoreClaudes-inicio-de-sesion'
    try { $mio = $turno.WaitOne(0) } catch { $mio = $true }    # la otra terminal se cerró a medias
    if (-not $mio) {
        Write-Linea (T 'Se está iniciando sesión en otra cuenta. Cuando termine, seguimos con esta.') Yellow
        try { [void]$turno.WaitOne() } catch { }
        Write-Host ''
    }

    $navegadorAntes = $env:BROWSER
    try {
        $navegador = Get-NavegadorPrivado
        while ($true) {
            Write-Linea (T '«{0}» todavía no ha iniciado sesión.' ($Cuenta.Nombre))
            if ($navegador) {
                Write-Linea (T 'Se abrirá {0} en una ventana privada: entra ahí con la cuenta de Claude que quieras usar aquí.' ($navegador.Nombre))
                Write-Linea (T 'Si ya tienes otra ventana privada abierta, ciérrala antes, o entrarías con la cuenta que haya en ella.')
                Write-Linea (T 'Si no se abre ninguna, copia el enlace que saldrá aquí debajo y pégalo tú en una ventana privada.')
            }
            else { Write-Linea (T 'Copia el enlace que saldrá aquí debajo y pégalo en una ventana privada del navegador.') }
            [void](Read-Respuesta (T 'Pulsa Intro para empezar.'))
            Write-Host ''

            Set-NavegadorPrivado $navegador
            & $Claude auth login --claudeai
            Write-Host ''

            $estado = Get-EstadoCuenta $Cuenta.Id
            if ($estado.Iniciada) {
                $otra = Get-CuentaRepetida $estado
                if (-not $otra) {
                    Write-Linea (T 'Listo: «{0}» ha entrado como {1}.' ($Cuenta.Nombre) ($estado.Correo)) Green
                    [void](Read-Respuesta (T 'Cierra ya la ventana privada y pulsa Intro para abrir Claude.'))
                    return
                }
                Write-Linea (T 'Ojo: has entrado como {0}, la misma cuenta que «{1}».' ($estado.Correo) ($otra.Nombre)) Yellow
                $r = Read-Respuesta (T 'Cierra la ventana privada y pulsa Intro para entrar con otra, o escribe S para dejarlo así.')
                if ($r -eq (T 's')) { return }
            }
            else {
                Write-Linea (T 'No se ha completado el inicio de sesión. Probamos otra vez.') Yellow
                # Por si ha fallado el enlace corto, la próxima vez sale entero.
                $env:CLAUDE_CODE_FULL_SIGN_IN_LINK = '1'
            }
            Write-Host ''
        }
    }
    finally {
        $env:BROWSER = $navegadorAntes
        $env:MORECLAUDES_NAVEGADOR = $env:MORECLAUDES_PRIVADA = $env:CLAUDE_CODE_FULL_SIGN_IN_LINK = $null
        $turno.ReleaseMutex()
        $turno.Dispose()
    }
}

try {
    if ($Config) { $env:MORECLAUDES_CONFIG = $Config }
    Import-Module "$PSScriptRoot\Idioma.psm1", "$PSScriptRoot\Motor.psm1"
    $env:MORECLAUDES_IDIOMA = $idioma = Get-Idioma
    $cuenta = Get-CuentaPorId $Id

    # Entorno: fuera lo heredado y dentro la carpeta de esta cuenta.
    $cambios = Get-EntornoCuenta $cuenta
    foreach ($nombre in $cambios.Keys) { [Environment]::SetEnvironmentVariable($nombre, $cambios[$nombre], 'Process') }
    if ($cuenta.CarpetaConfig) { [void][IO.Directory]::CreateDirectory($cuenta.CarpetaConfig) }

    try { $Host.UI.RawUI.WindowTitle = $cuenta.Nombre } catch { }
    # Windows Terminal ya deja fijo el título; en la consola clásica hay que pedirle a Claude que no lo cambie.
    if (-not $env:WT_SESSION) { $env:CLAUDE_CODE_DISABLE_TERMINAL_TITLE = '1' }

    $carpeta = $cuenta.CarpetaTrabajo
    $falta = -not (Test-Path -LiteralPath $carpeta -PathType Container)
    if ($falta) { $carpeta = $env:USERPROFILE }
    Set-Location -LiteralPath $carpeta
    [Environment]::CurrentDirectory = $carpeta

    Write-Cabecera $cuenta $carpeta
    if ($falta) { Write-Linea (T 'La carpeta «{0}» ya no existe, así que se abre en tu carpeta de usuario.' ($cuenta.CarpetaTrabajo)) Yellow }

    $claude = Find-Claude
    if (-not $claude) { throw (T 'Falta Claude Code en este PC. Instálalo desde la ventana de More Claudes y vuelve a probar.') }
    # La copia que trae la app de escritorio la actualiza ella; que no intente actualizarse sola.
    if ($claude.Origen -eq 'app de escritorio') { $env:DISABLE_AUTOUPDATER = '1' }

    try {
        $estado = Get-EstadoCuenta $Id
        if (-not $estado.Iniciada) { Invoke-InicioSesion $cuenta $claude.Ruta }
        else {
            $otra = Get-CuentaRepetida $estado
            if ($otra) { Write-Linea (T 'Ojo: «{0}» y «{1}» han entrado con la misma cuenta, {2}. Para cambiar esta, escribe /logout, cierra la ventana y vuelve a abrirla.' ($cuenta.Nombre) ($otra.Nombre) ($estado.Correo)) Yellow }
        }
    }
    catch {
        # Si no se sabe si hay sesión, Claude la pedirá él mismo: que al menos lo haga en una ventana privada.
        Write-Linea $_.Exception.Message Yellow
        Set-NavegadorPrivado (Get-NavegadorPrivado)
    }

    $env:MORECLAUDES_CONFIG = $env:MORECLAUDES_IDIOMA = $null
    & $claude.Ruta
    if ($LASTEXITCODE -notin 0, 130) { throw (T 'Claude se ha cerrado con un error (código {0}).' $LASTEXITCODE) }
    exit 0
}
catch {
    Write-Host ''
    $env:MORECLAUDES_IDIOMA = $idioma
    Write-Linea $_.Exception.Message Red
    [void](Read-Respuesta (T 'Pulsa Intro para cerrar.'))
    exit 1
}
