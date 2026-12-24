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

  Los errores se lanzan con palabras sencillas y en el idioma elegido, porque la ventana los enseña tal cual.
#>

$ErrorActionPreference = 'Stop'
Import-Module ([Management.Automation.WildcardPattern]::Escape("$PSScriptRoot\Idioma.psm1"))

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
        throw (T 'Esta carpeta no vale: «{0}». Tiene que ser una ruta completa, como C:\Users\Ana\Claude2.' $Ruta)
    }
    $completa
}

function Resolve-CarpetaDatos([string]$Carpeta) {
    if (-not $Carpeta) { throw (T 'Falta indicar en qué carpeta se guardan los datos de esta cuenta.') }
    $completa = ConvertTo-RutaCompleta $Carpeta

    # La app busca datos antiguos por el nombre de la carpeta. Si se llamara «Claude»,
    # encontraría los de la cuenta normal.
    if ((Split-Path $completa -Leaf) -eq 'Claude') {
        throw (T 'La carpeta de datos de la segunda cuenta no puede llamarse «Claude», porque la app la confundiría con la de tu cuenta normal. Ponle otro nombre.')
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
    catch { throw (T 'Windows no ha podido abrir Claude: {0}' ($_.Exception.GetBaseException().Message)) }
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
    if (-not $ruta) { $motivo = (T 'La app de escritorio de Claude no está instalada en este PC. Descárgala en claude.com/download.') }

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
            throw (T 'Claude no se ha abierto con los datos de esta cuenta. Si ves una ventana de Claude, es la de tu cuenta normal: no cambies ahí de cuenta.')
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
        throw (T 'Eso no es un enlace de Claude. Copia el enlace entero: empieza por claude:// y no lleva espacios.')
    }

    $carpeta = Resolve-CarpetaDatos $CarpetaDatos
    if (-not (Test-EscritorioAbierto $carpeta)) {
        throw (T 'La ventana de esta cuenta no está abierta. Ábrela, pide ahí el inicio de sesión y pega después el enlace.')
    }

    # Lo que va detrás de -- es el enlace, igual que cuando lo abre Windows.
    Start-ProcesoClaude -Argumentos "--user-data-dir=`"$carpeta`" -- `"$limpio`""
}

# Cuánto lleva gastado una cuenta de su plan, en porcentaje: Sesion (el límite de 5 horas),
# Semana y la Fecha del dato. No devuelve nada si la app todavía no lo ha apuntado.
#
# La app lo guarda en plan-usage-history.json cuando lo consulta: al arrancar, al hacer clic derecho
# en su icono junto al reloj y, durante las 24 horas siguientes a ese clic, cada 5 o 15 minutos.
# Usar la cuenta no basta, así que el dato puede ser viejo. Anthropic no documenta ese archivo: si cambia, no sale el uso.
# Solo tiene porcentajes. No hace falta abrir el inicio de sesión ni conectarse a nada.
function Get-UsoEscritorio {
    [CmdletBinding()]
    param([string]$CarpetaDatos)    # Vacía: la cuenta normal.
    $uso = (Read-HistorialUso $CarpetaDatos).Uso
    if ($uso) { $uso }
}

