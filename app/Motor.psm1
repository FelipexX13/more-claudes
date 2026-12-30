<#
  Motor.psm1: lo que hace «More Claudes» por dentro, sin ventanas propias.
  Guarda la lista de cuentas, busca Claude Code, pregunta si cada cuenta tiene sesión y abre las terminales.

  Cómo se separan las cuentas: Claude Code guarda el inicio de sesión, los ajustes y el historial en la
  carpeta que diga la variable CLAUDE_CONFIG_DIR. Una carpeta por cuenta da un inicio de sesión por cuenta.

  Los errores se lanzan con un mensaje pensado para enseñárselo tal cual al usuario.
  Guarda este archivo en UTF-8 con BOM: sin él, PowerShell 5.1 estropea las tildes.
#>

$ErrorActionPreference = 'Stop'
Import-Module ([Management.Automation.WildcardPattern]::Escape("$PSScriptRoot\Idioma.psm1"))

$script:PowerShell = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"

# Colores que se van dando a las cuentas nuevas.
$script:Colores = '#D97757', '#5B8DEF', '#3FA37C', '#B06FD8', '#E0A526', '#D8597A', '#3BA7B8', '#8A8F98'

# La lista de cuentas si falta cuentas.json.
$script:DatosIniciales = @'
{
  "version": 1,
  "rutaClaude": "",
  "abrirEn": "app",
  "cuentas": [
    { "id": "cuenta1", "nombre": "Cuenta 1", "color": "#D97757", "carpetaConfig": "", "carpetaTrabajo": "%USERPROFILE%" },
    { "id": "cuenta2", "nombre": "Cuenta 2", "color": "#5B8DEF", "carpetaConfig": "%USERPROFILE%\\.claude-cuentas\\cuenta2\\claude", "carpetaTrabajo": "%USERPROFILE%" }
  ]
}
'@


# ---------------------------------------------------------------------------
# cuentas.json: leer, comprobar y guardar
# ---------------------------------------------------------------------------

function Get-RutaCuentas {
    # MORECLAUDES_CONFIG permite probar con otro archivo sin tocar el de verdad.
    if ($env:MORECLAUDES_CONFIG) { return $env:MORECLAUDES_CONFIG }
    Join-Path (Split-Path $PSScriptRoot -Parent) 'cuentas.json'
}

function Get-Motivo($ErrorCapturado) {
    # El mensaje de fondo, sin la envoltura que le pone PowerShell.
    $ErrorCapturado.Exception.GetBaseException().Message
}

