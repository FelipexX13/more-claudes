<#
  La ventana de More Claudes: lo que hace cada botón.

  Cómo se ve está en Interfaz.xaml. De las cuentas y las terminales se encarga
  Motor.psm1, y de la app de escritorio, Escritorio.psm1. Aquí solo se pintan
  las tarjetas y se llama a esas funciones.

  Partes de este archivo:
    1. Abrirse sin consola
    2. Piezas de Windows: barra oscura, icono y elegir carpeta
    3. Segundo plano: llamar al motor sin congelar la ventana
    4. Mensajes dentro de la ventana
    5. Colores
    6. Tarjetas
    7. Botones de cada cuenta y dónde se abren
    8. Cuadro para añadir, quitar y ayudar a entrar
    9. Repaso: mirar qué ha cambiado
   10. Arranque

  Uso:
    Interfaz.ps1                      abre la ventana
    Interfaz.ps1 -Lanzar              la abre sin dejar una consola detrás (así la llama el .cmd)
    Interfaz.ps1 -Captura foto.png    dibuja la ventana en una imagen y termina
    Interfaz.ps1 -Captura foto.png -Ancho 420    lo mismo con otro ancho

  Guárdalo en UTF-8 con BOM.
#>
param(
    [switch]$Lanzar,
    [string]$Captura,
    [int]$Ancho
)

$ErrorActionPreference = 'Stop'