# Lee ese archivo. Uso: lo que devuelve Get-UsoEscritorio. Irreconocible: está, pero lo último que tiene
# no se entiende. Parado: hace días que no llega ningún dato aunque la cuenta se ha abierto.
function Read-HistorialUso([string]$CarpetaDatos) {
    if ($CarpetaDatos) { $carpetas = @(Resolve-CarpetaDatos $CarpetaDatos) }
    else {
        # Según la versión de Windows y de la app, la normal está en un sitio u otro.
        $carpetas = "$env:APPDATA\Claude", "$env:LOCALAPPDATA\Packages\$FamiliaPaquete\LocalCache\Roaming\Claude"
    }

    $ultima = $null
    $raro = $null      # de cuándo es el archivo que no se entiende
    $abierta = $null   # el archivo «lockfile» de la app, que se crea al abrirla
    foreach ($carpeta in $carpetas) {
        $bloqueo = Get-Item -LiteralPath "$carpeta\lockfile" -Force -ErrorAction SilentlyContinue
        if ($bloqueo) { $abierta = $bloqueo }
        $archivo = Get-Item -LiteralPath "$carpeta\plan-usage-history.json" -ErrorAction SilentlyContinue
        if (-not $archivo) { continue }
        $vale = $false
        try {
            $muestras = @(([IO.File]::ReadAllText($archivo.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json).samples)
            if (-not $muestras.Count) { continue }      # recién creado
            foreach ($muestra in $muestras) {
                $vale = $muestra.t -and $muestra.u -and ($muestra.u.PSObject.Properties['fh'] -or $muestra.u.PSObject.Properties['sd'])
                if ($vale -and (-not $ultima -or $muestra.t -gt $ultima.t)) { $ultima = $muestra }
            }
        }
        catch { $vale = $archivo.LastWriteTime -gt (Get-Date).AddMinutes(-1) }     # puede que se esté escribiendo ahora mismo
        if (-not $vale) { $raro = $archivo.LastWriteTime }
    }

    $fecha = if ($ultima) { [DateTimeOffset]::FromUnixTimeMilliseconds([long]$ultima.t).LocalDateTime }
    # Al abrirse, la app pide un dato nuevo si el que tiene no es reciente. Puede fallar un día, sin conexión;
    # si lleva 3 días sin conseguirlo, algo ha cambiado.
    $desde = if ($fecha) { $fecha } elseif ($abierta) { $abierta.Directory.CreationTime }
    $historial = [pscustomobject]@{
        Uso           = $null
        Irreconocible = [bool]($raro -and (-not $fecha -or $raro -gt $fecha))
        Parado        = [bool]($abierta -and $abierta.LastWriteTime -gt $desde.AddDays(3) -and $abierta.LastWriteTime -lt (Get-Date).AddMinutes(-30))
    }
    if (-not $ultima) { return $historial }

    $horas = ((Get-Date) - $fecha).TotalHours
    # Pasado el plazo, ese límite ya se ha reiniciado y el porcentaje no dice nada de ahora.
    $sesion = if ($null -ne $ultima.u.fh -and $horas -lt 5) { [int]$ultima.u.fh }
    $semana = if ($null -ne $ultima.u.sd -and $horas -lt 168) { [int]$ultima.u.sd }
    $historial.Uso = [pscustomobject]@{ Sesion = $sesion; Semana = $semana; Fecha = $fecha; Organizacion = "$($ultima.org)" }
    $historial
}

# Con qué cuenta de Claude ha entrado: Correo, Plan («Pro», «Max 5x»...), Organizacion y la Fecha
# del dato. No devuelve nada si no se sabe. Sale de .claude.json, donde la app apunta el perfil;
# las claves de inicio de sesión están en otro sitio y no se tocan.
function Get-PerfilEscritorio {
    [CmdletBinding()]
    param([string]$CarpetaConfig)    # Vacía: la cuenta normal.

    $carpeta = if ($CarpetaConfig) { ConvertTo-RutaCompleta $CarpetaConfig } else { $env:USERPROFILE }
    try {
        # ConvertFrom-Json falla si hay dos nombres que solo cambian en las mayúsculas, y aquí
        # pasa: Claude apunta los proyectos por su ruta (C:/ y c:/).
        Add-Type -AssemblyName System.Web.Extensions
        $lector = New-Object System.Web.Script.Serialization.JavaScriptSerializer
        $lector.MaxJsonLength = [int]::MaxValue
        $texto = [IO.File]::ReadAllText("$carpeta\.claude.json", [Text.Encoding]::UTF8)
        $perfil = $lector.DeserializeObject($texto)['oauthAccount']
    }
    catch { return }   # No está o no se entiende: la tarjeta sale sin correo ni plan.
    if (-not $perfil -or -not $perfil['emailAddress']) { return }

    # «claude_max» y «default_claude_max_5x» -> «Max 5x»
    $plan = ("$($perfil['organizationType'])" -replace '^claude_', '').Replace('_', ' ')
    $plan = [cultureinfo]::InvariantCulture.TextInfo.ToTitleCase($plan)
    if ($plan -and "$($perfil['organizationRateLimitTier'])" -match '_(\d+x)$') { $plan += " $($Matches[1])" }

    [pscustomobject]@{
        Correo       = "$($perfil['emailAddress'])"
        Plan         = $plan
        Organizacion = "$($perfil['organizationUuid'])"
        Fecha        = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$perfil['profileFetchedAt']).LocalDateTime
    }
}

# Lo que enseña la tarjeta: Perfil y Uso, o $null en lo que no se sepa. UsoPerdido: la app de Claude
# parece haber dejado de guardar el uso ahí, o haberle cambiado el formato.
function Get-FichaEscritorio {
    [CmdletBinding()]
    param([string]$CarpetaDatos, [string]$CarpetaConfig)

    $historial = Read-HistorialUso $CarpetaDatos
    $uso = $historial.Uso
    $perfil = Get-PerfilEscritorio -CarpetaConfig $CarpetaConfig
    # Sin sesión iniciada es normal que no lleguen datos.
    $perdido = $historial.Irreconocible -or ($historial.Parado -and [bool]$perfil)
    # Si en esa ventana se ha cambiado de cuenta, uno de los dos puede ser aún de la anterior:
    # vale el más reciente, para no enseñar el correo de una con el uso de otra.
    if ($uso -and $perfil -and $uso.Organizacion -and $uso.Organizacion -ne $perfil.Organizacion) {
        if ($uso.Fecha -gt $perfil.Fecha) { $perfil = $null } else { $uso = $null }
    }
    [pscustomobject]@{ Perfil = $perfil; Uso = $uso; UsoPerdido = $perdido }
}

Export-ModuleMember -Function Get-EscritorioClaude, Start-EscritorioCuenta, Send-EnlaceEscritorio, Get-UsoEscritorio, Get-PerfilEscritorio, Get-FichaEscritorio