function Read-Datos {
    $ruta = Get-RutaCuentas
    if (-not (Test-Path -LiteralPath $ruta)) { return ($script:DatosIniciales.Replace('"Cuenta ', "`"$(T 'Cuenta') ") | ConvertFrom-Json) }

    try {
        # Si no es UTF-8 (guardado con otro editor), se lee con la codificación de Windows.
        try { $texto = [IO.File]::ReadAllText($ruta, (New-Object Text.UTF8Encoding $false, $true)) }
        catch [Text.DecoderFallbackException] { $texto = [IO.File]::ReadAllText($ruta, [Text.Encoding]::Default) }
    }
    catch { throw (T 'No se puede leer «{0}». {1}' $ruta (Get-Motivo $_)) }

    $datos = $null
    try { $datos = $texto | ConvertFrom-Json } catch { }
    if (-not $datos -or -not $datos.PSObject.Properties['cuentas']) {
        throw (T 'El archivo de cuentas está mal escrito: quizá le falte una coma o unas comillas, o una ruta tenga una sola barra (se escriben dobles: C:\\Carpeta). Corrígelo, o bórralo para empezar de cero. Está en «{0}».' $ruta)
    }

    $vistos = @{}
    foreach ($cuenta in @($datos.cuentas | Where-Object { $_ })) {
        $id = "$($cuenta.id)"
        # El id da nombre a la carpeta de la cuenta, así que solo admite letras sencillas.
        if ($id -notmatch '^[A-Za-z0-9_-]{1,40}$') { throw (T 'En cuentas.json hay una cuenta con el id «{0}». Usa solo letras sin tilde, números, guiones y guiones bajos.' $id) }
        if ($vistos[$id]) { throw (T 'En cuentas.json hay dos cuentas con el id «{0}». Cambia uno de los dos.' $id) }
        $vistos[$id] = $true
    }
    $datos
}

function Save-Datos($Datos) {
    $ruta = Get-RutaCuentas
    # Se apunta siempre, porque un archivo sin idioma es de cuando la app solo estaba en español.
    if (-not $Datos.PSObject.Properties['idioma']) { Set-Campo $Datos 'idioma' (Get-Idioma) }
    $texto = (ConvertTo-JsonLegible $Datos) + "`r`n"
    $nuevo = "$ruta.nuevo"
    try {
        # Se escribe aparte y se cambia al final: si algo falla a medias, el archivo bueno sigue entero.
        [void][IO.Directory]::CreateDirectory((Split-Path $ruta -Parent))
        [IO.File]::WriteAllText($nuevo, $texto, (New-Object Text.UTF8Encoding $false))
        if (Test-Path -LiteralPath $ruta) { [IO.File]::Replace($nuevo, $ruta, [NullString]::Value) }
        else { [IO.File]::Move($nuevo, $ruta) }
    }
    catch {
        $motivo = Get-Motivo $_
        Remove-Item -LiteralPath $nuevo -Force -ErrorAction SilentlyContinue
        throw (T 'No se han podido guardar los cambios en «{0}». Comprueba que ni el archivo ni la carpeta estén protegidos. {1}' $ruta $motivo)
    }
}

function ConvertTo-JsonLegible($Valor, [int]$Nivel = 0) {
    # ConvertTo-Json de PowerShell 5.1 cambia signos como ' y & por códigos y descoloca las líneas.
    # Este archivo también se edita a mano, así que se escribe limpio.
    $dentro = '  ' * ($Nivel + 1)
    $cierre = '  ' * $Nivel
    if ($null -eq $Valor) { return 'null' }
    if ($Valor -is [string]) {
        $t = $Valor.Replace('\', '\\').Replace('"', '\"')
        return '"' + [regex]::Replace($t, '[\x00-\x1f]', { param($m) '\u{0:x4}' -f [int]$m.Value[0] }) + '"'
    }
    if ($Valor -is [bool]) { return "$Valor".ToLowerInvariant() }
    if ($Valor -is [ValueType]) { return [Convert]::ToString($Valor, [cultureinfo]::InvariantCulture) }
    if ($Valor -is [Collections.IList]) {
        if ($Valor.Count -eq 0) { return '[]' }
        $partes = foreach ($v in $Valor) { $dentro + (ConvertTo-JsonLegible $v ($Nivel + 1)) }
        return "[`r`n" + ($partes -join ",`r`n") + "`r`n$cierre]"
    }
    $partes = foreach ($p in $Valor.PSObject.Properties) {
        $dentro + (ConvertTo-JsonLegible $p.Name) + ': ' + (ConvertTo-JsonLegible $p.Value ($Nivel + 1))
    }
    if (-not $partes) { return '{}' }
    "{`r`n" + (@($partes) -join ",`r`n") + "`r`n$cierre}"
}

function Expand-Ruta([string]$Ruta) {
    # "%USERPROFILE%\Mis cosas\" -> C:\Users\ana\Mis cosas
    $r = [Environment]::ExpandEnvironmentVariables($Ruta.Trim().Trim('"')).Replace('/', '\').TrimEnd('\')
    if ($r -match '^[A-Za-z]:$') { $r += '\' }
    $r
}

function Compress-Ruta([string]$Ruta) {
    # Al revés: así la ruta vale en otro PC con otro usuario.
    $r = Expand-Ruta $Ruta
    $perfil = Expand-Ruta $env:USERPROFILE
    if ($r -eq $perfil) { return '%USERPROFILE%' }
    if ($r.StartsWith("$perfil\", [StringComparison]::OrdinalIgnoreCase)) { return '%USERPROFILE%' + $r.Substring($perfil.Length) }
    $r
}

function Set-Campo($Objeto, [string]$Campo, $Valor) {
    if ($Objeto.PSObject.Properties[$Campo]) { $Objeto.$Campo = $Valor }
    else { $Objeto | Add-Member -NotePropertyName $Campo -NotePropertyValue $Valor }
}

function Confirm-Nombre([string]$Nombre) {
    $n = ($Nombre -replace '[\x00-\x1f]', ' ').Trim()
    if (-not $n) { throw (T 'Escribe un nombre para la cuenta.') }
    if ($n.Length -gt 40) { throw (T 'Ese nombre es demasiado largo: como mucho, 40 letras.') }
    $n
}

function Confirm-Color([string]$Color) {
    if ($Color -notmatch '^#[0-9A-Fa-f]{6}$') { throw (T 'El color «{0}» no vale. Tiene que ser como #D97757.' $Color) }
    $Color.ToUpperInvariant()
}


# ---------------------------------------------------------------------------
# Cuentas
# ---------------------------------------------------------------------------

function Get-CarpetaCuenta([string]$Id) {
    # Aquí viven los datos de cada cuenta: en el perfil de Windows, nunca en la carpeta de la app.
    "$(Expand-Ruta $env:USERPROFILE)\.claude-cuentas\$Id"
}

function ConvertTo-Cuenta($Dato) {
    $config = Expand-Ruta "$($Dato.carpetaConfig)"
    $trabajo = Expand-Ruta "$($Dato.carpetaTrabajo)"
    $nombre = "$($Dato.nombre)".Trim()
    [pscustomobject]@{
        Id                = "$($Dato.id)"
        Nombre            = if ($nombre) { $nombre } else { "$($Dato.id)" }
        Color             = if ("$($Dato.color)" -match '^#[0-9A-Fa-f]{6}$') { "$($Dato.color)" } else { $script:Colores[0] }
        CarpetaConfig     = $config
        CarpetaTrabajo    = if ($trabajo) { $trabajo } else { Expand-Ruta $env:USERPROFILE }
        CarpetaEscritorio = if ($config) { "$(Get-CarpetaCuenta $Dato.id)\escritorio" } else { '' }
        EsNormal          = -not $config
    }
}

function Get-Cuentas {
    [CmdletBinding()]
    param()
    foreach ($dato in @((Read-Datos).cuentas | Where-Object { $_ })) { ConvertTo-Cuenta $dato }
}

function Get-CuentaPorId([string]$Id) {
    $cuenta = Get-Cuentas | Where-Object { $_.Id -eq $Id }
    if (-not $cuenta) { throw (T 'Ya no hay ninguna cuenta «{0}» en la lista.' $Id) }
    $cuenta
}

function Add-Cuenta {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$Nombre,
        [string]$Color
    )
    $datos = Read-Datos
    $cuentas = @($datos.cuentas | Where-Object { $_ })
    $nombreBueno = Confirm-Nombre $Nombre

    if ($Color) { $colorBueno = Confirm-Color $Color }
    else {
        $colorBueno = $script:Colores | Where-Object { $cuentas.color -notcontains $_ } | Select-Object -First 1
        if (-not $colorBueno) { $colorBueno = $script:Colores[$cuentas.Count % $script:Colores.Count] }
    }

    # Tampoco se repite el id de una cuenta quitada cuya carpeta siga en el disco:
    # la cuenta nueva aparecería con la sesión de la antigua.
    $n = 1
    while (($cuentas.id -contains "cuenta$n") -or (Test-Path -LiteralPath (Get-CarpetaCuenta "cuenta$n"))) { $n++ }

    $nueva = [pscustomobject][ordered]@{
        id             = "cuenta$n"
        nombre         = $nombreBueno
        color          = $colorBueno
        carpetaConfig  = Compress-Ruta "$(Get-CarpetaCuenta "cuenta$n")\claude"
        carpetaTrabajo = '%USERPROFILE%'
    }
    $datos.cuentas = $cuentas + $nueva
    Save-Datos $datos
    ConvertTo-Cuenta $nueva
}

function Set-Cuenta {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Id,
        [AllowEmptyString()][string]$Nombre,
        [string]$Color,
        [AllowEmptyString()][string]$CarpetaTrabajo
    )
    $antes = Get-CuentaPorId $Id
    $datos = Read-Datos
    $dato = $datos.cuentas | Where-Object { $_.id -eq $Id }

    if ($PSBoundParameters.ContainsKey('Nombre')) { Set-Campo $dato 'nombre' (Confirm-Nombre $Nombre) }
    if ($PSBoundParameters.ContainsKey('Color')) { Set-Campo $dato 'color' (Confirm-Color $Color) }
    if ($PSBoundParameters.ContainsKey('CarpetaTrabajo')) {
        $carpeta = Expand-Ruta $CarpetaTrabajo
        if (-not $carpeta) { $carpeta = Expand-Ruta $env:USERPROFILE }
        # Si la carpeta es la de antes no se comprueba: se puede cambiar el nombre aunque ya no exista.
        if ($carpeta -ne $antes.CarpetaTrabajo) {
            if ($carpeta -notmatch '^([A-Za-z]:\\|\\\\[^\\]+\\[^\\]+)') { throw (T 'Escribe la ruta completa de la carpeta, por ejemplo C:\Proyectos. «{0}» no lo es.' $CarpetaTrabajo) }
            if (-not (Test-Path -LiteralPath $carpeta -PathType Container)) { throw (T 'La carpeta «{0}» no existe.' $carpeta) }
        }
        Set-Campo $dato 'carpetaTrabajo' (Compress-Ruta $carpeta)
    }

    Save-Datos $datos
    ConvertTo-Cuenta $dato
}

function Remove-Cuenta {
    # La quita de la lista. Su carpeta se queda en el disco, con su sesión y su historial.
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Id)
    [void](Get-CuentaPorId $Id)
    $datos = Read-Datos
    $datos.cuentas = @($datos.cuentas | Where-Object { $_ -and $_.id -ne $Id })
    Save-Datos $datos
}


# ---------------------------------------------------------------------------
# Dónde se abren las cuentas
# ---------------------------------------------------------------------------

function Get-Modo {
    # 'app': la app de escritorio de Claude. 'terminal': Claude Code en una terminal.
    [CmdletBinding()]
    param()
    if ("$((Read-Datos).abrirEn)" -eq 'terminal') { 'terminal' } else { 'app' }
}

function Set-Idioma {
    # El de la ventana y las terminales. Mientras no se elija, es el de Windows: ver Get-Idioma, en Idioma.psm1.
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateSet('es', 'en')][string]$Idioma)
    $datos = Read-Datos
    Set-Campo $datos 'idioma' $Idioma
    Save-Datos $datos
}

function Set-Modo {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateSet('app', 'terminal')][string]$Modo)
    $datos = Read-Datos
    Set-Campo $datos 'abrirEn' $Modo
    Save-Datos $datos
}


# ---------------------------------------------------------------------------
# GitHub: la gráfica de contribuciones
# ---------------------------------------------------------------------------

function Get-GitHub {
    # De quién es la gráfica (vacío si no se ha conectado) y de qué color (vacío si no se ha elegido).
    [CmdletBinding()]
    param()
    $datos = Read-Datos
    [pscustomobject]@{
        Usuario = "$($datos.github)"
        Color   = if ("$($datos.colorGitHub)" -match '^#[0-9A-Fa-f]{6}$') { "$($datos.colorGitHub)" } else { '' }
    }
}

function Set-ColorGitHub {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Color)
    $datos = Read-Datos
    Set-Campo $datos 'colorGitHub' (Confirm-Color $Color)
    Save-Datos $datos
}

