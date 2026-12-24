<#
  Abre la app de escritorio de Claude con los datos de una cuenta.

  La app guarda el inicio de sesión en su carpeta de datos. Con el argumento
  --user-data-dir="<carpeta>" usa otra, y así hay una segunda ventana, con su propia
  cuenta, mientras la normal sigue abierta.

  Cuidado con el inicio de sesión de la segunda ventana. Al entrar con el navegador,
  la respuesta vuelve en un enlace claude://, y Windows se lo da siempre a la normal:
    - El enlace de Google solo le sirve a la ventana que lo pidió. La normal lo ignora
      y la segunda se queda esperando.
    - El enlace del correo lo usa cualquier ventana que lo reciba, así que podría
      cambiar la cuenta de la normal.
  Send-EnlaceEscritorio entrega el enlace a la ventana que toca.

  Los errores se lanzan en español sencillo, porque la ventana los enseña tal cual.
#>

$ErrorActionPreference = 'Stop'

# Identidad del paquete de Claude en Windows. Es igual en todos los PC y versiones.
$FamiliaPaquete = 'Claude_pzs8sxrjxfjjc'

# Segundos que se espera a que la segunda ventana arranque. Lo normal son uno o dos.
$EsperaMaxima = 40

# Variables que deja puestas una sesión de Claude. Si More Claudes se abre desde una,
# no deben pasar a la ventana nueva: le cambiarían la cuenta o el funcionamiento.
$VariablesFuera = '^(CLAUDE|ANTHROPIC|USE_LOCAL_OAUTH$|USE_STAGING_OAUTH$|ELECTRON_RUN_AS_NODE$)'


# --- Funciones internas ---------------------------------------------------------

