<#
  Crea MoreClaudes.zip para llevar la app a otro PC.

  Los inicios de sesión no están en esta carpeta, sino en el perfil de Windows
  de cada PC, así que el zip no los lleva. Aun así, antes de crear el zip se
  comprueba que no se haya colado ninguna credencial.

  Uso:  doble clic en "Crear zip para otro PC.cmd"
        .\Empaquetar.ps1 [-Destino C:\ruta\MoreClaudes.zip] [-NoAbrir] [-SinCuentas]
#>
[CmdletBinding()]
param(
    [string]$Destino,
    [switch]$NoAbrir,
    [switch]$SinCuentas    # para publicarlo: deja fuera cuentas.json, con tus nombres y carpetas
)

$ErrorActionPreference = 'Stop'

# Lo que no hace falta en el otro PC.
$carpetasFuera = '.git', '.github', '.claude', '.vs', '.vscode'
$archivosFuera = '*.zip', '*.nuevo', '*.log', '*.bak', '*.tmp', 'Thumbs.db', 'desktop.ini'
if ($SinCuentas) { $archivosFuera += 'cuentas.json' }

# Lo que no debe salir nunca de este PC.
$nombresSecretos = '.credentials.json', '.claude.json', '.env'
$patronClave = 'sk-ant-[A-Za-z0-9_\-]{40,}'

$raiz = (Get-Item -LiteralPath $PSScriptRoot).FullName.TrimEnd('\')
if (-not $Destino) {
    $padre = Split-Path $raiz -Parent
    if (-not $padre) { $padre = [Environment]::GetFolderPath('Desktop') }
    $Destino = Join-Path $padre 'MoreClaudes.zip'
}
$Destino = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destino)

$archivos = @(Get-ChildItem -LiteralPath $raiz -Recurse -File -Force | Where-Object {
    $nombre = $_.Name
    $partes = $_.FullName.Substring($raiz.Length + 1).Split('\')
    -not ($partes | Where-Object { $carpetasFuera -contains $_ }) -and
    -not ($archivosFuera | Where-Object { $nombre -like $_ })
})

$sospechosos = @($archivos | Where-Object {
    $nombresSecretos -contains $_.Name -or
    (Select-String -LiteralPath $_.FullName -Pattern $patronClave -Quiet)
})
if ($sospechosos.Count -gt 0) {
    throw "No se ha creado el zip: estos archivos parecen llevar credenciales y no deben salir de este PC: $($sospechosos.FullName -join ', ')"
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

# Se crea con otro nombre y se cambia al final, para no perder el zip anterior si algo falla.
$temporal = "$Destino.nuevo"
if (Test-Path -LiteralPath $temporal) { Remove-Item -LiteralPath $temporal -Force }
$zip = [IO.Compression.ZipFile]::Open($temporal, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($archivo in $archivos) {
        $relativa = $archivo.FullName.Substring($raiz.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zip, $archivo.FullName, "MoreClaudes/$relativa", [IO.Compression.CompressionLevel]::Optimal)
    }
}
finally {
    $zip.Dispose()
}
Move-Item -LiteralPath $temporal -Destination $Destino -Force

$kb = [math]::Ceiling((Get-Item -LiteralPath $Destino).Length / 1KB)
Write-Host "Listo: $Destino ($($archivos.Count) archivos, $kb KB)"

if (-not $NoAbrir) {
    Start-Process explorer.exe -ArgumentList "/select,`"$Destino`""
}