function Set-UsuarioGitHub {
    # Comprueba que el usuario existe, lo guarda y devuelve sus contribuciones. Vacío, quita la gráfica.
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Usuario)
    # También vale pegar la dirección del perfil o escribirlo con la @.
    $u = $Usuario.Trim() -replace '^(https?://)?(www\.)?github\.com/', '' -replace '^@', '' -replace '[/?#].*$', ''
    $dias = @()
    if ($Usuario) { $dias = @(Get-ContribucionesGitHub $u) }
    $datos = Read-Datos
    Set-Campo $datos 'github' $u
    Save-Datos $datos
    [pscustomobject]@{ Usuario = $u; Dias = $dias }
}

function Get-ContribucionesGitHub {
    # Los días del último año, en orden: fecha, cuántas contribuciones y nivel de color (de 0 a 4).
    # Sale de la página pública del perfil, así que no hace falta iniciar sesión. GitHub no documenta esa página.
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Usuario)
    if ($Usuario -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,38}$') { throw (T '«{0}» no es un usuario de GitHub. Es lo que sale en la dirección de tu perfil, después de github.com/.' $Usuario) }
    # MORECLAUDES_GITHUB permite probar con una página guardada, sin internet.
    if ($env:MORECLAUDES_GITHUB) { $pagina = [IO.File]::ReadAllText($env:MORECLAUDES_GITHUB) }
    else {
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        # La cabecera es la que manda la web de GitHub. Sin ella, si el usuario no existe se corta la conexión en vez de dar un 404.
        try { $pagina = (Invoke-WebRequest "https://github.com/users/$Usuario/contributions" -Headers @{ 'X-Requested-With' = 'XMLHttpRequest' } -UseBasicParsing -TimeoutSec 20).Content }
        catch {
            if ($_.Exception.Response.StatusCode -eq 404) { throw (T 'No hay ningún usuario «{0}» en GitHub.' $Usuario) }
            throw (T 'No se ha podido leer GitHub. Comprueba la conexión y prueba otra vez. {0}' (Get-Motivo $_))
        }
    }

    # El número de cada día solo está en su etiqueta: «13 contributions on October 20th.».
    $cuantas = @{}
    foreach ($m in [regex]::Matches($pagina, '<tool-tip[^>]*\bfor="([^"]+)"[^>]*>\s*([\d,]+) contribution')) {
        $cuantas[$m.Groups[1].Value] = [int]$m.Groups[2].Value.Replace(',', '')
    }
    $dias = @(foreach ($m in [regex]::Matches($pagina, '<td[^>]*\bdata-date="([\d-]{10})"[^>]*>')) {
        $id = [regex]::Match($m.Value, '\bid="([^"]+)"').Groups[1].Value
        [pscustomobject]@{
            Fecha   = [datetime]::ParseExact($m.Groups[1].Value, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture)
            Cuantas = [int]$cuantas[$id]
            Nivel   = [int][regex]::Match($m.Value, '\bdata-level="([0-4])"').Groups[1].Value
        }
    })
    # Días con color y sin número, o al revés: la página ha cambiado. Mejor decirlo que enseñar ceros.
    if (-not $dias -or ($dias | Where-Object { [bool]$_.Nivel -ne [bool]$_.Cuantas })) {
        throw (T 'GitHub ha contestado sin la gráfica. Puede que el perfil sea privado o que GitHub haya cambiado su página; mira si hay una versión nueva de More Claudes.')
    }
    $dias | Sort-Object Fecha
}