# Devuelve la ruta completa, con %USERPROFILE% ya cambiado y sin barra al final:
# esa barra estropearía las comillas del argumento.
function ConvertTo-RutaCompleta([string]$Ruta) {
    $completa = ''
    $limpia = [Environment]::ExpandEnvironmentVariables($Ruta.Trim().Trim('"'))
    if ($limpia -match '^([a-z]:[\\/]|\\\\)') {
        try { $completa = [IO.Path]::GetFullPath($limpia).TrimEnd('\') }
        catch { }   # Tiene caracteres que Windows no admite: se avisa abajo.
    }
    if ($completa.Length -lt 4) {   # Vacía, o solo la unidad («C:»).
        throw "Esta carpeta no vale: «$Ruta». Tiene que ser una ruta completa, como C:\Users\Ana\Claude2."
    }
    $completa
}

function Resolve-CarpetaDatos([string]$Carpeta) {
    if (-not $Carpeta) { throw 'Falta indicar en qué carpeta se guardan los datos de esta cuenta.' }
    $completa = ConvertTo-RutaCompleta $Carpeta

    # La app busca datos antiguos por el nombre de la carpeta. Si se llamara «Claude»,
    # encontraría los de la cuenta normal.
    if ((Split-Path $completa -Leaf) -eq 'Claude') {
        throw 'La carpeta de datos de la segunda cuenta no puede llamarse «Claude», porque la app la confundiría con la de tu cuenta normal. Ponle otro nombre.'
    }
    $completa
}

# Dice si Claude está abierto con esta carpeta. Se mira en sus procesos auxiliares
# (--type=...), que llevan escrita la carpeta que la app usa de verdad. Así también
# se nota si algún día deja de hacer caso a --user-data-dir.
function Test-EscritorioAbierto([string]$Carpeta) {
    $patron = '--type=.*--user-data-dir="?' + [regex]::Escape($Carpeta) + '"?(\s|$)'
    $procesos = Get-CimInstance Win32_Process -Filter "Name = 'claude.exe'"
    @($procesos | Where-Object { $_.CommandLine -match $patron }).Count -gt 0
}

function Start-ProcesoClaude([string]$Argumentos, [string]$CarpetaConfig) {
    $claude = Get-EscritorioClaude
    if (-not $claude.Disponible) { throw $claude.Motivo }

    $inicio = New-Object System.Diagnostics.ProcessStartInfo
    $inicio.FileName = $claude.Ruta
    $inicio.Arguments = $Argumentos
    $inicio.UseShellExecute = $false              # Necesario para poder cambiar las variables.
    $inicio.WorkingDirectory = $env:USERPROFILE   # Para no dejar en uso la carpeta de More Claudes.

    foreach ($nombre in @($inicio.EnvironmentVariables.Keys)) {
        if ($nombre -match $VariablesFuera) { $inicio.EnvironmentVariables.Remove($nombre) }
    }
    if ($CarpetaConfig) {
        $inicio.EnvironmentVariables['CLAUDE_CONFIG_DIR'] = ConvertTo-RutaCompleta $CarpetaConfig
    }

    try { [void][System.Diagnostics.Process]::Start($inicio) }
    catch { throw "Windows no ha podido abrir Claude: $($_.Exception.GetBaseException().Message)" }
}


# --- Lo que usa la ventana ------------------------------------------------------

# Busca la app de escritorio. Devuelve Disponible, Ruta, Tipo ('MSIX' o 'Clasico') y,
# si no está, el Motivo.
function Get-EscritorioClaude {
    [CmdletBinding()]
    param()

    $ruta = ''
    $tipo = ''

    # 1. Paquete de Windows (MSIX), lo normal hoy. Windows crea este acceso, que sigue
    #    igual cuando la app se actualiza.
    $acceso = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\claude-desktop.exe'
    if (Test-Path -LiteralPath $acceso) { $ruta = $acceso; $tipo = 'MSIX' }

    # 2. El mismo paquete, con ese acceso desactivado en la Configuración de Windows.
    if (-not $ruta) {
        $paquete = $null
        try {
            $paquete = Get-AppxPackage -Name 'Claude' |
                Where-Object { $_.PackageFamilyName -eq $FamiliaPaquete } | Select-Object -First 1
        }
        catch { }   # Windows no deja consultar los paquetes: queda el instalador clásico.
        if ($paquete) {
            $exe = Join-Path $paquete.InstallLocation 'app\Claude.exe'
            if (Test-Path -LiteralPath $exe) { $ruta = $exe; $tipo = 'MSIX' }
        }
    }

    # 3. Instalador clásico.
    if (-not $ruta) {
        $exe = Join-Path $env:LOCALAPPDATA 'AnthropicClaude\claude.exe'
        if (Test-Path -LiteralPath $exe) { $ruta = $exe; $tipo = 'Clasico' }
    }

    $motivo = ''
    if (-not $ruta) { $motivo = 'La app de escritorio de Claude no está instalada en este PC. Descárgala en claude.com/download.' }

    [pscustomobject]@{
        Disponible = [bool]$ruta
        Ruta       = $ruta
        Tipo       = $tipo
        Motivo     = $motivo
    }
}

# Abre la app con los datos de una cuenta. Sin CarpetaDatos abre la normal.
# Si esa ventana ya estaba abierta, la trae delante. En ese caso CarpetaConfig no
# cambia nada: solo se lee al arrancar.
function Start-EscritorioCuenta {
    [CmdletBinding()]
    param(
        [string]$CarpetaDatos,    # Inicio de sesión y datos de la app para esta cuenta.
        [string]$CarpetaConfig    # Ajustes e historial de su pestaña Code (CLAUDE_CONFIG_DIR).
    )

    if (-not $CarpetaDatos) {
        Start-ProcesoClaude -CarpetaConfig $CarpetaConfig
        return
    }

    $carpeta = Resolve-CarpetaDatos $CarpetaDatos
    Start-ProcesoClaude -Argumentos "--user-data-dir=`"$carpeta`"" -CarpetaConfig $CarpetaConfig

    # Se comprueba que la app usa de verdad esa carpeta y no la de la cuenta normal.
    $limite = (Get-Date).AddSeconds($EsperaMaxima)
    while (-not (Test-EscritorioAbierto $carpeta)) {
        if ((Get-Date) -gt $limite) {
            throw 'Claude no se ha abierto con los datos de esta cuenta. Si ves una ventana de Claude, es la de tu cuenta normal: no cambies ahí de cuenta.'
        }
        Start-Sleep -Milliseconds 300
    }
}

# Entrega un enlace de inicio de sesión (claude://...) a la ventana de una cuenta.
function Send-EnlaceEscritorio {
    [CmdletBinding()]
    param(
        [string]$CarpetaDatos,
        [string]$Enlace
    )

    # Sin espacios, comillas ni barras invertidas, el enlace no puede colar otros argumentos.
    $limpio = $Enlace.Trim().Trim('"', "'")
    if ($limpio -notmatch '^claude://[^\s"\\]+$') {
        throw 'Eso no es un enlace de Claude. Copia el enlace entero: empieza por claude:// y no lleva espacios.'
    }

    $carpeta = Resolve-CarpetaDatos $CarpetaDatos
    if (-not (Test-EscritorioAbierto $carpeta)) {
        throw 'La ventana de esta cuenta no está abierta. Ábrela, pide ahí el inicio de sesión y pega después el enlace.'
    }

    # Lo que va detrás de -- es el enlace, igual que cuando lo abre Windows.
    Start-ProcesoClaude -Argumentos "--user-data-dir=`"$carpeta`" -- `"$limpio`""
}

Export-ModuleMember -Function Get-EscritorioClaude, Start-EscritorioCuenta, Send-EnlaceEscritorio