# ============ 1. ABRIRSE SIN CONSOLA ============
# El .cmd abre una ventana negra. Desde ella se abre otro PowerShell que no tiene
# consola a la vista, y la negra se cierra sola.
if ($Lanzar) {
    $otro = New-Object System.Diagnostics.ProcessStartInfo (Join-Path $PSHOME 'powershell.exe')
    $otro.Arguments = '-NoLogo -NoProfile -ExecutionPolicy Bypass -STA -File "{0}"' -f $PSCommandPath
    $otro.UseShellExecute = $false
    $otro.CreateNoWindow = $true
    [void][System.Diagnostics.Process]::Start($otro)
    exit 0
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase


# ============ 2. PIEZAS DE WINDOWS ============
# Lo poco que WPF no trae y hay que pedirle directamente a Windows.
$script:CodigoWindows = @'
using System;
using System.Runtime.InteropServices;

namespace MoreClaudes {
    public static class Windows {
        [DllImport("dwmapi.dll")]
        static extern int DwmSetWindowAttribute(IntPtr ventana, int cual, ref int valor, int bytes);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        static extern int SetCurrentProcessExplicitAppUserModelID(string id);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
        static extern void SHCreateItemFromParsingName(string ruta, IntPtr nada, ref Guid tipo, out IShellItem carpeta);

        // Barra de titulo oscura (20) y del mismo color que la ventana (35, solo en Windows 11)
        public static void PintarBarra(IntPtr ventana, int color) {
            int si = 1;
            DwmSetWindowAttribute(ventana, 20, ref si, 4);
            DwmSetWindowAttribute(ventana, 35, ref color, 4);
        }

        // Para que en la barra de tareas salga como app propia y no como PowerShell
        public static void Identificar(string id) { SetCurrentProcessExplicitAppUserModelID(id); }

        // El cuadro de Windows para elegir carpeta. Devuelve null si se cancela.
        public static string ElegirCarpeta(IntPtr ventana, string titulo, string inicial) {
            var cuadro = (IFileDialog)new FileOpenDialog();
            uint opciones;
            cuadro.GetOptions(out opciones);
            cuadro.SetOptions(opciones | 0x20 | 0x40);   // elegir carpetas, y solo las del disco
            cuadro.SetTitle(titulo);
            try {
                Guid tipo = typeof(IShellItem).GUID;
                IShellItem carpeta;
                SHCreateItemFromParsingName(inicial, IntPtr.Zero, ref tipo, out carpeta);
                cuadro.SetFolder(carpeta);
            } catch { }                                  // si ya no existe, empieza donde quiera Windows
            if (cuadro.Show(ventana) != 0) return null;
            IShellItem elegida;
            cuadro.GetResult(out elegida);
            string ruta;
            elegida.GetDisplayName(0x80058000, out ruta);
            return ruta;
        }

        [ComImport, Guid("DC1C5A9C-E88A-4dde-A5A1-60F82A20AEF7")]
        class FileOpenDialog { }

        [ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IShellItem {
            void BindToHandler(IntPtr a, ref Guid b, ref Guid c, out IntPtr d);
            void GetParent(out IShellItem a);
            void GetDisplayName(uint forma, [MarshalAs(UnmanagedType.LPWStr)] out string nombre);
        }

        // El orden de estas lineas es el de Windows: no se puede cambiar.
        [ComImport, Guid("42F85136-DB7E-439C-85F1-E4075D135FC8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IFileDialog {
            [PreserveSig] int Show(IntPtr ventana);
            void SetFileTypes(uint a, IntPtr b);
            void SetFileTypeIndex(uint a);
            void GetFileTypeIndex(out uint a);
            void Advise(IntPtr a, out uint b);
            void Unadvise(uint a);
            void SetOptions(uint opciones);
            void GetOptions(out uint opciones);
            void SetDefaultFolder(IShellItem a);
            void SetFolder(IShellItem carpeta);
            void GetFolder(out IShellItem a);
            void GetCurrentSelection(out IShellItem a);
            void SetFileName([MarshalAs(UnmanagedType.LPWStr)] string a);
            void GetFileName([MarshalAs(UnmanagedType.LPWStr)] out string a);
            void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string titulo);
            void SetOkButtonLabel([MarshalAs(UnmanagedType.LPWStr)] string a);
            void SetFileNameLabel([MarshalAs(UnmanagedType.LPWStr)] string a);
            void GetResult(out IShellItem elegida);
        }
    }
}
'@

function Select-Carpeta([string]$Titulo, [string]$Inicial) {
    if ('MoreClaudes.Windows' -as [type]) {
        $ventana = (New-Object System.Windows.Interop.WindowInteropHelper $ui.Ventana).Handle
        return [MoreClaudes.Windows]::ElegirCarpeta($ventana, $Titulo, $Inicial)
    }
    # Si no se han podido cargar las piezas de Windows, sirve el cuadro antiguo.
    Add-Type -AssemblyName System.Windows.Forms
    $cuadro = New-Object System.Windows.Forms.FolderBrowserDialog
    $cuadro.Description = $Titulo
    $cuadro.SelectedPath = $Inicial
    if ($cuadro.ShowDialog() -eq 'OK') { $cuadro.SelectedPath }
}


# ============ 3. SEGUNDO PLANO ============
# Todo lo del motor se llama con Start-Trabajo, que lo hace en otro hilo. Un reloj de
# la ventana mira cuáles han terminado y entonces pinta el resultado. Así la ventana
# responde siempre, aunque una llamada tarde.

$script:Modulos = @{
    Motor      = Join-Path $PSScriptRoot 'Motor.psm1'
    Escritorio = Join-Path $PSScriptRoot 'Escritorio.psm1'
}
$script:Trabajos = New-Object System.Collections.ArrayList

# Lo que se ejecuta en el otro hilo: carga el módulo si hace falta y llama a la función.
$script:Llamada = {
    param([string]$Modulo, [string]$Orden, [hashtable]$Con)
    if (-not (Get-Module | Where-Object { $_.Path -eq $Modulo })) {
        Import-Module -Name ([System.Management.Automation.WildcardPattern]::Escape($Modulo)) -DisableNameChecking
    }
    & $Orden @Con
}.ToString()

function New-Hilos([int]$Cuantos) {
    $hilos = [runspacefactory]::CreateRunspacePool(1, $Cuantos)
    $hilos.ApartmentState = 'STA'
    $hilos.Open()
    $hilos
}

function Start-Trabajo {
    param(
        [Parameter(Mandatory)][string]$Orden,   # función de Motor.psm1 o de Escritorio.psm1
        [hashtable]$Con = @{},                  # sus parámetros
        [object]$Para,                          # dato que reciben -Bien y -Mal, casi siempre el Id de la cuenta
        [scriptblock]$Bien,                     # qué hacer con el resultado: recibe (resultado, para)
        [scriptblock]$Mal,                      # qué hacer si falla: recibe (mensaje, para)
        [string]$Modulo = 'Motor',
        [switch]$EnFila,                        # de uno en uno: los cambios en cuentas.json
        [int]$Segundos                          # si pasa este tiempo, se da por fallido
    )
    $ps = [powershell]::Create()
    if ($EnFila) { $ps.RunspacePool = $script:HiloEnFila } else { $ps.RunspacePool = $script:Hilos }
    [void]$ps.AddScript($script:Llamada).AddArgument($script:Modulos[$Modulo]).AddArgument($Orden).AddArgument($Con)
    $limite = [datetime]::MaxValue
    if ($Segundos) { $limite = (Get-Date).AddSeconds($Segundos) }
    [void]$script:Trabajos.Add(@{
        Orden = $Orden; Para = $Para; Bien = $Bien; Mal = $Mal; Limite = $limite
        PowerShell = $ps; Espera = $ps.BeginInvoke()
    })
    $script:Reloj.Start()
}

# Recoge los trabajos que ya han terminado. Lo llama el reloj.
function Receive-Trabajos {
    foreach ($trabajo in @($script:Trabajos)) {
        $fallo = $null
        $resultado = @()
        if ($trabajo.Espera.IsCompleted) {
            try { $resultado = @($trabajo.PowerShell.EndInvoke($trabajo.Espera)) } catch { $fallo = Get-TextoError $_ }
            $trabajo.PowerShell.Dispose()
        }
        elseif ((Get-Date) -gt $trabajo.Limite) {
            [void]$trabajo.PowerShell.BeginStop($null, $null)
            $fallo = 'Está tardando demasiado en responder.'
        }
        else { continue }

        $script:Trabajos.Remove($trabajo)
        if ($fallo) { if ($trabajo.Mal) { & $trabajo.Mal $fallo $trabajo.Para } }
        elseif ($trabajo.Bien) { & $trabajo.Bien $resultado $trabajo.Para }
    }
}

# El mensaje de un error, sin los añadidos de PowerShell.
function Get-TextoError($Registro) {
    $error1 = $Registro.Exception
    while ($error1 -is [System.Management.Automation.MethodInvocationException] -and $error1.InnerException) {
        $error1 = $error1.InnerException
    }
    if ($error1.ErrorRecord) { $error1 = $error1.ErrorRecord.Exception }
    $error1.Message
}


# ============ 4. MENSAJES ============
# Avisos y errores salen encima de las tarjetas. Cada uno tiene una clave: si se vuelve
# a enseñar uno con la misma, sustituye al anterior.

$script:Mensajes = @{}
$script:AvisosCerrados = @{}

# Crea una copia de una plantilla del XAML y devuelve sus piezas por nombre.
function New-Pieza([string]$Plantilla) {
    $raiz = $ui.Ventana.FindResource($Plantilla).LoadContent()
    $piezas = @{ Raiz = $raiz }
    $dentro = "//*[local-name()='DataTemplate' and @*[local-name()='Key']='$Plantilla']//@*[name()='x:Name']"
    foreach ($nombre in $script:Xaml.SelectNodes($dentro)) {
        $piezas[$nombre.Value] = [System.Windows.NameScope]::GetNameScope($raiz).FindName($nombre.Value)
    }
    $piezas
}

function Show-Mensaje {
    param(
        [string]$Clave,
        [string]$Texto,
        [string]$Titulo,
        [switch]$Fallo,          # es un error, no un aviso
        [switch]$Fijo,           # sin botón de cerrar
        [string]$Boton,
        [scriptblock]$AlPulsar
    )
    Hide-Mensaje $Clave
    $m = New-Pieza 'PlantillaMensaje'
    $m.TextoMensaje.Text = $Texto
    $m.TituloMensaje.Text = $Titulo
    if (-not $Titulo) { $m.TituloMensaje.Visibility = 'Collapsed' }
    if ($Fallo) {
        $m.IconoMensaje.Text = [string][char]0xE783
        $m.IconoMensaje.Foreground = $ui.Ventana.FindResource('Fallo')
    }
    else {
        $m.IconoMensaje.Text = [string][char]0xE946
        $m.IconoMensaje.Foreground = $ui.Ventana.FindResource('TextoSuave')
    }
    if ($Boton) {
        $m.BotonMensaje.Content = $Boton
        $m.BotonMensaje.Add_Click($AlPulsar)
    }
    else { $m.BotonMensaje.Visibility = 'Collapsed' }
    if ($Fijo) { $m.CerrarMensaje.Visibility = 'Collapsed' }
    $m.CerrarMensaje.Tag = $Clave
    $m.CerrarMensaje.Add_Click({
        $script:AvisosCerrados[$this.Tag] = $true
        Hide-Mensaje $this.Tag
        [void]$ui.BotonAnadir.Focus()
    })

    $script:Mensajes[$Clave] = $m
    # Lo que necesita atención, arriba; los avisos, debajo.
    if ($Fallo -or $Fijo) { $ui.Mensajes.Children.Insert(0, $m.Raiz) } else { [void]$ui.Mensajes.Children.Add($m.Raiz) }
    if ($Fallo) { $ui.Zona.ScrollToTop() }

    # Para que lo lea en voz alta el lector de pantalla
    $lector = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($m.TextoMensaje)
    if ($lector) { $lector.RaiseAutomationEvent('LiveRegionChanged') }
}

function Hide-Mensaje([string]$Clave) {
    $m = $script:Mensajes[$Clave]
    if (-not $m) { return }
    $ui.Mensajes.Children.Remove($m.Raiz)
    $script:Mensajes.Remove($Clave)
}


# ============ 5. COLORES ============

# Los que se pueden elegir. Todos se leen bien sobre la ventana oscura.
$script:Paleta = [ordered]@{
    'Terracota' = '#D97757'
    'Ámbar'     = '#DDA448'
    'Oliva'     = '#A8B45A'
    'Verde'     = '#62B58C'
    'Turquesa'  = '#4DB3C1'
    'Azul'      = '#6EA4EA'
    'Violeta'   = '#A78FE0'
    'Rosa'      = '#DB86AF'
}

function ConvertTo-Color([string]$Hex) {
    try { [System.Windows.Media.ColorConverter]::ConvertFromString($Hex) }
    catch { [System.Windows.Media.Color]::FromRgb(160, 160, 160) }
}

function New-Pincel($Color, [double]$Opacidad = 1) {
    $pincel = New-Object System.Windows.Media.SolidColorBrush $Color
    $pincel.Opacity = $Opacidad
    $pincel
}

# Mezcla dos colores: 0 es todo el primero y 1 todo el segundo.
function Join-Color($Uno, $Otro, [double]$Cuanto) {
    [System.Windows.Media.Color]::FromRgb(
        [byte]($Uno.R + ($Otro.R - $Uno.R) * $Cuanto),
        [byte]($Uno.G + ($Otro.G - $Uno.G) * $Cuanto),
        [byte]($Uno.B + ($Otro.B - $Uno.B) * $Cuanto))
}

# Cuánto se distinguen dos colores: de 1 (nada) a 21 (blanco y negro).
function Get-Contraste($Uno, $Otro) {
    $luces = foreach ($color in $Uno, $Otro) {
        $partes = foreach ($valor in $color.R, $color.G, $color.B) {
            $v = $valor / 255
            if ($v -le 0.03928) { $v / 12.92 } else { [math]::Pow(($v + 0.055) / 1.055, 2.4) }
        }
        0.2126 * $partes[0] + 0.7152 * $partes[1] + 0.0722 * $partes[2]
    }
    (([math]::Max($luces[0], $luces[1])) + 0.05) / (([math]::Min($luces[0], $luces[1])) + 0.05)
}

# Aclara un color hasta que se distinga del fondo.
function Get-ColorVisible($Color, $SobreFondo, [double]$Minimo) {
    $blanco = [System.Windows.Media.Colors]::White
    for ($paso = 0; $paso -le 1; $paso += 0.1) {
        $prueba = Join-Color $Color $blanco $paso
        if ((Get-Contraste $prueba $SobreFondo) -ge $Minimo) { return $prueba }
    }
    $blanco
}

# Dibuja una ventana de cada color, una al lado de otra: es lo que hace «Abrir las dos».
# Sirve para ese botón, dentro de una pantalla oscura, y para el icono de la app.
function New-DibujoVentanas($Colores, [double]$Ancho, [double]$Alto, [double]$Borde, [double]$Hueco, [double]$Radio, $Pantalla) {
    $dibujo = New-Object System.Windows.Media.DrawingGroup
    $marco = New-Object System.Windows.Rect 0, 0, $Ancho, $Alto
    $geometria = New-Object System.Windows.Media.RectangleGeometry $marco, ($Radio * 2), ($Radio * 2)
    $dibujo.Children.Add((New-Object System.Windows.Media.GeometryDrawing $Pantalla, $null, $geometria))
    $cada = ($Ancho - 2 * $Borde - $Hueco * ($Colores.Count - 1)) / $Colores.Count
    $x = $Borde
    foreach ($color in $Colores) {
        $sitio = New-Object System.Windows.Rect $x, $Borde, $cada, ($Alto - 2 * $Borde)
        $geometria = New-Object System.Windows.Media.RectangleGeometry $sitio, $Radio, $Radio
        $dibujo.Children.Add((New-Object System.Windows.Media.GeometryDrawing (New-Pincel $color), $null, $geometria))
        $x += $cada + $Hueco
    }
    New-Object System.Windows.Media.DrawingImage $dibujo
}


# ============ 6. TARJETAS ============

$script:Cuentas = @()            # las cuentas, como las da el motor
$script:Tarjetas = @{}           # Id de la cuenta -> piezas de su tarjeta
$script:Sesiones = @{}           # Id de la cuenta -> lo último que se sabe de su sesión
$script:Fichas = @{}             # Id de la cuenta -> su correo, su plan y lo que lleva gastado, en la app
$script:UsosTerminal = @{}       # Id de la cuenta -> su uso según Claude Code, que además sabe cuándo se reinicia
$script:PedidoUso = @{}          # Id de la cuenta -> cuándo se le preguntó a Claude Code por última vez
$script:FaltaTerminal = @{}      # Id de la cuenta -> $true si Claude Code no ha sabido decir su uso
$script:PorReiniciar = @{}       # límites casi agotados -> de qué cuenta son y cuándo se reinician, para avisar
$script:Ocupado = @{}            # botones que están haciendo algo
$script:HayClaude = $null        # $null mientras no se sabe
$script:HayEscritorio = $null    # $null mientras no se sabe
$script:Modo = 'app'             # dónde se abren las cuentas: 'app' o 'terminal'
$script:HayEnlace = $null        # $null mientras no se sabe

function Get-CuentaDeLaLista([string]$Id) {
    $script:Cuentas | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
}

# Si las cuentas se abren en la app de escritorio. Si no está instalada, solo queda la terminal.
function Test-EnApp { $script:Modo -eq 'app' -and [bool]$script:HayEscritorio }

# Copia de los datos del motor, para poder cambiarlos aquí sin esperar a que se guarden.
function ConvertTo-Cuenta($Dato) {
    [pscustomobject]@{
        Id                = [string]$Dato.Id
        Nombre            = [string]$Dato.Nombre
        Color             = [string]$Dato.Color
        CarpetaConfig     = [string]$Dato.CarpetaConfig
        CarpetaTrabajo    = [string]$Dato.CarpetaTrabajo
        CarpetaEscritorio = [string]$Dato.CarpetaEscritorio
        EsNormal          = [bool]$Dato.EsNormal
    }
}

# Lo que va en el círculo: el número si el nombre acaba en uno («Cuenta 2»), o la primera letra.
function Get-Inicial([string]$Nombre) {
    if ($Nombre -match '\s(\d{1,2})\s*$') { return $Matches[1] }
    if (-not $Nombre.Trim()) { return '?' }
    [System.Globalization.StringInfo]::GetNextTextElement($Nombre.Trim()).ToUpper()
}

# Vuelve a crear todas las tarjetas. Hace falta al abrir y al añadir o quitar una cuenta;
# para lo demás basta con Update-Tarjeta.
function Show-Cuentas($Lista) {
    $script:Cuentas = @($Lista | Where-Object { $_ } | ForEach-Object { ConvertTo-Cuenta $_ })
    $script:Tarjetas.Clear()
    $ui.Tarjetas.Children.Clear()
    foreach ($cuenta in $script:Cuentas) {
        $t = New-Tarjeta $cuenta.Id
        $script:Tarjetas[$cuenta.Id] = $t
        [void]$ui.Tarjetas.Children.Add($t.Raiz)
        Update-Tarjeta $cuenta.Id
    }
    Update-Ventana
    Set-AnchoVentana
    Set-Columnas
}

function New-Tarjeta([string]$Id) {
    $t = New-Pieza 'PlantillaTarjeta'
    # Cada botón lleva apuntado de qué cuenta es.
    foreach ($nombre in 'BotonColor', 'BotonNombre', 'CampoNombre', 'BotonMas', 'BotonCarpeta', 'BotonAbrir',
                        'BotonEnlace', 'BotonReinicio', 'OpcionNombre', 'OpcionColor', 'OpcionQuitar') {
        $t[$nombre].Tag = $Id
    }
    $t.BotonAbrir.Add_Click({ Open-Cuenta $this.Tag })
    $t.BotonReinicio.Add_Click({ Show-CuadroReinicio $this.Tag })
    $t.BotonEnlace.Add_Click({ Show-CuadroEnlace $this.Tag })
    $t.BotonCarpeta.Add_Click({ Edit-Carpeta $this.Tag })
    $t.BotonColor.Add_Click({ Show-Paleta $this.Tag })
    $t.BotonNombre.Add_Click({ Edit-Nombre $this.Tag })
    $t.BotonMas.Add_Click({
        # El menú se abre debajo, con su lado derecho a la altura del botón.
        $menu = $this.ContextMenu
        $menu.PlacementTarget = $this
        $menu.Placement = 'Bottom'
        if ([System.Windows.SystemParameters]::MenuDropAlignment) { $menu.HorizontalOffset = 12 }
        else { $menu.HorizontalOffset = $this.ActualWidth + 12 - $menu.MinWidth }
        $menu.IsOpen = $true
    })
    $t.OpcionNombre.Add_Click({ Edit-Nombre $this.Tag })
    $t.OpcionColor.Add_Click({ Show-Paleta $this.Tag })
    $t.OpcionQuitar.Add_Click({ Show-CuadroQuitar $this.Tag })
    $t.CampoNombre.Add_PreviewKeyDown({
        if ($_.Key -eq 'Return') { $_.Handled = $true; Save-Nombre $this.Tag -DevolverFoco }
        elseif ($_.Key -eq 'Escape') { $_.Handled = $true; Save-Nombre $this.Tag -Descartar -DevolverFoco }
    })
    $t.CampoNombre.Add_LostKeyboardFocus({ Save-Nombre $this.Tag })
    $t
}

# Pinta una tarjeta con lo que se sabe ahora de su cuenta.
function Update-Tarjeta([string]$Id) {
    $t = $script:Tarjetas[$Id]
    $cuenta = Get-CuentaDeLaLista $Id
    if (-not $t -or -not $cuenta) { return }
    # En la app, cada ventana lleva su propia sesión: solo se sabe con qué cuenta entró la última vez.
    # La sesión, la carpeta de trabajo y Claude Code solo cuentan en la terminal.
    $enApp = Test-EnApp
    $sesion = $null
    if (-not $enApp) { $sesion = $script:Sesiones[$Id] }
    $faltaClaude = -not $enApp -and $script:HayClaude -eq $false
    $iniciada = [bool]($sesion -and $sesion.Dato -and $sesion.Dato.Iniciada -and -not $faltaClaude)
    $sinSesion = [bool]($sesion -and $sesion.Dato -and -not $sesion.Dato.Iniciada -and -not $faltaClaude)

    # Colores
    $fondo = $ui.Ventana.FindResource('Tarjeta').Color
    $color = Get-ColorVisible (ConvertTo-Color $cuenta.Color) $fondo 3
    $encima = [System.Windows.Media.Color]::FromRgb(27, 27, 27)
    if ((Get-Contraste $color $encima) -lt 4.5) { $encima = [System.Windows.Media.Colors]::White }

    # Nombre y círculo: en la terminal, relleno si hay sesión y solo el borde si no
    $t.TextoNombre.Text = $cuenta.Nombre
    $t.Inicial.Text = Get-Inicial $cuenta.Nombre
    $t.BotonColor.BorderBrush = New-Pincel $color
    if ($iniciada -or $enApp) {
        $t.BotonColor.Background = New-Pincel $color
        $t.BotonColor.Foreground = New-Pincel $encima
    }
    else {
        $t.BotonColor.Background = [System.Windows.Media.Brushes]::Transparent
        $t.BotonColor.Foreground = New-Pincel (Get-ColorVisible $color $fondo 4.5)
    }

    # Sesión
    $detalle = ''
    $plan = ''
    $comprobando = $false
    $ficha = $script:Fichas[$Id]
    if ($enApp -and $ficha -and $ficha.Perfil) {
        $texto = $ficha.Perfil.Correo
        $plan = $ficha.Perfil.Plan
    }
    elseif ($enApp) {
        if ($cuenta.EsNormal) { $texto = 'Tu Claude de siempre' } else { $texto = 'En su propia ventana' }
    }
    elseif ($faltaClaude) { $texto = 'Falta Claude Code' }
    elseif ($iniciada) {
        $texto = [string]$sesion.Dato.Correo
        if (-not $texto) { $texto = 'Sesión iniciada' }
        $plan = [string]$sesion.Dato.Plan
        $detalle = [string]$sesion.Dato.Detalle
    }
    elseif ($sinSesion) {
        $texto = 'Falta iniciar sesión'
        $detalle = [string]$sesion.Dato.Detalle
    }
    elseif ($sesion -and $sesion.Fallo -and $script:HayClaude) {
        $texto = 'No se ha podido comprobar la sesión'
        $detalle = $sesion.Fallo
    }
    else {
        $texto = 'Comprobando la sesión…'
        $comprobando = $true
    }
    if ($plan -and $plan -notlike 'Plan*') { $plan = 'Plan ' + $plan.Substring(0, 1).ToUpper() + $plan.Substring(1) }
    if ($enApp -and $Id -eq (Get-MasLibre)) { $plan = (@($plan, 'La más libre ahora') | Where-Object { $_ }) -join ' · ' }
    $t.TextoSesion.Text = $texto
    $t.Aro.Visibility = Get-Visibilidad $comprobando
    $t.TextoPlan.Text = $plan
    $t.TextoPlan.Visibility = Get-Visibilidad ($plan -ne '')
    $t.TextoDetalle.Text = $detalle
    $t.TextoDetalle.Visibility = Get-Visibilidad ($detalle -ne '')

    # Carpeta. Detrás de cada barra va un espacio invisible para que la ruta pueda
    # partirse por ahí y se vea entera.
    $t.CajaCarpeta.Visibility = Get-Visibilidad (-not $enApp)
    if ($cuenta.CarpetaTrabajo) { $carpeta = $cuenta.CarpetaTrabajo } else { $carpeta = 'Sin elegir' }
    $t.TextoCarpeta.Text = $carpeta.Replace('\', '\' + [char]0x200B)

    # Uso del plan. Hasta que se ha mirado una vez, no se dice nada.
    $t.CajaUso.Visibility = Get-Visibilidad ($enApp -and $ficha)
    $uso = Get-UsoTarjeta $Id
    $t.BotonReinicio.Visibility = Get-Visibilidad ($script:FaltaTerminal[$Id] -and -not $script:Ocupado["reinicio:$Id"])
    $t.BarrasUso.Visibility = Get-Visibilidad $uso
    if ($uso) {
        # Un dato de hace rato se ve apagado, para no tomarlo por el de ahora.
        $viejo = ((Get-Date) - $uso.Fecha).TotalMinutes -ge 60
        if ($viejo) { $t.BarrasUso.Opacity = 0.45 } else { $t.BarrasUso.Opacity = 1 }
        $t.TituloUsoSesion.Text = 'Sesión actual' + (Get-TextoReinicio $uso.ReinicioSesion ' (5 horas)')
        $t.TituloUsoSemana.Text = 'Semana' + (Get-TextoReinicio $uso.ReinicioSemana '')
        Set-BarraUso $t.BarraUsoSesion $t.TextoUsoSesion $uso.Sesion $color "Uso, $($t.TituloUsoSesion.Text): $($cuenta.Nombre)"
        Set-BarraUso $t.BarraUsoSemana $t.TextoUsoSemana $uso.Semana $color "Uso, $($t.TituloUsoSemana.Text): $($cuenta.Nombre)"
        $t.TextoFechaUso.Text = Get-TextoFechaUso $uso.Fecha $viejo
    }
    else { $t.TextoFechaUso.Text = 'El uso saldrá aquí después de abrir esta cuenta.' }

    # Botones
    $abriendo = $script:Ocupado["abrir:$Id"] -or $script:Ocupado['todas']
    if ($abriendo) { $t.TextoAbrir.Text = 'Abriendo…' }
    elseif ($sinSesion) { $t.TextoAbrir.Text = 'Iniciar sesión' }
    else { $t.TextoAbrir.Text = 'Abrir' }
    $t.BotonAbrir.IsEnabled = -not $abriendo -and -not $faltaClaude
    $t.BotonAbrir.Background = New-Pincel $color
    $t.BotonAbrir.Foreground = New-Pincel $encima
    $t.CampoNombre.SelectionBrush = New-Pincel $color

    # En la cuenta normal no hace falta, pero guarda el hueco para que los botones queden a la misma altura.
    if (-not $enApp -or -not $script:HayEnlace) { $t.BotonEnlace.Visibility = 'Collapsed' }
    elseif ($cuenta.EsNormal) { $t.BotonEnlace.Visibility = 'Hidden' }
    else { $t.BotonEnlace.Visibility = 'Visible' }

    # Lo que oye quien usa lector de pantalla: el botón y de qué cuenta es
    Set-NombreAccesible $t.BotonAbrir "$($t.TextoAbrir.Text): $($cuenta.Nombre)"
    Set-NombreAccesible $t.BotonReinicio "¿Cuándo se reinicia?: $($cuenta.Nombre)"
    Set-NombreAccesible $t.BotonEnlace "¿Problemas para entrar?: $($cuenta.Nombre)"
    Set-NombreAccesible $t.BotonNombre "Cambiar nombre: $($cuenta.Nombre)"
    Set-NombreAccesible $t.BotonColor "Cambiar color: $($cuenta.Nombre)"
    Set-NombreAccesible $t.BotonCarpeta "Cambiar carpeta de trabajo: $($cuenta.Nombre)"
    Set-NombreAccesible $t.BotonMas "Más opciones: $($cuenta.Nombre)"
    Set-NombreAccesible $t.TextoCarpeta $carpeta
}

# El uso que enseña la tarjeta: el dato más reciente entre el que apunta la app y el de Claude Code,
# siempre que sean de la misma cuenta. La hora de reinicio solo la da Claude Code.
function Get-UsoTarjeta([string]$Id) {
    $app = $null
    $organizacion = ''
    $ficha = $script:Fichas[$Id]
    if ($ficha) {
        $app = $ficha.Uso
        foreach ($dato in $ficha.Perfil, $ficha.Uso) { if ($dato -and $dato.Organizacion) { $organizacion = $dato.Organizacion } }
    }
    $terminal = $script:UsosTerminal[$Id]
    if ($terminal -and $organizacion -and $terminal.Organizacion -ne $organizacion) { $terminal = $null }
    if (-not $terminal) { return $app }

    $base = $terminal
    if ($app -and $app.Fecha -gt $terminal.Fecha) { $base = $app }
    $uso = @{ Fecha = $base.Fecha }
    foreach ($cual in 'Sesion', 'Semana') {
        $reinicio = $terminal."Reinicio$cual"
        $uso[$cual] = $base.$cual
        if ($reinicio -and $reinicio -gt (Get-Date)) { $uso["Reinicio$cual"] = $reinicio }
        # Ya se ha reiniciado: lo de antes no vale.
        elseif ($reinicio -and $base.Fecha -lt $reinicio) { $uso[$cual] = $null }
    }
    $uso
}

# La cuenta a la que le queda más porcentaje libre, mirando el límite que tenga más gastado. Solo cuentan
# los datos de la última hora, y hacen falta al menos dos cuentas para comparar.
function Get-MasLibre {
    $gastos = @(foreach ($cuenta in $script:Cuentas) {
        $uso = Get-UsoTarjeta $cuenta.Id
        if (-not $uso -or $null -eq $uso.Sesion -or $null -eq $uso.Semana) { continue }
        if (((Get-Date) - $uso.Fecha).TotalMinutes -ge 60) { continue }
        [pscustomobject]@{ Id = $cuenta.Id; Gasto = [math]::Max($uso.Sesion, $uso.Semana) }
    })
    if ($gastos.Count -lt 2) { return }
    $orden = @($gastos | Sort-Object Gasto)
    # Con empate, o si están todas agotadas, no se señala ninguna.
    if ($orden[0].Gasto -ge 100 -or $orden[0].Gasto -eq $orden[1].Gasto) { return }
    $orden[0].Id
}

# Apunta los límites casi agotados de una cuenta, para avisar cuando se reinicien.
function Add-PorReiniciar([string]$Id, $Uso) {
    foreach ($cual in 'Sesion', 'Semana') {
        $reinicio = $Uso."Reinicio$cual"
        if ($Uso.$cual -ge 95 -and $reinicio) { $script:PorReiniciar["$Id|$cual"] = @{ Id = $Id; Cual = $cual; Cuando = $reinicio } }
        else { $script:PorReiniciar.Remove("$Id|$cual") }
    }
}

# Avisa de los que ya se han reiniciado. Hay que llamarla antes de guardar un uso nuevo, que los borraría.
function Show-Reinicios {
    foreach ($clave in @($script:PorReiniciar.Keys)) {
        $limite = $script:PorReiniciar[$clave]
        if ($limite.Cuando -gt (Get-Date)) { continue }
        $script:PorReiniciar.Remove($clave)
        $cuenta = Get-CuentaDeLaLista $limite.Id
        # Si se reinicia la sesión pero la semana sigue agotada, todavía no se puede usar.
        if (-not $cuenta -or ($limite.Cual -eq 'Sesion' -and $script:PorReiniciar["$($limite.Id)|Semana"])) { continue }
        if ($limite.Cual -eq 'Sesion') { $texto = 'Se ha reiniciado su límite de 5 horas.' } else { $texto = 'Se ha reiniciado su límite de la semana.' }
        Show-Notificacion "«$($cuenta.Nombre)» vuelve a tener uso" $texto
    }
}

# Una notificación de Windows. Al pulsarla se abre esta ventana.
function Show-Notificacion([string]$Titulo, [string]$Texto) {
    try {
        if (-not $script:Bandeja) {
            Add-Type -AssemblyName System.Windows.Forms, System.Drawing
            $script:Bandeja = New-Object System.Windows.Forms.NotifyIcon
            $script:Bandeja.Icon = New-Object System.Drawing.Icon (Join-Path $PSScriptRoot 'icono.ico')
            $script:Bandeja.Text = 'More Claudes'
            $script:Bandeja.Add_BalloonTipClicked({
                if ($ui.Ventana.WindowState -eq 'Minimized') { $ui.Ventana.WindowState = 'Normal' }
                [void]$ui.Ventana.Activate()
                $script:Bandeja.Visible = $false
            })
            $script:Bandeja.Add_BalloonTipClosed({ $script:Bandeja.Visible = $false })
        }
        $script:Bandeja.Visible = $true
        $script:Bandeja.ShowBalloonTip(10000, $Titulo, $Texto, 'None')
    }
    catch { }   # Sin notificación, la tarjeta lo enseña igual.
}

# « · se reinicia hoy, 23:50», o el otro texto si no se sabe.
function Get-TextoReinicio($Cuando, [string]$SiNo) {
    if (-not $Cuando) { return $SiNo }
    $dias = ($Cuando.Date - (Get-Date).Date).Days
    if ($dias -eq 0) { $dia = 'hoy' }
    elseif ($dias -eq 1) { $dia = 'mañana' }
    else { $dia = 'el ' + $Cuando.ToString('dddd d', [cultureinfo]'es-ES') }
    " · se reinicia $dia, $($Cuando.ToString('HH:mm'))"
}

# Una de las dos barras de uso. Sin porcentaje queda vacía y con una raya.
function Set-BarraUso($Barra, $Texto, $Porcentaje, $Color, [string]$Nombre) {
    $casiLleno = $null -ne $Porcentaje -and $Porcentaje -ge 90
    if ($null -eq $Porcentaje) { $Barra.Value = 0; $Texto.Text = '–'; $leido = 'sin datos recientes' }
    else { $Barra.Value = $Porcentaje; $Texto.Text = "$Porcentaje %"; $leido = $Texto.Text }
    $Barra.Foreground = New-Pincel $Color
    if ($casiLleno) { $Texto.Foreground = $ui.Ventana.FindResource('Fallo') } else { $Texto.Foreground = $ui.Ventana.FindResource('Texto') }
    Set-NombreAccesible $Barra "$Nombre, $leido"
}

# De cuándo es el dato. Si es viejo, cómo ponerlo al día.
function Get-TextoFechaUso([datetime]$Fecha, [bool]$Viejo) {
    $minutos = [math]::Floor(((Get-Date) - $Fecha).TotalMinutes)
    if ($minutos -lt 1) { return 'Actualizado ahora mismo' }
    if (-not $Viejo) { return "Actualizado hace $minutos min" }
    $dias = ((Get-Date).Date - $Fecha.Date).Days
    if ($dias -eq 0) { $dia = 'hoy' } elseif ($dias -eq 1) { $dia = 'ayer' } else { $dia = $Fecha.ToString('dd/MM') }
    # La app no lo apunta por usar la cuenta: lo hace al arrancar y con ese clic derecho.
    "Dato antiguo: $dia, $($Fecha.ToString('HH:mm')). Para ponerlo al día, abre la cuenta y haz clic derecho en su icono de Claude, junto al reloj."
}

function Get-Visibilidad($Mostrar) { if ($Mostrar) { 'Visible' } else { 'Collapsed' } }

function Set-NombreAccesible($Pieza, [string]$Texto) {
    [System.Windows.Automation.AutomationProperties]::SetName($Pieza, $Texto)
}

# Pinta lo que no es de una sola cuenta: el selector, el botón grande y el icono.
function Update-Ventana {
    $cuantas = $script:Cuentas.Count
    $enApp = Test-EnApp
    $ui.SelectorModo.Visibility = Get-Visibilidad ($cuantas -and $script:HayEscritorio)
    $script:PintandoModo = $true     # para no tomarlo por un cambio del usuario
    $ui.ModoApp.IsChecked = $enApp
    $ui.ModoTerminal.IsChecked = -not $enApp
    $script:PintandoModo = $false

    $sinAbrir = @($script:Cuentas | Where-Object { -not $script:Ocupado["abrir:$($_.Id)"] }).Count
    $abriendo = [bool]$script:Ocupado['todas'] -or ($enApp -and $cuantas -and -not $sinAbrir)
    if ($abriendo) { $ui.TextoAbrirTodas.Text = 'Abriendo…' }
    elseif ($cuantas -gt 2) { $ui.TextoAbrirTodas.Text = 'Abrir todas' }
    else { $ui.TextoAbrirTodas.Text = 'Abrir las dos' }
    Set-NombreAccesible $ui.BotonAbrirTodas $ui.TextoAbrirTodas.Text
    $ui.BotonAbrirTodas.Visibility = Get-Visibilidad ($cuantas -ge 2)
    $ui.BotonAbrirTodas.IsEnabled = -not $abriendo -and ($enApp -or $script:HayClaude -ne $false)
    $ui.TextoVacio.Visibility = Get-Visibilidad ($cuantas -eq 0)

    if ($cuantas) {
        $fondo = $ui.Ventana.FindResource('Fondo')
        $colores = @($script:Cuentas | Select-Object -First 4 | ForEach-Object { Get-ColorVisible (ConvertTo-Color $_.Color) $fondo.Color 3 })
        $hueco = 2
        if ($colores.Count -gt 2) { $hueco = 1 }
        $ui.DibujoAbrirTodas.Source = New-DibujoVentanas $colores 26 20 3 $hueco 1.5 $fondo
        $ui.Ventana.Icon = New-DibujoVentanas $colores 256 256 16 24 28 ([System.Windows.Media.Brushes]::Transparent)
    }
}

# Tantas tarjetas por fila como quepan sin quedar estrechas.
function Set-Columnas {
    $cuantas = [math]::Max(1, $script:Cuentas.Count)
    $tope = [math]::Max(2, $cuantas) * 560
    $ui.Columna.MaxWidth = $tope
    $ui.BarraInferior.MaxWidth = $tope
    $ui.SelectorModo.MaxWidth = $tope
    $sitio = [math]::Min($ui.Zona.ActualWidth, $tope) - 28
    $ui.Tarjetas.Columns = [math]::Max(1, [math]::Min($cuantas, [math]::Floor($sitio / 340)))
}

# Ancho de la ventana según las cuentas, mientras no lo haya cambiado el usuario.
function Set-AnchoVentana {
    if ($Ancho) { $ui.Ventana.Width = $Ancho; return }
    if ($ui.Ventana.SizeToContent -ne 'Height') { return }
    $pantalla = [System.Windows.SystemParameters]::WorkArea
    if ($script:Cuentas.Count -gt 2) { $nuevo = 1240 } else { $nuevo = 860 }
    $nuevo = [math]::Min($nuevo, $pantalla.Width - 48)
    if ($ui.Ventana.IsLoaded) {
        $izquierda = $ui.Ventana.Left - ($nuevo - $ui.Ventana.ActualWidth) / 2
        $ui.Ventana.Left = [math]::Max($pantalla.Left, [math]::Min($izquierda, $pantalla.Right - $nuevo))
    }
    $ui.Ventana.Width = $nuevo
}


# ============ 7. BOTONES DE CADA CUENTA ============

# Lo que hace un botón: marcarse como ocupado, llamar a la función y, si falla, contarlo.
function Invoke-Boton {
    param([string]$Clave, [string]$Orden, [hashtable]$Con = @{}, [string]$Id, [string]$Modulo = 'Motor')
    $script:Ocupado[$Clave] = $true
    Hide-Mensaje $Clave
    Update-Todo
    Start-Trabajo $Orden -Con $Con -Modulo $Modulo -Para @{ Clave = $Clave; Id = $Id } -Bien {
        param($resultado, $para)
        $script:Ocupado.Remove($para.Clave)
        Update-Todo
    } -Mal {
        param($mensaje, $para)
        $script:Ocupado.Remove($para.Clave)
        Update-Todo
        $cuenta = Get-CuentaDeLaLista $para.Id
        Show-Mensaje $para.Clave $mensaje -Titulo $cuenta.Nombre -Fallo
    }
}

function Update-Todo {
    foreach ($cuenta in $script:Cuentas) { Update-Tarjeta $cuenta.Id }
    Update-Ventana
}

# En la terminal, «Abrir» e «Iniciar sesión» son lo mismo: si falta la sesión, el motor la inicia allí.
function Open-Cuenta([string]$Id) {
    if (-not (Test-EnApp)) { Invoke-Boton "abrir:$Id" 'Start-Cuenta' @{ Id = $Id } $Id; return }
    if (Test-PrimeraVez $Id) { Show-CuadroPrimeraVez $Id @($Id) } else { Open-EnApp $Id }
}

function Open-Todas {
    if (-not (Test-EnApp)) { Invoke-Boton 'todas' 'Start-TodasLasCuentas'; return }
    $ids = @($script:Cuentas | ForEach-Object { $_.Id })
    $nueva = $ids | Where-Object { Test-PrimeraVez $_ } | Select-Object -First 1
    if ($nueva) { Show-CuadroPrimeraVez $nueva $ids } else { foreach ($id in $ids) { Open-EnApp $id } }
}

function Open-EnApp([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    $con = @{}
    if (-not $cuenta.EsNormal) { $con = @{ CarpetaDatos = $cuenta.CarpetaEscritorio; CarpetaConfig = $cuenta.CarpetaConfig } }
    Invoke-Boton "abrir:$Id" 'Start-EscritorioCuenta' $con $Id 'Escritorio'
}

# Si esta cuenta todavía no se ha abierto nunca en la app.
function Test-PrimeraVez([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    -not $cuenta.EsNormal -and -not (Test-Path -LiteralPath $cuenta.CarpetaEscritorio)
}

# Cambia dónde se abren las cuentas y lo recuerda para la próxima vez.
function Set-ModoVentana([string]$Modo) {
    if ($script:Modo -eq $Modo) { return }
    $script:Modo = $Modo
    Hide-Mensaje 'modo'
    Update-Todo
    Request-Repaso
    Start-Trabajo 'Set-Modo' -Con @{ Modo = $Modo } -EnFila -Mal {
        param($mensaje)
        Show-Mensaje 'modo' $mensaje -Fallo
    }
}

# Guarda un cambio de la cuenta. Se pinta ya; si no se puede guardar, vuelve a como estaba.
function Save-Cambio([string]$Id, [string]$Dato, [string]$Valor) {
    $cuenta = Get-CuentaDeLaLista $Id
    $anterior = $cuenta.$Dato
    if ($anterior -ceq $Valor) { return }
    $cuenta.$Dato = $Valor
    Hide-Mensaje "cambio:$Id"
    Update-Todo
    Start-Trabajo 'Set-Cuenta' -Con @{ Id = $Id; $Dato = $Valor } -EnFila -Para @{ Id = $Id; Dato = $Dato; Anterior = $anterior } -Bien {
        param($resultado, $para)
        $cuenta = Get-CuentaDeLaLista $para.Id
        if ($cuenta -and $resultado[0].Id -eq $para.Id) { $cuenta.($para.Dato) = [string]$resultado[0].($para.Dato) }
        Update-Todo
    } -Mal {
        param($mensaje, $para)
        $cuenta = Get-CuentaDeLaLista $para.Id
        if ($cuenta) { $cuenta.($para.Dato) = $para.Anterior }
        Update-Todo
        Show-Mensaje "cambio:$($para.Id)" $mensaje -Titulo $para.Anterior -Fallo
    }
}

# Cambiar el nombre: el texto se convierte en un campo. Intro guarda y Escape lo deja como estaba.
function Edit-Nombre([string]$Id) {
    $t = $script:Tarjetas[$Id]
    $t.CampoNombre.Text = (Get-CuentaDeLaLista $Id).Nombre
    $t.BotonNombre.Visibility = 'Collapsed'
    $t.CampoNombre.Visibility = 'Visible'
    Set-Foco $t.CampoNombre
}

function Save-Nombre([string]$Id, [switch]$Descartar, [switch]$DevolverFoco) {
    $t = $script:Tarjetas[$Id]
    if (-not $t -or $t.CampoNombre.Visibility -ne 'Visible') { return }
    $nombre = $t.CampoNombre.Text.Trim()
    $t.CampoNombre.Visibility = 'Collapsed'
    $t.BotonNombre.Visibility = 'Visible'
    if ($DevolverFoco) { [void]$t.BotonNombre.Focus() }
    if ($nombre -and -not $Descartar) { Save-Cambio $Id 'Nombre' $nombre }
}

function Edit-Carpeta([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    $elegida = Select-Carpeta "Carpeta de trabajo de $($cuenta.Nombre)" $cuenta.CarpetaTrabajo
    if ($elegida) { Save-Cambio $Id 'CarpetaTrabajo' $elegida }
}

function Show-Paleta([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    $script:CuentaDePaleta = $Id
    $primera = $ui.Colores.Children[0]
    foreach ($muestra in $ui.Colores.Children) {
        $elegida = $muestra.Tag -eq $cuenta.Color
        if ($elegida) { $muestra.Content.Visibility = 'Visible'; $primera = $muestra } else { $muestra.Content.Visibility = 'Hidden' }
    }
    $ui.Paleta.PlacementTarget = $script:Tarjetas[$Id].BotonColor
    $ui.Paleta.IsOpen = $true
    Set-Foco $primera
}

# Las muestras de color solo se crean una vez, al arrancar.
function Initialize-Paleta {
    foreach ($nombre in $script:Paleta.Keys) {
        $color = ConvertTo-Color $script:Paleta[$nombre]
        $marca = New-Object System.Windows.Controls.TextBlock
        $marca.Style = $ui.Ventana.FindResource('Icono')
        $marca.Text = [string][char]0xE73E
        $marca.FontSize = 14
        $muestra = New-Object System.Windows.Controls.Button
        $muestra.Style = $ui.Ventana.FindResource('BotonRedondo')
        $muestra.Width = 32
        $muestra.Height = 32
        $muestra.Margin = 6
        $muestra.Background = New-Pincel $color
        $muestra.BorderBrush = $muestra.Background
        $muestra.Foreground = $ui.Ventana.FindResource('SobreDestacado')
        $muestra.Content = $marca
        $muestra.ToolTip = $nombre
        $muestra.Tag = $script:Paleta[$nombre]
        Set-NombreAccesible $muestra $nombre
        $muestra.Add_Click({
            $ui.Paleta.IsOpen = $false
            Save-Cambio $script:CuentaDePaleta 'Color' $this.Tag
        })
        [void]$ui.Colores.Children.Add($muestra)
    }
    $ui.Colores.Add_PreviewKeyDown({ if ($_.Key -eq 'Escape') { $_.Handled = $true; $ui.Paleta.IsOpen = $false } })
    $ui.Paleta.Add_Closed({
        # Avisa con un poco de retraso: si ya se está cambiando un nombre, no se le quita el cursor.
        if ([System.Windows.Input.Keyboard]::FocusedElement -is [System.Windows.Controls.TextBox]) { return }
        $t = $script:Tarjetas[$script:CuentaDePaleta]
        if ($t) { [void]$t.BotonColor.Focus() }
    })
}

# Pone el cursor en una pieza que acaba de aparecer. Hay que esperar a que esté dibujada.
function Set-Foco($Pieza) {
    [void]$Pieza.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [action[object]]{
        param($pieza)
        [void]$pieza.Focus()
        if ($pieza -is [System.Windows.Controls.TextBox]) { $pieza.SelectAll() }
    }, $Pieza)
}


# ============ 8. CUADRO PARA AÑADIR, QUITAR Y AYUDAR A ENTRAR ============
# Es siempre el mismo, con otros textos. Se abre dentro de la ventana, encima de todo.

function Show-Cuadro {
    param(
        [string]$Titulo, [string]$Texto, [string]$Boton,
        [switch]$ConCampo, [string]$Pista, [string]$Valor, [int]$MaximoLetras,
        [switch]$Directo,            # sin riesgo: Intro acepta en vez de cancelar
        [scriptblock]$AlAceptar,     # recibe (lo escrito, para)
        [object]$Para
    )
    $script:Cuadro = @{ AlAceptar = $AlAceptar; Para = $Para; ConCampo = [bool]$ConCampo; FocoAnterior = [System.Windows.Input.Keyboard]::FocusedElement }
    $ui.CuadroTitulo.Text = $Titulo
    $ui.CuadroTexto.Text = $Texto
    $ui.CuadroAceptar.Content = $Boton
    $ui.CuadroCampo.Visibility = Get-Visibilidad $ConCampo
    $ui.CuadroCampo.MaxLength = $MaximoLetras
    $ui.CuadroCampo.Tag = $Pista
    $ui.CuadroCampo.Text = $Valor
    Set-NombreAccesible $ui.CuadroCampo $Titulo
    Set-NombreAccesible $ui.Cuadro $Titulo
    Show-FalloCuadro ''
    Update-Cuadro
    $ui.Velo.Visibility = 'Visible'
    if ($ConCampo) { Set-Foco $ui.CuadroCampo }
    elseif ($Directo) { Set-Foco $ui.CuadroAceptar }
    else { Set-Foco $ui.CuadroCancelar }
}

function Hide-Cuadro {
    if (-not $script:Cuadro) { return }
    $antes = $script:Cuadro.FocoAnterior
    $script:Cuadro = $null
    $ui.Velo.Visibility = 'Collapsed'
    $ui.CuadroCampo.Text = ''
    if ($antes -and $antes.IsVisible) { [void]$antes.Focus() } else { [void]$ui.BotonAnadir.Focus() }
}

function Show-FalloCuadro([string]$Texto) {
    $ui.CuadroFallo.Text = $Texto
    $ui.CuadroFallo.Visibility = Get-Visibilidad ($Texto -ne '')
}

# El botón de aceptar solo vale si hay algo escrito y no se está haciendo ya.
function Update-Cuadro {
    if (-not $script:Cuadro) { return }
    $listo = -not $script:Cuadro.ConCampo -or $ui.CuadroCampo.Text.Trim()
    $ui.CuadroAceptar.IsEnabled = [bool]$listo -and -not $script:Cuadro.Ocupado
}

function Submit-Cuadro {
    if (-not $script:Cuadro -or -not $ui.CuadroAceptar.IsEnabled) { return }
    & $script:Cuadro.AlAceptar $ui.CuadroCampo.Text.Trim() $script:Cuadro.Para
}

# Hace lo que pide el cuadro. Si sale bien se cierra; si no, lo explica en el mismo cuadro.
function Invoke-Cuadro {
    param([string]$Orden, [hashtable]$Con, [string]$Modulo = 'Motor', [switch]$RecargarCuentas)
    $script:Cuadro.Ocupado = $true
    Show-FalloCuadro ''
    Update-Cuadro
    Start-Trabajo $Orden -Con $Con -Modulo $Modulo -EnFila -Para @{ Cuadro = $script:Cuadro; Recargar = [bool]$RecargarCuentas } -Bien {
        param($resultado, $para)
        if ([object]::ReferenceEquals($script:Cuadro, $para.Cuadro)) { Hide-Cuadro }
        if ($para.Recargar) { Read-Cuentas }
    } -Mal {
        param($mensaje, $para)
        if ([object]::ReferenceEquals($script:Cuadro, $para.Cuadro)) {
            $script:Cuadro.Ocupado = $false
            Show-FalloCuadro $mensaje
            Update-Cuadro
        }
        else { Show-Mensaje 'cuadro' $mensaje -Fallo }
    }
}

function Show-CuadroAnadir {
    Show-Cuadro -Titulo 'Añadir cuenta' -Texto 'Ponle un nombre para distinguirla. Luego inicias sesión con ella.' `
        -Boton 'Añadir' -ConCampo -Pista 'Por ejemplo, Trabajo' -MaximoLetras 80 -AlAceptar {
            param($nombre)
            Invoke-Cuadro 'Add-Cuenta' @{ Nombre = $nombre } -RecargarCuentas
        }
}

function Show-CuadroQuitar([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    Show-Cuadro -Titulo "¿Quitar «$($cuenta.Nombre)»?" `
        -Texto 'Solo desaparece de esta lista. Sus datos no se borran: siguen guardados en este PC.' `
        -Boton 'Quitar' -Para $Id -AlAceptar {
            param($nada, $id)
            Invoke-Cuadro 'Remove-Cuenta' @{ Id = $id } -RecargarCuentas
        }
}

# Sale antes de abrir por primera vez otra cuenta en la app. Windows manda a la ventana normal la
# respuesta de Google y el enlace del correo, así que hay que entrar con el código. Si el enlace se
# abre en este PC, es la ventana normal la que enseña ese código.
function Show-CuadroPrimeraVez([string]$Id, [string[]]$Abrir) {
    $cuenta = Get-CuentaDeLaLista $Id
    $pasos = 'Se abrirá otra ventana de Claude. Entra en ella así:',
        "1. Pulsa «Comenzar».`n2. Escribe el correo de esa cuenta. No uses el botón de Google.`n3. Abre el correo que te llegue y pulsa el enlace. Saldrá un código.`n4. En la ventana nueva, pulsa «Ingresa el código de verificación» y escríbelo.",
        'Si abres el enlace en este PC, el código sale en tu Claude de siempre. Ahí pulsa «Copiar código», no «Inicia sesión aquí en su lugar».'
    Show-Cuadro -Titulo "Entrar en «$($cuenta.Nombre)»" -Texto ($pasos -join "`n`n") -Boton 'Abrir' -Directo -Para $Abrir -AlAceptar {
        param($nada, $ids)
        Hide-Cuadro
        foreach ($id in $ids) { Open-EnApp $id }
    }
}

# La hora de reinicio solo la da Claude Code, y su inicio de sesión va aparte del de la app.
function Show-CuadroReinicio([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    $pasos = 'Para saber a qué hora se reinicia tu uso, esta cuenta tiene que entrar también en la terminal. Es una sola vez y mirarlo no gasta uso.',
        "1. Se abrirá una terminal y, desde ella, una ventana privada del navegador.`n2. Entra con la misma cuenta que usas en la app.`n3. Cuando termine, cierra la terminal y vuelve aquí. La hora saldrá en un minuto o dos."
    Show-Cuadro -Titulo "¿Cuándo se reinicia «$($cuenta.Nombre)»?" -Texto ($pasos -join "`n`n") -Boton 'Iniciar sesión' -Directo -Para $Id -AlAceptar {
        param($nada, $id)
        Hide-Cuadro
        Invoke-Boton "reinicio:$id" 'Start-Cuenta' @{ Id = $id } $id
    }
}

function Show-CuadroEnlace([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    # Si el enlace ya está copiado, se pone solo.
    $copiado = ''
    try { $copiado = [System.Windows.Clipboard]::GetText().Trim() } catch { }
    if ($copiado -notmatch '^claude:\S+$') { $copiado = '' }
    Show-Cuadro -Titulo "Entrar en «$($cuenta.Nombre)»" `
        -Texto "Lo más fácil es entrar con el correo: pulsa el enlace que te llegue, copia el código que salga y escríbelo en la ventana de esta cuenta.`n`n¿Has entrado con Google y la ventana se ha quedado esperando? Copia en el navegador el enlace que abre Claude y pégalo aquí." `
        -Boton 'Iniciar sesión' -ConCampo -Pista 'claude://…' -Valor $copiado -Para $cuenta.CarpetaEscritorio -AlAceptar {
            param($enlace, $carpeta)
            Invoke-Cuadro 'Send-EnlaceEscritorio' @{ CarpetaDatos = $carpeta; Enlace = $enlace } -Modulo 'Escritorio'
        }
}


# ============ 9. REPASO ============
# Se hace al abrir la ventana y cada vez que se vuelve a ella, porque la sesión se
# inicia fuera, en la terminal. Mientras llega lo nuevo se sigue viendo lo de antes.

$script:RepasoPedido = $false
$script:UltimoRepaso = [datetime]::MinValue
$script:DelRepaso = 'Find-Claude', 'Get-EstadoCuenta', 'Get-Avisos', 'Get-EscritorioClaude', 'Get-FichaEscritorio'

function Request-Repaso {
    $script:RepasoPedido = $true
    $script:Reloj.Start()
}

function Start-Repaso {
    $script:RepasoPedido = $false
    $script:UltimoRepaso = Get-Date

    Read-Escritorio
    Start-Trabajo 'Get-Avisos' -Con @{ Modo = $(if (Test-EnApp) { 'app' } else { 'terminal' }) } -Segundos 45 -Bien {
        param($resultado)
        Update-Avisos @($resultado | Where-Object { $_ } | ForEach-Object { [string]$_ })
    } -Mal {
        param($mensaje)
        Show-Mensaje 'avisos' $mensaje -Fallo
    }

    Read-Fichas

    # Lo que queda solo hace falta en la terminal.
    if (Test-EnApp) { Hide-Mensaje 'claude'; Hide-Mensaje 'instalar'; return }

    Start-Trabajo 'Find-Claude' -Segundos 45 -Bien {
        param($resultado)
        $script:HayClaude = [bool]$resultado[0]
        if ($script:HayClaude -or (Test-EnApp)) { Hide-Mensaje 'claude' }
        elseif (-not $script:Mensajes['claude']) {
            Show-Mensaje 'claude' 'Falta Claude Code, el programa con el que se abren las cuentas.' -Fijo -Boton 'Instalar' -AlPulsar { Install-Claude }
        }
        Update-Todo
    } -Mal {
        param($mensaje)
        Show-Mensaje 'claude' $mensaje -Fallo
    }

    foreach ($cuenta in $script:Cuentas) {
        Start-Trabajo 'Get-EstadoCuenta' -Con @{ Id = $cuenta.Id } -Para $cuenta.Id -Segundos 45 -Bien {
            param($resultado, $id)
            $script:Sesiones[$id] = @{ Dato = $resultado[0] }
            Update-Tarjeta $id
        } -Mal {
            param($mensaje, $id)
            $script:Sesiones[$id] = @{ Fallo = $mensaje }
            Update-Tarjeta $id
        }
    }
}

# Mira el correo, el plan y el uso de cada cuenta. También lo llama un reloj, para que se vea al día sin tocar nada.
function Read-Fichas {
    if (-not (Test-EnApp)) { return }
    foreach ($cuenta in $script:Cuentas) {
        Start-Trabajo 'Get-FichaEscritorio' -Con @{ CarpetaDatos = $cuenta.CarpetaEscritorio; CarpetaConfig = $cuenta.CarpetaConfig } -Modulo 'Escritorio' -Para $cuenta.Id -Segundos 45 -Bien {
            param($resultado, $id)
            $script:Fichas[$id] = $resultado | Select-Object -First 1
            Update-Todo
        }
        Read-UsoTerminal $cuenta.Id
    }
}

# Le pregunta a Claude Code el uso de una cuenta. Tarda unos segundos y no conviene repetirlo mucho,
# así que se hace cada 10 minutos, o antes si mientras tanto se ha reiniciado un límite.
function Read-UsoTerminal([string]$Id) {
    $ahora = Get-Date
    $antes = $script:PedidoUso[$Id]
    if ($antes) {
        $reiniciado = $false
        $uso = $script:UsosTerminal[$Id]
        if ($uso) { foreach ($r in $uso.ReinicioSesion, $uso.ReinicioSemana) { if ($r -and $r -gt $antes -and $r -lt $ahora) { $reiniciado = $true } } }
        # Si aún no se sabe nada, puede que acabe de iniciar sesión: se prueba más a menudo.
        $espera = if ($uso) { 10 } else { 1 }
        if (($ahora - $antes).TotalMinutes -lt $espera -and -not $reiniciado) { return }
    }
    $script:PedidoUso[$Id] = $ahora
    # Si no contesta, se queda lo último que se supo, con su hora.
    Start-Trabajo 'Get-UsoCuenta' -Con @{ Id = $Id } -Para $Id -Segundos 90 -Bien {
        param($resultado, $id)
        $uso = $resultado | Select-Object -First 1
        if ($uso) {
            Show-Reinicios
            $script:UsosTerminal[$id] = $uso
            Add-PorReiniciar $id $uso
        }
        $script:FaltaTerminal[$id] = -not $uso -and -not $script:UsosTerminal[$id]
        Update-Todo
    }
}

# Mira si está la app de escritorio. Si falta, o falta Escritorio.psm1, solo se ofrece la terminal.
function Read-Escritorio {
    if (-not (Test-Path -LiteralPath $script:Modulos.Escritorio)) { $script:HayEscritorio = $false; return }
    Start-Trabajo 'Get-EscritorioClaude' -Modulo 'Escritorio' -Segundos 45 -Bien {
        param($resultado)
        $antes = Test-EnApp
        $script:HayEscritorio = [bool]($resultado[0] -and $resultado[0].Disponible)
        Update-Todo
        if ($script:UltimoRepaso -ne [datetime]::MinValue -and $antes -ne (Test-EnApp)) { Request-Repaso }
    } -Mal {
        if ($null -eq $script:HayEscritorio) { $script:HayEscritorio = $false }
        Update-Todo
    }
    if ($null -eq $script:HayEnlace) {
        Start-Trabajo 'Get-Command' -Con @{ Name = 'Send-EnlaceEscritorio'; ErrorAction = 'SilentlyContinue' } -Modulo 'Escritorio' -Bien {
            param($resultado)
            $script:HayEnlace = [bool]$resultado[0]
            Update-Todo
        }
    }
}

# Deja en la ventana los avisos de ahora: quita los que ya no valen y no repite los cerrados.
function Update-Avisos([string[]]$Textos) {
    Hide-Mensaje 'avisos'
    foreach ($clave in @($script:Mensajes.Keys | Where-Object { $_ -like 'aviso:*' })) {
        if ($Textos -notcontains $clave.Substring(6)) { Hide-Mensaje $clave }
    }
    foreach ($texto in $Textos) {
        $clave = "aviso:$texto"
        if (-not $script:Mensajes[$clave] -and -not $script:AvisosCerrados[$clave]) { Show-Mensaje $clave $texto }
    }
}

function Install-Claude {
    $boton = $script:Mensajes['claude'].BotonMensaje
    $boton.IsEnabled = $false
    Hide-Mensaje 'instalar'
    Start-Trabajo 'Install-ClaudeCode' -Bien {
        Show-Mensaje 'claude' 'El instalador está abierto en otra ventana. Cuando termine, vuelve a esta.' -Fijo -Boton 'Instalar' -AlPulsar { Install-Claude }
    } -Mal {
        param($mensaje)
        if ($script:Mensajes['claude']) { $script:Mensajes['claude'].BotonMensaje.IsEnabled = $true }
        Show-Mensaje 'instalar' $mensaje -Fallo
    }
}

# Lee las cuentas del motor y vuelve a pintar todo.
function Read-Cuentas {
    # Van en fila, así que el modo se sabe antes de pintar las cuentas.
    Start-Trabajo 'Get-Modo' -EnFila -Bien {
        param($resultado)
        $script:Modo = [string]$resultado[0]
    }
    Start-Trabajo 'Get-Cuentas' -EnFila -Bien {
        param($resultado)
        Hide-Mensaje 'cuentas'
        $ui.TextoVacio.Text = 'Todavía no hay ninguna cuenta. Añade la primera para empezar.'
        Show-Cuentas $resultado
        $script:CuentasLeidas = $true
        Request-Repaso
    } -Mal {
        param($mensaje)
        $ui.TextoVacio.Text = 'No se han podido leer las cuentas.'
        Update-Ventana
        $script:CuentasLeidas = $true
        Show-Mensaje 'cuentas' $mensaje -Fallo -Fijo -Boton 'Reintentar' -AlPulsar { Read-Cuentas }
    }
}


# ============ 10. ARRANQUE ============

# Dibuja la ventana en un PNG, a más tamaño del real para que se vea nítida.
function Save-Captura([string]$Ruta) {
    $ui.Ventana.UpdateLayout()
    $escala = 1.5
    $foto = New-Object System.Windows.Media.Imaging.RenderTargetBitmap `
        ([int][math]::Ceiling($ui.Lienzo.ActualWidth * $escala)), ([int][math]::Ceiling($ui.Lienzo.ActualHeight * $escala)), `
        (96 * $escala), (96 * $escala), ([System.Windows.Media.PixelFormats]::Pbgra32)
    $foto.Render($ui.Lienzo)
    $png = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $png.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($foto))
    $archivo = [System.IO.File]::Create($Ruta)
    try { $png.Save($archivo) } finally { $archivo.Dispose() }
}

function Open-Ventana {
    # El reloj que recoge los trabajos. Se para solo cuando no hay nada pendiente.
    $script:Reloj = New-Object System.Windows.Threading.DispatcherTimer
    $script:Reloj.Interval = [timespan]::FromMilliseconds(50)
    $script:Reloj.Add_Tick({
        Receive-Trabajos
        $repasando = @($script:Trabajos | Where-Object { $script:DelRepaso -contains $_.Orden }).Count
        if ($script:RepasoPedido -and -not $repasando -and ((Get-Date) - $script:UltimoRepaso).TotalSeconds -ge 2) { Start-Repaso }
        if ($script:Trabajos.Count -or $script:RepasoPedido) { return }
        $script:Reloj.Stop()
        if ($Captura) { Save-Captura $rutaCaptura; $ui.Ventana.Close() }
    })
    $relojFichas = New-Object System.Windows.Threading.DispatcherTimer
    $relojFichas.Interval = [timespan]::FromMinutes(1)
    $relojFichas.Add_Tick({ Show-Reinicios; Read-Fichas })
    if (-not $Captura) { $relojFichas.Start() }
    $script:Hilos = New-Hilos 6
    $script:HiloEnFila = New-Hilos 1
    if (-not (Test-Path -LiteralPath $script:Modulos.Motor)) { throw 'Falta el archivo app\Motor.psm1. Copia otra vez la carpeta entera.' }

    # La ventana del XAML. $ui tiene todas sus piezas por nombre: $ui.BotonAnadir, $ui.Tarjetas...
    $script:Xaml = New-Object System.Xml.XmlDocument
    $script:Xaml.Load((Join-Path $PSScriptRoot 'Interfaz.xaml'))
    $ventana = [System.Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $script:Xaml))
    $script:ui = @{}
    foreach ($par in [System.Windows.NameScope]::GetNameScope($ventana)) { $script:ui[$par.Key] = $par.Value }

    # Las cuentas se van leyendo en otro hilo mientras se prepara lo demás.
    $script:CuentasLeidas = $false
    Read-Cuentas
    Read-Escritorio

    try {
        if (-not ('MoreClaudes.Windows' -as [type])) { Add-Type -TypeDefinition $script:CodigoWindows }
        [MoreClaudes.Windows]::Identificar('MoreClaudes')
    }
    catch { }   # sin esto la ventana funciona igual, con la barra de título de siempre

    Initialize-Paleta
    $ui.BotonAbrirTodas.Add_Click({ Open-Todas })
    $ui.BotonAnadir.Add_Click({ Show-CuadroAnadir })
    $ui.ModoApp.Add_Checked({ if (-not $script:PintandoModo) { Set-ModoVentana 'app' } })
    $ui.ModoTerminal.Add_Checked({ if (-not $script:PintandoModo) { Set-ModoVentana 'terminal' } })
    $ui.CuadroAceptar.Add_Click({ Submit-Cuadro })
    $ui.CuadroCancelar.Add_Click({ Hide-Cuadro })
    $ui.CuadroCampo.Add_TextChanged({ Update-Cuadro })
    $ui.Cuadro.Add_PreviewKeyDown({
        if ($_.Key -eq 'Escape') { $_.Handled = $true; Hide-Cuadro }
        elseif ($_.Key -eq 'Return' -and $ui.CuadroCampo.IsKeyboardFocused) { $_.Handled = $true; Submit-Cuadro }
    })
    $ventana.Add_PreviewKeyDown({ if ($_.Key -eq 'F5') { $_.Handled = $true; Request-Repaso } })
    $ui.Zona.Add_SizeChanged({ Set-Columnas })
    $ventana.Add_Activated({ Request-Repaso })
    $ventana.Add_SourceInitialized({
        if ('MoreClaudes.Windows' -as [type]) {
            $c = $ui.Ventana.FindResource('Fondo').Color
            $manejador = (New-Object System.Windows.Interop.WindowInteropHelper $ui.Ventana).Handle
            [MoreClaudes.Windows]::PintarBarra($manejador, ($c.R + 256 * $c.G + 65536 * $c.B))
        }
    })
    # La ventana crece con lo que tiene dentro. Si se sale por abajo, sube.
    $ventana.MaxHeight = [System.Windows.SystemParameters]::WorkArea.Height
    $ventana.Add_SizeChanged({
        $pantalla = [System.Windows.SystemParameters]::WorkArea
        $v = $ui.Ventana
        if ($v.SizeToContent -eq 'Height' -and $v.IsLoaded -and $v.Top + $v.ActualHeight -gt $pantalla.Bottom) {
            $v.Top = [math]::Max($pantalla.Top, $pantalla.Bottom - $v.ActualHeight)
        }
    })
    # Si algo falla por sorpresa, se cuenta en la ventana en vez de cerrarla.
    $ventana.Dispatcher.Add_UnhandledException({
        $_.Handled = $true
        Show-Mensaje 'ventana' $_.Exception.Message -Titulo 'Algo ha fallado en la ventana' -Fallo
    })

    if ($Captura) {
        $ventana.WindowStartupLocation = 'Manual'
        $ventana.Left = -20000
        $ventana.ShowActivated = $false
        $ventana.ShowInTaskbar = $false
    }

    # Se espera un momento a tener las cuentas y saber si hay app, para que la ventana salga ya completa.
    $limite = (Get-Date).AddSeconds(3)
    while ((-not $script:CuentasLeidas -or $null -eq $script:HayEscritorio) -and (Get-Date) -lt $limite) {
        Start-Sleep -Milliseconds 15
        Receive-Trabajos
    }
    Set-Foco $ui.BotonAbrirTodas
    [void]$ventana.ShowDialog()
    if ($script:Bandeja) { $script:Bandeja.Dispose() }

    # Si se cierra justo después de pulsar un botón, se le deja acabar.
    $limite = (Get-Date).AddSeconds(15)
    while (@($script:Trabajos | Where-Object { $script:DelRepaso -notcontains $_.Orden -and $_.Orden -ne 'Get-UsoCuenta' -and -not $_.Espera.IsCompleted }).Count -and (Get-Date) -lt $limite) {
        Start-Sleep -Milliseconds 50
    }
}

if ($Captura) {
    $rutaCaptura = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Captura)
    Open-Ventana
}
else {
    try { Open-Ventana }
    catch {
        # Sin ventana no hay otro sitio donde contarlo.
        [void][System.Windows.MessageBox]::Show("No se ha podido abrir More Claudes.`n`n$(Get-TextoError $_)", 'More Claudes', 'OK', 'Error')
    }
}
# Termina sin esperar a las comprobaciones que hayan quedado a medias.
[Environment]::Exit(0)