# ---------------------------------------------------------------------------
# Entorno: que a cada cuenta no le llegue nada de otra
# ---------------------------------------------------------------------------

# Estas se quitan siempre, aunque estén definidas en Windows, porque cambian con qué cuenta se entra.
$script:CambianDeCuenta = @(
    'TOKEN(?!S)', 'API_KEY(?!_HELPER)', 'OAUTH', 'SECRET', 'CUSTOM_HEADERS', 'BASE_URL', 'UNIX_SOCKET'
    'CONFIG_DIR$', 'PROFILE', 'ORGANIZATION', 'WORKSPACE', 'FEDERATION', 'IDENTITY', 'ACCOUNT', 'USER_EMAIL'
    'SESSION_ID', 'CHILD_SESSION', 'ENTRYPOINT', 'PROVIDER_MANAGED', '^CLAUDECODE$', '^CLAUDE_CODE_SIMPLE$'
    '^CLAUDE_CODE_USE_(BEDROCK|VERTEX|FOUNDRY|MANTLE|ANTHROPIC_AWS|ANTHROPIC_GOOGLE_CLOUD)$'
) -join '|'

# Claude Code también pone estas en los programas que lanza. Solo se miran si la app se abrió desde Claude.
$script:PuestasPorClaude = 'AI_AGENT', 'API_TIMEOUT_MS', 'DISABLE_AUTOUPDATER', 'GIT_ASKPASS', 'GIT_EDITOR', 'GIT_TERMINAL_PROMPT',
    'MCP_CONNECTION_NONBLOCKING', 'MCP_SERVER_CONNECTION_BATCH_SIZE', 'NO_COLOR', 'NODE_USE_SYSTEM_CA', 'USE_LOCAL_OAUTH', 'USE_STAGING_OAUTH'

function Get-EntornoWindows {
    # Las variables definidas en Windows: las del equipo y, por encima, las del usuario.
    $todas = @{}
    foreach ($ambito in 'Machine', 'User') {
        $variables = [Environment]::GetEnvironmentVariables($ambito)
        foreach ($nombre in $variables.Keys) { $todas[$nombre] = $variables[$nombre] }
    }
    $todas
}

function Get-EntornoCuenta {
    # Los cambios que hay que hacer en las variables para abrir una cuenta: nombre = valor, o nombre = $null para quitarla.
    # Las CLAUDE* y ANTHROPIC_* se dejan como están en Windows, menos las que cambian de cuenta, que se quitan.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Cuenta,
        [Collections.IDictionary]$Actual = [Environment]::GetEnvironmentVariables(),
        [Collections.IDictionary]$Windows = (Get-EntornoWindows)
    )
    $cambios = @{}
    $desdeClaude = $Actual.Contains('CLAUDECODE') -or $Actual.Contains('AI_AGENT')
    foreach ($nombre in @($Actual.Keys) + @($Windows.Keys)) {
        $toca = ($nombre -match '^(CLAUDE|ANTHROPIC_)') -or ($desdeClaude -and $script:PuestasPorClaude -contains $nombre)
        if (-not $toca) { continue }
        if ($Windows.Contains($nombre) -and $nombre -notmatch $script:CambianDeCuenta) { $cambios[$nombre] = $Windows[$nombre] }
        else { $cambios[$nombre] = $null }
    }
    if ($Cuenta.CarpetaConfig) { $cambios['CLAUDE_CONFIG_DIR'] = $Cuenta.CarpetaConfig }
    $cambios
}


# ---------------------------------------------------------------------------
# Claude Code: dónde está y con qué cuenta ha entrado
# ---------------------------------------------------------------------------

function Invoke-Claude {
    # Ejecuta claude sin ventana y devuelve lo que escribe. $null si no contesta a tiempo.
    # Con -Hasta se cierra en cuanto ese bloque da $true, sin esperar a que acabe.
    param([string]$Ruta, [string]$Argumentos, [Collections.IDictionary]$Entorno = @{}, [string]$Carpeta = $env:USERPROFILE, [int]$Segundos = 20, [scriptblock]$Hasta)
    $i = New-Object Diagnostics.ProcessStartInfo
    if ($Ruta -match '\.(cmd|bat)$') { $i.FileName = $env:ComSpec; $i.Arguments = "/d /s /c `"`"$Ruta`" $Argumentos`"" }
    else { $i.FileName = $Ruta; $i.Arguments = $Argumentos }
    $i.WorkingDirectory = $Carpeta
    $i.UseShellExecute = $false
    $i.CreateNoWindow = $true
    $i.RedirectStandardInput = $i.RedirectStandardOutput = $i.RedirectStandardError = $true
    $i.StandardOutputEncoding = $i.StandardErrorEncoding = [Text.Encoding]::UTF8
    # Se cambia el entorno del proceso hijo, no el de la ventana: ella puede preguntar por dos cuentas a la vez.
    foreach ($nombre in $Entorno.Keys) {
        if ($null -eq $Entorno[$nombre]) { $i.EnvironmentVariables.Remove($nombre) } else { $i.EnvironmentVariables[$nombre] = $Entorno[$nombre] }
    }
    try { $p = [Diagnostics.Process]::Start($i) }
    catch { throw (T 'Windows no ha podido abrir Claude Code, que está en «{0}». {1}' $Ruta (Get-Motivo $_)) }
    try {
        $p.StandardInput.Close()
        $salida = $p.StandardOutput.ReadToEndAsync()
        $errores = $p.StandardError.ReadToEndAsync()
        $limite = (Get-Date).AddSeconds($Segundos)
        while ($Hasta -and -not $p.WaitForExit(400) -and (Get-Date) -lt $limite) {
            if (& $Hasta) { [void]$p.WaitForExit(1500); break }     # un momento más, por si está terminando de guardar
        }
        if (-not $p.WaitForExit([math]::Max(0, ($limite - (Get-Date)).TotalMilliseconds * [int](-not $Hasta)))) {
            # Se cierra ese proceso y los que haya abierto él, ninguno más.
            Start-Process taskkill.exe -ArgumentList "/PID $($p.Id) /T /F" -WindowStyle Hidden -Wait
            return $null
        }
        [pscustomobject]@{ Codigo = $p.ExitCode; Salida = $salida.Result; Errores = $errores.Result }
    }
    finally { $p.Dispose() }
}

function Get-CopiasDeLaApp {
    # La app de escritorio trae su propio Claude Code y lo cambia de carpeta en cada versión.
    # Según la versión de la app y de Windows, esa carpeta está en un sitio u otro.
    $raices = "$env:LOCALAPPDATA\Claude-Data\*\claude-code",
              "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Local\Claude-Data\*\claude-code",
              "$env:APPDATA\Claude\claude-code",
              "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Roaming\Claude\claude-code"
    $copias = foreach ($raiz in $raices) {
        foreach ($archivo in @(Get-Item -Path "$raiz\*\claude.exe", "$raiz\*\*\claude.exe" -ErrorAction SilentlyContinue)) {
            if ($archivo.FullName -match '\\claude-code\\(\d+(\.\d+){1,3})\\') {
                [pscustomobject]@{ Ruta = $archivo.FullName; Version = [version]$Matches[1]; Fecha = $archivo.LastWriteTime }
            }
        }
    }
    $copias | Sort-Object Version, Fecha -Descending | ForEach-Object { $_.Ruta }
}

function Get-VersionClaude([string]$Ruta) {
    # La versión, o $null si no es un Claude Code que funcione (la app de escritorio también se llama claude.exe).
    if (-not $script:Versiones) { $script:Versiones = @{} }
    $clave = "$Ruta|$([IO.File]::GetLastWriteTimeUtc($Ruta).Ticks)"
    if (-not $script:Versiones.ContainsKey($clave)) {
        $version = $null
        $ficha = [Diagnostics.FileVersionInfo]::GetVersionInfo($Ruta)
        if ($ficha.ProductName -eq 'Claude Code') { $version = $ficha.ProductVersion }
        elseif ($ficha.ProductName -ne 'Claude') {
            $r = try { Invoke-Claude -Ruta $Ruta -Argumentos '--version' -Segundos 15 } catch { $null }
            if ($r -and $r.Salida -match '(\d+\.\d+\.\d+)\S*\s+\(Claude Code\)') { $version = $Matches[1] }
        }
        if ($version -match '^\d+\.\d+\.\d+') { $version = $Matches[0] }
        $script:Versiones[$clave] = $version
    }
    $script:Versiones[$clave]
}

function Find-Claude {
    [CmdletBinding()]
    param()
    $sitios = @()
    $escrita = Expand-Ruta "$((Read-Datos).rutaClaude)"
    if ($escrita) { $sitios += , @($escrita, 'cuentas.json') }
    foreach ($c in @(Get-Command claude -CommandType Application -All -ErrorAction SilentlyContinue)) {
        # En WindowsApps están los accesos de la app de escritorio, no Claude Code.
        if ($c.Source -match '\.(exe|cmd|bat)$' -and $c.Source -notmatch '\\Microsoft\\WindowsApps\\') { $sitios += , @($c.Source, 'PATH') }
    }
    $sitios += , @("$env:USERPROFILE\.local\bin\claude.exe", 'instalador oficial')
    $sitios += , @("$env:APPDATA\npm\claude.cmd", 'npm')
    foreach ($copia in Get-CopiasDeLaApp) { $sitios += , @($copia, 'app de escritorio') }

    foreach ($sitio in $sitios) {
        if (-not (Test-Path -LiteralPath $sitio[0] -PathType Leaf)) { continue }
        $version = Get-VersionClaude $sitio[0]
        if ($version) { return [pscustomobject]@{ Ruta = $sitio[0]; Origen = $sitio[1]; Version = $version } }
    }
    $null
}

function ConvertTo-Fecha($Valor) {
    # Claude da las fechas en texto o en milisegundos desde 1970.
    if (-not $Valor) { return $null }
    if ($Valor -is [datetime]) { return $Valor.ToLocalTime() }
    try {
        if ("$Valor" -match '^\d{12,}$') { return [DateTimeOffset]::FromUnixTimeMilliseconds([long]$Valor).LocalDateTime }
        [DateTimeOffset]::Parse("$Valor", [cultureinfo]::InvariantCulture).LocalDateTime
    }
    catch { $null }
}

function Get-EstadoCuenta {
    # Detalle es una aclaración corta; queda vacío si no hay nada que añadir.
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Id)
    $cuenta = Get-CuentaPorId $Id
    $estado = [pscustomobject]@{ Id = $cuenta.Id; Iniciada = $false; Correo = ''; Plan = ''; Detalle = ''; Organizacion = '' }

    $claude = Find-Claude
    if (-not $claude) { $estado.Detalle = (T 'Falta Claude Code en este PC.'); return $estado }
    # Sin carpeta todavía no puede haber sesión, y así no se crea solo por preguntar.
    if ($cuenta.CarpetaConfig -and -not (Test-Path -LiteralPath $cuenta.CarpetaConfig)) { return $estado }

    $carpeta = if (Test-Path -LiteralPath $cuenta.CarpetaTrabajo -PathType Container) { $cuenta.CarpetaTrabajo } else { $env:USERPROFILE }
    $r = Invoke-Claude -Ruta $claude.Ruta -Argumentos 'auth status --json' -Entorno (Get-EntornoCuenta $cuenta) -Carpeta $carpeta
    $dato = $null
    if ($r -and $r.Salida -match '(?s)\{.*\}') { try { $dato = $Matches[0] | ConvertFrom-Json } catch { } }
    if (-not $dato -or -not $dato.PSObject.Properties['loggedIn']) { throw (T 'Claude no ha sabido decir si «{0}» tiene la sesión iniciada. Prueba otra vez; si sigue igual, actualiza Claude Code.' ($cuenta.Nombre)) }

    # Si estuviera mirando otra carpeta, los datos serían de otra cuenta.
    $esperada = Get-CarpetaReal $cuenta
    if ($dato.configDirectory -and (Expand-Ruta $dato.configDirectory).Normalize() -ne $esperada.Normalize()) {
        throw (T '«{0}» debería usar la carpeta «{1}», pero Claude está usando «{2}». Revisa la variable CLAUDE_CONFIG_DIR en los ajustes de Claude.' ($cuenta.Nombre) $esperada ($dato.configDirectory))
    }

    $estado.Iniciada = [bool]$dato.loggedIn
    if (-not $estado.Iniciada) { return $estado }
    $estado.Correo = "$($dato.email)"
    $estado.Organizacion = "$($dato.orgId)"
    if ($dato.subscriptionType) { $estado.Plan = [cultureinfo]::InvariantCulture.TextInfo.ToTitleCase("$($dato.subscriptionType)".Replace('_', ' ')) }

    $fin = ConvertTo-Fecha $dato.loginExpiresAt
    if ($fin -and $fin -lt (Get-Date)) {
        $estado.Iniciada = $false
        $estado.Detalle = (T 'La sesión caducó el {0}. Vuelve a iniciarla.' ($fin.ToString('dd/MM/yyyy')))
    }
    elseif ($fin -and $fin -lt (Get-Date).AddDays(7)) { $estado.Detalle = (T 'La sesión caduca el {0}.' ($fin.ToString('dd/MM/yyyy'))) }
    elseif ($dato.authMethod -and $dato.authMethod -ne 'claude.ai') { $estado.Detalle = (T 'Entra con una clave de API: gasta saldo aparte, no el plan de Claude.') }
    $estado
}

function ConvertTo-Reinicio([string]$Texto) {
    # «Dec 23, 11:50pm», ya en la hora de este PC. El año solo viene si no es el actual.
    if ($Texto -notmatch '^([A-Z][a-z]{2}) (\d{1,2})(?:, (\d{4}))?,? (\d{1,2})(?::(\d{2}))?([ap]m)') { return $null }
    $anio = if ($Matches[3]) { $Matches[3] } else { (Get-Date).Year }
    $minutos = if ($Matches[5]) { $Matches[5] } else { '00' }
    try { [datetime]::ParseExact("$($Matches[1]) $($Matches[2]) $anio $($Matches[4]):$minutos$($Matches[6])", 'MMM d yyyy h:mmtt', [cultureinfo]::InvariantCulture) }
    catch { $null }
}

function Read-UsoApuntado($Cuenta) {
    # El uso que Claude Code deja apuntado en su .claude.json cada vez que lo consulta, o nada.
    # Anthropic no lo documenta: si cambia, Get-UsoCuenta lee la respuesta de /usage.
    $carpeta = if ($Cuenta.CarpetaConfig) { $Cuenta.CarpetaConfig } else { $env:USERPROFILE }
    try {
        # ConvertFrom-Json falla con nombres que solo cambian en las mayúsculas, y en ese archivo los hay.
        Add-Type -AssemblyName System.Web.Extensions
        $lector = New-Object System.Web.Script.Serialization.JavaScriptSerializer
        $lector.MaxJsonLength = [int]::MaxValue
        $datos = $lector.DeserializeObject([IO.File]::ReadAllText("$carpeta\.claude.json", [Text.Encoding]::UTF8))
        $apunte = $datos['cachedUsageUtilization']
        $perfil = $datos['oauthAccount']
        # Si se ha cambiado de cuenta, el apunte puede ser de la anterior.
        if (-not $apunte -or -not $perfil -or $apunte['accountUuid'] -ne $perfil['accountUuid']) { return }
        $uso = [pscustomobject]@{
            Sesion = $null; Semana = $null; ReinicioSesion = $null; ReinicioSemana = $null
            Fecha = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$apunte['fetchedAtMs']).LocalDateTime
            Organizacion = "$($perfil['organizationUuid'])"
        }
        foreach ($par in @('Sesion', 'five_hour'), @('Semana', 'seven_day')) {
            $limite = $apunte['utilization'][$par[1]]
            if (-not $limite -or $null -eq $limite['utilization']) { continue }
            $uso.($par[0]) = [int][math]::Floor($limite['utilization'])
            if ($limite['resets_at']) { $uso."Reinicio$($par[0])" = [DateTimeOffset]::Parse($limite['resets_at'], [cultureinfo]::InvariantCulture).LocalDateTime }
        }
    }
    catch { return }    # no está, no se entiende o se está escribiendo ahora mismo
    if ($null -ne $uso.Sesion -or $null -ne $uso.Semana) { $uso }
}

function Get-UsoCuenta {
    # Cuánto lleva gastado del plan y cuándo se reinicia, preguntándoselo a Claude Code con /usage. Lo contesta
    # el propio programa, sin mandar nada a ningún modelo, así que no gasta uso.
    # No devuelve nada si la cuenta no ha iniciado sesión en la terminal o si Claude no contesta. Si contesta
    # pero el uso no aparece por ningún lado, devuelve solo Ilegible: puede ser pasajero o que lo hayan cambiado.
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Id)
    $cuenta = Get-CuentaPorId $Id
    if ($cuenta.CarpetaConfig -and -not (Test-Path -LiteralPath $cuenta.CarpetaConfig)) { return }
    $claude = Find-Claude
    if (-not $claude) { return }

    # Claude Code apunta el uso a los pocos segundos y luego, antes de contestar, repasa los chats de los últimos
    # 7 días: con varios GB tarda minutos. Por eso se lee el apunte y se le corta ahí. Si lo tiene de hace un rato
    # puede que no lo consulte otra vez, y entonces vale ese.
    $desde = Get-Date
    $apuntado = {
        $a = Read-UsoApuntado $cuenta
        if ($a -and ($a.Fecha -ge $desde -or (((Get-Date) - $desde).TotalSeconds -gt 10 -and $a.Fecha -gt $desde.AddMinutes(-10)))) { $a }
    }
    $uso = Read-UsoApuntado $cuenta
    if ($uso -and $uso.Fecha -gt $desde.AddSeconds(-30)) { return $uso }
    # Sin los servidores MCP ni los ajustes del usuario (ganchos, complementos) contesta en la mitad de tiempo.
    $r = Invoke-Claude -Ruta $claude.Ruta -Argumentos '-p "/usage" --no-session-persistence --strict-mcp-config --setting-sources project' `
        -Entorno (Get-EntornoCuenta $cuenta) -Carpeta ([IO.Path]::GetTempPath()) -Segundos 100 -Hasta $apuntado
    $uso = & $apuntado
    if ($uso) { return $uso }
    if (-not $r) { return }
    $uso = [pscustomobject]@{ Sesion = $null; Semana = $null; ReinicioSesion = $null; ReinicioSemana = $null; Fecha = Get-Date; Organizacion = '' }
    foreach ($linea in $r.Salida -split "`r?`n") {
        if ($linea -notmatch '^Current (session|week \(all models\)): (\d+)% used(?:.*? resets (.+))?$') { continue }
        $cual = if ($Matches[1] -eq 'session') { 'Sesion' } else { 'Semana' }
        $reinicio = $Matches[3]
        $uso.$cual = [int]$Matches[2]
        if ($reinicio) { $uso."Reinicio$cual" = ConvertTo-Reinicio $reinicio }
    }
    if ($null -eq $uso.Sesion -and $null -eq $uso.Semana) {
        # Sin sesión, o con una clave de API, no hay uso del plan que enseñar.
        $estado = Get-EstadoCuenta $Id
        if ($r.Codigo -eq 0 -and $estado.Iniciada -and $estado.Plan) { return [pscustomobject]@{ Ilegible = $true } }
        return
    }
    # La terminal puede haber entrado con otra cuenta que la app: quien pinta la tarjeta lo comprueba con esto.
    $uso.Organizacion = (Get-EstadoCuenta $Id).Organizacion
    $uso
}

function Get-CarpetaReal($Cuenta) {
    if ($Cuenta.CarpetaConfig) { $Cuenta.CarpetaConfig } else { "$(Expand-Ruta $env:USERPROFILE)\.claude" }
}

function Test-MismaSesion($A, $B) {
    # Un mismo correo puede tener el plan personal y el de una empresa: eso son dos cuentas distintas.
    [bool]($A.Iniciada -and $B.Iniciada -and $A.Correo -and $A.Correo -eq $B.Correo -and $A.Organizacion -eq $B.Organizacion)
}


# ---------------------------------------------------------------------------
# Navegador en ventana privada, para iniciar sesión
# ---------------------------------------------------------------------------

$script:Navegadores = @(
    @{ Exe = 'msedge.exe';   Nombre = 'Edge';    Privada = '--inprivate' }
    @{ Exe = 'chrome.exe';   Nombre = 'Chrome';  Privada = '--incognito' }
    @{ Exe = 'firefox.exe';  Nombre = 'Firefox'; Privada = '-private-window' }
    @{ Exe = 'brave.exe';    Nombre = 'Brave';   Privada = '--incognito' }
    @{ Exe = 'vivaldi.exe';  Nombre = 'Vivaldi'; Privada = '--incognito' }
    @{ Exe = 'opera.exe';    Nombre = 'Opera';   Privada = '--private' }
    @{ Exe = 'launcher.exe'; Nombre = 'Opera';   Privada = '--private' }
)

function Get-NavegadorPrivado {
    # El navegador predeterminado si sabemos abrirlo en privado; si no, el primero de la lista que esté instalado.
    [CmdletBinding()]
    param()
    # Para usar otro: define MORECLAUDES_NAVEGADOR (ruta) y MORECLAUDES_PRIVADA (opción).
    if ($env:MORECLAUDES_NAVEGADOR) { return [pscustomobject]@{ Nombre = (T 'tu navegador'); Ruta = $env:MORECLAUDES_NAVEGADOR; Privada = $env:MORECLAUDES_PRIVADA } }

    $rutas = @()
    $https = 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https'
    foreach ($clave in "$https\UserChoiceLatest\ProgId", "$https\UserChoice") {
        $progId = (Get-ItemProperty -Path $clave -ErrorAction SilentlyContinue).ProgId
        if (-not $progId) { continue }
        $orden = (Get-ItemProperty -Path "Registry::HKEY_CLASSES_ROOT\$progId\shell\open\command" -ErrorAction SilentlyContinue).'(default)'
        if ($orden -match '^\s*"?([^"]+?\.exe)') { $rutas += $Matches[1] }
    }
    foreach ($n in $script:Navegadores) {
        foreach ($raiz in 'HKCU:', 'HKLM:') {
            $ruta = (Get-ItemProperty -Path "$raiz\Software\Microsoft\Windows\CurrentVersion\App Paths\$($n.Exe)" -ErrorAction SilentlyContinue).'(default)'
            if ($ruta) { $rutas += $ruta.Trim('"') }
        }
    }
    foreach ($ruta in $rutas) {
        $n = $script:Navegadores | Where-Object { $_.Exe -eq (Split-Path $ruta -Leaf) }
        if ($n -and (Test-Path -LiteralPath $ruta)) { return [pscustomobject]@{ Nombre = $n.Nombre; Ruta = $ruta; Privada = $n.Privada } }
    }
    $null
}


# ---------------------------------------------------------------------------
# Abrir terminales
# ---------------------------------------------------------------------------

function ConvertTo-Argumento([string]$Texto) {
    # Entre comillas, como las lee Windows: \" para una comilla, y doble la barra final.
    '"' + ($Texto -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Get-WindowsTerminal {
    $wt = Get-Command wt.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($wt) { return $wt.Source }
    $ruta = "$env:LOCALAPPDATA\Microsoft\WindowsApps\wt.exe"
    if (Test-Path -LiteralPath $ruta) { $ruta }
}

function Get-OrdenSesion($Cuenta) {
    # Lo que se ejecuta dentro de cada terminal.
    $partes = '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$PSScriptRoot\Sesion.ps1", '-Id', $Cuenta.Id
    if ($env:MORECLAUDES_CONFIG) { $partes += '-Config', $env:MORECLAUDES_CONFIG }
    $partes
}

function Get-OrdenTerminal([object[]]$Cuentas) {
    # Para Windows Terminal: la primera cuenta en una pestaña y las demás partiendo esa pestaña en columnas.
    $total = $Cuentas.Count
    $trozos = for ($i = 0; $i -lt $total; $i++) {
        $c = $Cuentas[$i]
        if ($i -eq 0) { $partes = @('new-tab') }
        else {
            # Cada corte se hace sobre la última columna; con estas proporciones quedan todas iguales.
            $trozo = ($total - $i) / ($total - $i + 1)
            $partes = 'split-pane', '--vertical', '--size', $trozo.ToString('0.####', [cultureinfo]::InvariantCulture)
        }
        # El título queda fijo con el nombre de la cuenta: sin esto, Claude lo cambiaría.
        $partes += '--title', $c.Nombre, '--suppressApplicationTitle', '--tabColor', $c.Color
        if (Test-Path -LiteralPath $c.CarpetaTrabajo -PathType Container) { $partes += '--startingDirectory', $c.CarpetaTrabajo }
        $partes += $script:PowerShell
        $partes += Get-OrdenSesion $c
        # Windows Terminal separa sus órdenes con «;», así que los de los nombres y rutas van con barra delante.
        ($partes | ForEach-Object { ConvertTo-Argumento $_.Replace(';', '\;') }) -join ' '
    }
    $ventana = if ($total -gt 1) { '-w new --maximized ' } else { '-w new ' }
    $orden = $ventana + (@($trozos) -join ' ; ')
    if ($total -gt 1) { $orden += ' ; focus-pane --target 0' }
    $orden
}

function Open-Terminal([object[]]$Cuentas) {
    $wt = Get-WindowsTerminal
    if ($wt) {
        try { Start-Process -FilePath $wt -ArgumentList (Get-OrdenTerminal $Cuentas); return }
        catch { }   # Windows Terminal está pero no arranca: se abre como si no estuviera.
    }
    foreach ($c in $Cuentas) {
        $orden = (Get-OrdenSesion $c | ForEach-Object { ConvertTo-Argumento $_ }) -join ' '
        try { Start-Process -FilePath $script:PowerShell -ArgumentList $orden }
        catch { throw (T 'No se ha podido abrir la terminal. {0}' (Get-Motivo $_)) }
    }
}

function Confirm-HayClaude {
    if (-not (Find-Claude)) { throw (T 'Falta Claude Code en este PC. Instálalo desde esta ventana y vuelve a probar.') }
}

function Start-Cuenta {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Id)
    $cuenta = Get-CuentaPorId $Id
    Confirm-HayClaude
    Open-Terminal @($cuenta)
}

function Start-TodasLasCuentas {
    [CmdletBinding()]
    param()
    $cuentas = @(Get-Cuentas)
    if ($cuentas.Count -eq 0) { throw (T 'No hay ninguna cuenta en la lista. Añade una primero.') }
    Confirm-HayClaude
    Open-Terminal $cuentas
}

function Get-OrdenInstalador {
    # El instalador oficial de Claude Code. No pide permisos de administrador.
    $texto = "Write-Host '$(T 'Instalando Claude Code...')'; irm https://claude.ai/install.ps1 | iex; Write-Host ''; Write-Host '$(T 'Si no ha salido ningún error, cierra esta ventana y vuelve a More Claudes.')'"
    '-NoProfile -ExecutionPolicy Bypass -NoExit -Command ' + (ConvertTo-Argumento $texto)
}

function Install-ClaudeCode {
    [CmdletBinding()]
    param()
    try { Start-Process -FilePath $script:PowerShell -ArgumentList (Get-OrdenInstalador) }
    catch { throw (T 'No se ha podido abrir el instalador. {0}' (Get-Motivo $_)) }
}


# ---------------------------------------------------------------------------
# Avisos
# ---------------------------------------------------------------------------

function Join-Nombres([object[]]$Cuentas) {
    # «Una», «Dos» y «Tres»
    $n = @($Cuentas | ForEach-Object { T '«{0}»' $_.Nombre })
    if ($n.Count -lt 2) { return "$n" }
    ($n[0..($n.Count - 2)] -join ', ') + (T ' y ') + $n[-1]
}

function Get-Avisos {
    # Con -Estados (lo que devuelve Get-EstadoCuenta) avisa también si dos cuentas han entrado con la misma.
    # Con -Modo app se salta lo que solo importa en la terminal: carpetas de trabajo y Claude Code.
    [CmdletBinding()]
    param([object[]]$Estados, [string]$Modo = 'terminal')
    $enTerminal = $Modo -ne 'app'
    $datos = Read-Datos
    $cuentas = @(Get-Cuentas)
    $app = Split-Path $PSScriptRoot -Parent

    foreach ($g in @($cuentas | Group-Object { (Get-CarpetaReal $_).ToLowerInvariant() } | Where-Object Count -gt 1)) {
        (T '{0} guardan sus datos en la misma carpeta, así que entran con la misma cuenta. Cambia «carpetaConfig» en cuentas.json para que cada una tenga la suya.' (Join-Nombres $g.Group))
    }
    $vistas = @()
    foreach ($e in @($Estados | Where-Object { $_ -and $_.Iniciada })) {
        $igual = $vistas | Where-Object { Test-MismaSesion $_ $e } | Select-Object -First 1
        if ($igual) { (T '{0} han entrado con la misma cuenta de Claude ({1}). En una de ellas, escribe /logout y vuelve a abrirla para entrar con la otra.' (Join-Nombres @($cuentas | Where-Object { $_.Id -in $igual.Id, $e.Id })) ($e.Correo)) }
        $vistas += $e
    }
    foreach ($c in $cuentas) {
        if ($c.CarpetaConfig -and "$($c.CarpetaConfig)\".StartsWith("$app\", [StringComparison]::OrdinalIgnoreCase)) {
            (T 'Los datos de «{0}» están dentro de la carpeta de la app, así que su inicio de sesión se copiaría con ella. Cambia «carpetaConfig» en cuentas.json.' ($c.Nombre))
        }
        if ($enTerminal -and -not (Test-Path -LiteralPath $c.CarpetaTrabajo -PathType Container)) {
            (T 'La carpeta de «{0}» ya no existe ({1}). Elige otra; mientras tanto se abrirá en tu carpeta de usuario.' ($c.Nombre) ($c.CarpetaTrabajo))
        }
    }
    if (-not $enTerminal) { return }
    $escrita = Expand-Ruta "$($datos.rutaClaude)"
    if ($escrita -and -not (Test-Path -LiteralPath $escrita -PathType Leaf)) {
        (T 'En cuentas.json pone que Claude está en «{0}», pero ahí no está. Se usará el que haya en este PC.' $escrita)
    }
    foreach ($g in @($cuentas | Group-Object { $_.CarpetaTrabajo.ToLowerInvariant() } | Where-Object Count -gt 1)) {
        (T '{0} trabajan en la misma carpeta ({1}). No les pidas cambiar el mismo archivo a la vez.' (Join-Nombres $g.Group) ($g.Group[0].CarpetaTrabajo))
    }
}


# Las cuatro de la última línea las usa Sesion.ps1.
Export-ModuleMember -Function Get-Cuentas, Add-Cuenta, Set-Cuenta, Remove-Cuenta, Get-Modo, Set-Modo, Set-Idioma,
    Get-GitHub, Set-UsuarioGitHub, Set-ColorGitHub, Get-ContribucionesGitHub, Find-Claude, Get-EstadoCuenta, Get-UsoCuenta,
    Start-Cuenta, Start-TodasLasCuentas, Install-ClaudeCode, Get-Avisos,
    Get-CuentaPorId, Get-EntornoCuenta, Get-NavegadorPrivado, Test-MismaSesion
