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
   10. GitHub: la gráfica de contribuciones
   11. Arranque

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

# Los textos van con T, que los da en el idioma elegido. Los módulos y sus hilos lo miran en esta variable.
Import-Module ([Management.Automation.WildcardPattern]::Escape("$PSScriptRoot\Idioma.psm1"))
$env:MORECLAUDES_IDIOMA = Get-Idioma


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
        [DllImport("shell32.dll", PreserveSig = false)]
        static extern void SHGetPropertyStoreForWindow(IntPtr ventana, ref Guid tipo, out IPropertyStore datos);

        // Barra de titulo oscura (20) y del mismo color que la ventana (35, solo en Windows 11)
        public static void PintarBarra(IntPtr ventana, int color) {
            int si = 1;
            DwmSetWindowAttribute(ventana, 20, ref si, 4);
            DwmSetWindowAttribute(ventana, 35, ref color, 4);
        }

        // Para que en la barra de tareas salga como app propia y no como PowerShell
        public static void Identificar(string id) { SetCurrentProcessExplicitAppUserModelID(id); }

        // Lo que Windows guarda al fijarla en la barra de tareas. Sin esto fijaria PowerShell, que no abre nada.
        // Hay que quitarlo, con textos vacios, antes de cerrar la ventana.
        public static void Fijable(IntPtr ventana, string orden, string icono, string nombre, string id) {
            Guid tipo = typeof(IPropertyStore).GUID;
            IPropertyStore datos;
            SHGetPropertyStoreForWindow(ventana, ref tipo, out datos);
            var textos = new[] { orden, icono, nombre, id };       // propiedades 2, 3, 4 y 5 de System.AppUserModel
            for (int i = 0; i < textos.Length; i++) {
                bool vacio = string.IsNullOrEmpty(textos[i]);
                var clave = new Propiedad { Grupo = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Numero = i + 2 };
                var valor = new Valor { Tipo = (short)(vacio ? 0 : 31), Texto = vacio ? IntPtr.Zero : Marshal.StringToCoTaskMemUni(textos[i]) };
                try { datos.SetValue(ref clave, ref valor); }
                finally { Marshal.FreeCoTaskMem(valor.Texto); }
            }
        }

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

        [StructLayout(LayoutKind.Sequential)]
        struct Propiedad { public Guid Grupo; public int Numero; }

        [StructLayout(LayoutKind.Sequential)]
        struct Valor { public short Tipo, a, b, c; public IntPtr Texto, d; }

        [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IPropertyStore {
            void GetCount(out uint a);
            void GetAt(uint a, out Propiedad b);
            void GetValue(ref Propiedad a, out Valor b);
            void SetValue(ref Propiedad clave, ref Valor valor);
            void Commit();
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
            $fallo = (T 'Está tardando demasiado en responder.')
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

# Los textos escritos en el XAML, que están en español: de qué pieza son y en qué propiedad.
function Get-Textos($Pieza) {
    if ($Pieza -isnot [System.Windows.FrameworkElement]) { return }
    $nombre = [System.Windows.Automation.AutomationProperties]::NameProperty
    foreach ($propiedad in 'Text', 'Content', 'Header', 'ToolTip') {
        if ($Pieza -is [System.Windows.Controls.TextBox] -or $Pieza.$propiedad -isnot [string] -or -not $Pieza.$propiedad) { continue }
        @{ Pieza = $Pieza; Propiedad = $propiedad; Texto = $Pieza.$propiedad }
    }
    if ($Pieza.GetValue($nombre)) { @{ Pieza = $Pieza; Propiedad = $nombre; Texto = $Pieza.GetValue($nombre) } }
    foreach ($hija in [System.Windows.LogicalTreeHelper]::GetChildren($Pieza)) { Get-Textos $hija }
    if ($Pieza.ContextMenu) { Get-Textos $Pieza.ContextMenu }
}

# Los pone en el idioma elegido.
function Set-Textos($Textos) {
    foreach ($t in $Textos) {
        if ($t.Propiedad -is [string]) { $t.Pieza.($t.Propiedad) = T $t.Texto } else { $t.Pieza.SetValue($t.Propiedad, (T $t.Texto)) }
    }
}

# Crea una copia de una plantilla del XAML y devuelve sus piezas por nombre.
function New-Pieza([string]$Plantilla) {
    $raiz = $ui.Ventana.FindResource($Plantilla).LoadContent()
    $piezas = @{ Raiz = $raiz }
    $dentro = "//*[local-name()='DataTemplate' and @*[local-name()='Key']='$Plantilla']//@*[name()='x:Name']"
    foreach ($nombre in $script:Xaml.SelectNodes($dentro)) {
        $piezas[$nombre.Value] = [System.Windows.NameScope]::GetNameScope($raiz).FindName($nombre.Value)
    }
    Set-Textos (Get-Textos $raiz)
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
        $clave = $this.Tag
        Start-Cambio { Hide-Mensaje $clave }
        [void]$ui.BotonAnadir.Focus()
    })

    $script:Mensajes[$Clave] = $m
    Start-Entrada $m.Raiz 0 -8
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
$script:Actualizando = @{}       # cuentas de las que se espera el uso tras pulsar «Actualizar usos»
$script:SinActualizar = @()      # nombres de las que no han contestado
$script:YaEntraron = @{}         # tarjetas que ya han hecho su animación de entrada
$script:PedidoUso = @{}          # Id de la cuenta -> cuándo se le preguntó a Claude Code por última vez
$script:UsoIlegible = @{}        # Id de la cuenta -> desde cuándo contesta Claude Code sin decir su uso
$script:FaltaTerminal = @{}      # Id de la cuenta -> $true si Claude Code no ha sabido decir su uso
$script:PorReiniciar = @{}       # límites casi agotados -> de qué cuenta son y cuándo se reinician, para avisar
$script:Ocupado = @{}            # botones que están haciendo algo -> desde cuándo
$script:Listo = @{}              # botones de abrir que acaban de terminar bien
$script:VanTodas = $false        # si se están abriendo todas en la app
$script:Relojes = @{}            # lo que queda por hacer dentro de un momento
$script:EnCambio = $false        # si se está cambiando algo sin animarlo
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
# ---- Animaciones ----
# Sin ellas si en Windows están quitados los efectos de animación, al hacer una captura y dentro de Start-Cambio.
function Test-Movimiento { -not $Captura -and [System.Windows.SystemParameters]::ClientAreaAnimation }
function Test-Animar { (Test-Movimiento) -and -not $script:EnCambio }

# De -Desde a -Hasta, frenando al final (más cuanto mayor sea -Freno) o, con -Suave, también al empezar. Con -Espera se queda quieta en -Desde ese tiempo.
function New-Animacion([double]$Desde, [double]$Hasta, [int]$Ms, [int]$Espera = 0, [double]$Freno = 3, [switch]$Suave) {
    $a = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $frenar = New-Object System.Windows.Media.Animation.PowerEase
    $frenar.Power = $Freno
    if ($Suave) { $frenar.EasingMode = 'EaseInOut' } else { $frenar.EasingMode = 'EaseOut' }
    [void]$a.KeyFrames.Add((New-Object System.Windows.Media.Animation.DiscreteDoubleKeyFrame $Desde, ([timespan]::Zero)))
    [void]$a.KeyFrames.Add((New-Object System.Windows.Media.Animation.DiscreteDoubleKeyFrame $Desde, ([timespan]::FromMilliseconds($Espera))))
    [void]$a.KeyFrames.Add((New-Object System.Windows.Media.Animation.EasingDoubleKeyFrame $Hasta, ([timespan]::FromMilliseconds($Espera + $Ms)), $frenar))
    $a.FillBehavior = 'Stop'      # al acabar manda el valor de verdad, que ya está puesto
    $a
}

# Aparece poco a poco, subiendo unos píxeles.
function Start-Entrada($Pieza, [int]$Espera = 0, [int]$Subida = 14) {
    if (-not (Test-Animar)) { return }
    $Pieza.RenderTransform = New-Object System.Windows.Media.TranslateTransform
    $Pieza.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-Animacion 0 1 320 $Espera))
    $Pieza.RenderTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, (New-Animacion $Subida 0 420 $Espera))
}

# El borde de la tarjeta toma el color de su cuenta mientras tiene el ratón encima o se está abriendo.
function Set-BordeTarjeta([string]$Id, [bool]$Encima) {
    $t = $script:Tarjetas[$Id]
    if (-not $t) { return }
    $color = $ui.Ventana.FindResource('Linea').Color
    if ($Encima -or (Get-EstadoAbrir $Id)) { $color = $t.Color }
    $ms = 0
    if (Test-Animar) { $ms = 180 }
    $a = New-Object System.Windows.Media.Animation.ColorAnimation $color, ([System.Windows.Duration][timespan]::FromMilliseconds($ms))
    $t.Raiz.BorderBrush.BeginAnimation([System.Windows.Media.SolidColorBrush]::ColorProperty, $a)
}

# Cómo va el botón de abrir de una cuenta: 'abriendo', 'listo' o nada.
function Get-EstadoAbrir([string]$Id) {
    if ($script:Ocupado["abrir:$Id"] -or $script:Ocupado['todas']) { 'abriendo' }
    elseif ($script:Listo["abrir:$Id"] -or $script:Listo['todas']) { 'listo' }
    else { '' }
}

# Cambia el texto de un botón: el de antes sale por arriba y el nuevo entra por abajo.
function Set-TextoBoton($Entra, $Sale, [string]$Texto) {
    $antes = $Entra.Text
    if ($antes -ceq $Texto) { return }
    $Entra.Text = $Texto
    if (-not $Entra.IsLoaded -or -not (Test-Animar)) { return }
    $Sale.Text = $antes
    $opacidad = [System.Windows.UIElement]::OpacityProperty
    $altura = [System.Windows.Media.TranslateTransform]::YProperty
    foreach ($pieza in $Entra, $Sale) { $pieza.RenderTransform = New-Object System.Windows.Media.TranslateTransform }
    $Sale.BeginAnimation($opacidad, (New-Animacion 1 0 150))
    $Sale.RenderTransform.BeginAnimation($altura, (New-Animacion 0 -12 220))
    $Entra.BeginAnimation($opacidad, (New-Animacion 0 1 220 70))
    $Entra.RenderTransform.BeginAnimation($altura, (New-Animacion 14 0 320 50))
}

# Un reflejo que recorre el botón mientras se abre la cuenta.
function Set-Brillo($Pieza, [bool]$Si, $Color) {
    if ($Si -eq [bool]$Pieza.Tag -or ($Si -and -not (Test-Movimiento))) { return }
    $Pieza.Tag = $Si
    if (-not $Si) { $Pieza.Background = $null; return }
    $brocha = New-Object System.Windows.Media.LinearGradientBrush
    $brocha.StartPoint = '0,0'
    $brocha.EndPoint = '1,0'
    foreach ($punto in @(0, 0.1), @(90, 0.5), @(0, 0.9)) {
        $tono = [System.Windows.Media.Color]::FromArgb($punto[0], $Color.R, $Color.G, $Color.B)
        $brocha.GradientStops.Add((New-Object System.Windows.Media.GradientStop $tono, $punto[1]))
    }
    $brocha.RelativeTransform = New-Object System.Windows.Media.TranslateTransform
    $Pieza.Background = $brocha
    $a = New-Animacion -0.85 0.9 1000 -Freno 1
    $a.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $brocha.RelativeTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $a)
}

# Una onda que sale de donde se ha pulsado y llena el botón. Sin -Desde, sale del centro.
function Start-Onda($Pieza, $Color, $Desde) {
    if (-not $Pieza.IsLoaded -or -not (Test-Animar)) { return }
    if (-not $Desde) { $Desde = New-Object System.Windows.Point ($Pieza.ActualWidth / 2), ($Pieza.ActualHeight / 2) }
    $brocha = New-Object System.Windows.Media.RadialGradientBrush
    $brocha.MappingMode = 'Absolute'
    $brocha.Center = $Desde
    $brocha.GradientOrigin = $Desde
    foreach ($punto in @(150, 0), @(150, 0.92), @(0, 1)) {
        $tono = [System.Windows.Media.Color]::FromArgb($punto[0], $Color.R, $Color.G, $Color.B)
        $brocha.GradientStops.Add((New-Object System.Windows.Media.GradientStop $tono, $punto[1]))
    }
    $Pieza.Background = $brocha
    $radio = [math]::Max($Desde.X, $Pieza.ActualWidth - $Desde.X) * 1.15
    foreach ($eje in 'RadiusXProperty', 'RadiusYProperty') {
        $brocha.BeginAnimation([System.Windows.Media.RadialGradientBrush]::$eje, (New-Animacion 12 $radio 550))
    }
    $Pieza.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-Animacion 1 0 450 200))
}

# Los colores de un botón de abrir: los suyos o, mientras abre, unos apagados, para que se note de un vistazo.
function Set-ColorBoton($Boton, $Fondo, [bool]$Abriendo) {
    $oscuro = $ui.Ventana.FindResource('SobreDestacado').Color
    if ($Abriendo) { $Fondo = Join-Color $Fondo $ui.Ventana.FindResource('Tarjeta').Color 0.72 }
    if ((Get-Contraste $Fondo $oscuro) -lt 4.5) { $Boton.Foreground = New-Pincel ([System.Windows.Media.Colors]::White) } else { $Boton.Foreground = New-Pincel $oscuro }
    if ($Boton.Uid -eq "$Fondo") { return }
    $antes = $Boton.Background.Color
    $Boton.Uid = "$Fondo"
    $Boton.Background = New-Object System.Windows.Media.SolidColorBrush $Fondo
    if (-not $Boton.IsLoaded -or -not (Test-Animar)) { return }
    $a = New-Object System.Windows.Media.Animation.ColorAnimation $antes, $Fondo, ([System.Windows.Duration][timespan]::FromMilliseconds(220))
    $a.FillBehavior = 'Stop'
    $Boton.Background.BeginAnimation([System.Windows.Media.SolidColorBrush]::ColorProperty, $a)
}

# La pastilla de cada selector se desliza hasta la opción elegida.
function Update-Pastillas {
    foreach ($par in @($ui.PastillaModo, $ui.ModoApp, $ui.ModoTerminal), @($ui.PastillaIdioma, $ui.IdiomaEN, $ui.IdiomaES)) {
        $pastilla = $par[0]
        $opcion = $par[1..2] | Where-Object { $_.IsChecked } | Select-Object -First 1
        if (-not $opcion -or -not $opcion.ActualWidth) { continue }
        $x = $opcion.TranslatePoint((New-Object System.Windows.Point 0, 0), $pastilla.Parent).X
        $sitio = "$x $($opcion.ActualWidth)"
        if ($pastilla.Tag -eq $sitio) { continue }
        $mover = $pastilla.Tag -and (Test-Animar)      # la primera vez sale ya en su sitio
        $pastilla.Tag = $sitio
        $antesX = $pastilla.RenderTransform.X
        $antesAncho = $pastilla.ActualWidth
        $pastilla.RenderTransform.X = $x
        $pastilla.Width = $opcion.ActualWidth
        if ($mover) {
            $pastilla.RenderTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, (New-Animacion $antesX $x 320))
            $pastilla.BeginAnimation([System.Windows.FrameworkElement]::WidthProperty, (New-Animacion $antesAncho $opcion.ActualWidth 320))
        }
    }
}

# Hace un cambio grande sin saltos: lo de antes queda en una foto encima, que se va mientras debajo ya está
# lo nuevo. Con -Ola se borra de derecha a izquierda; si no, se desvanece. -Salvo es el selector que se ha
# pulsado, que se mueve por su cuenta.
function Start-Cambio([scriptblock]$Hacer, $Salvo, [switch]$Ola) {
    if (-not $ui.Ventana.IsLoaded -or -not (Test-Animar)) { & $Hacer; return }
    $foto = $ui.FotoCambio
    $imagen = New-Foto ([System.Windows.PresentationSource]::FromVisual($ui.Ventana).CompositionTarget.TransformToDevice.M11)
    $todo = New-Object System.Windows.Rect $ui.Lienzo.RenderSize
    if ($Salvo) { Update-Pastillas }      # esta sí se mueve, y después de la foto
    Start-Quieto { & $Hacer; $ui.Ventana.UpdateLayout() }

    $foto.Source = $imagen
    $foto.Clip = $null
    if ($Salvo) {
        $hueco = $Salvo.TransformToAncestor($ui.Lienzo).TransformBounds((New-Object System.Windows.Rect $Salvo.RenderSize))
        $foto.Clip = New-Object System.Windows.Media.CombinedGeometry 'Exclude',
            (New-Object System.Windows.Media.RectangleGeometry $todo), (New-Object System.Windows.Media.RectangleGeometry $hueco, 7, 7)
    }
    if ($Ola) {
        $ms = 700
        $mascara = New-Object System.Windows.Media.LinearGradientBrush
        $mascara.StartPoint = '0,0'
        $mascara.EndPoint = '1,0'
        $mascara.GradientStops.Add((New-Object System.Windows.Media.GradientStop (ConvertTo-Color '#FF000000'), 0))
        $mascara.GradientStops.Add((New-Object System.Windows.Media.GradientStop (ConvertTo-Color '#00000000'), 0.18))
        $mascara.RelativeTransform = New-Object System.Windows.Media.TranslateTransform -0.18, 0
        $foto.OpacityMask = $mascara
        $foto.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
        $foto.Opacity = 1
        $mascara.RelativeTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, (New-Animacion 1 -0.18 $ms -Freno 1.6))
    }
    else {
        $ms = 220
        $foto.OpacityMask = $null
        $foto.Opacity = 0
        $foto.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-Animacion 1 0 $ms))
    }
    Start-Despues 'cambio' $ms { $ui.FotoCambio.Source = $null }
}

# El icono de «Actualizar usos» gira mientras se espera, y termina la vuelta al acabar.
function Set-Giro([bool]$Girar) {
    if ($Girar -eq [bool]$script:Girando -or -not (Test-Animar)) { return }
    $script:Girando = $Girar
    $angulo = [System.Windows.Media.RotateTransform]::AngleProperty
    $giro = $ui.IconoActualizar.RenderTransform
    if ($Girar) {
        $a = New-Object System.Windows.Media.Animation.DoubleAnimation 0, 360, ([System.Windows.Duration][timespan]::FromMilliseconds(1000))
        $a.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $giro.BeginAnimation($angulo, $a)
    }
    else { $giro.BeginAnimation($angulo, (New-Animacion $giro.Angle 360 400)) }
}

# Lo que se haga dentro no se anima.
function Start-Quieto([scriptblock]$Dentro) {
    $estaba = $script:EnCambio
    $script:EnCambio = $true
    try { & $Dentro } finally { $script:EnCambio = $estaba }
}

function Show-Cuentas($Lista) {
    $script:Cuentas = @($Lista | Where-Object { $_ } | ForEach-Object { ConvertTo-Cuenta $_ })
    $script:Tarjetas.Clear()
    $ui.Tarjetas.Children.Clear()
    $nuevas = 0
    foreach ($cuenta in $script:Cuentas) {
        $conocida = $script:YaEntraron[$cuenta.Id]
        $t = New-Tarjeta $cuenta.Id
        $script:Tarjetas[$cuenta.Id] = $t
        [void]$ui.Tarjetas.Children.Add($t.Raiz)
        # Solo la primera vez, una detrás de otra. Si la tarjeta ya estaba, la nueva sale tal cual, sin llenar otra vez sus barras.
        if ($conocida) { Start-Quieto { Update-Tarjeta $cuenta.Id } }
        else {
            Update-Tarjeta $cuenta.Id
            Start-Entrada $t.Raiz (70 * $nuevas)
            $script:YaEntraron[$cuenta.Id] = $true
            $nuevas++
        }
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
    $t.Raiz.Tag = $Id
    $t.Raiz.BorderBrush = New-Object System.Windows.Media.SolidColorBrush $ui.Ventana.FindResource('Linea').Color
    $t.Raiz.Add_MouseEnter({ Set-BordeTarjeta $this.Tag $true })
    $t.Raiz.Add_MouseLeave({ Set-BordeTarjeta $this.Tag $false })
    $t.BotonAbrir.Add_Loaded({ $this.Template.FindName('Velo', $this).Background = [System.Windows.Media.Brushes]::White })
    $t.SombraAbrir.Effect = New-Object System.Windows.Media.Effects.DropShadowEffect -Property @{ BlurRadius = 18; ShadowDepth = 5; Direction = 270; Opacity = 0.45 }
    # La onda sale nada más apretar, sin esperar a soltar. Con el teclado no hay punto: sale del centro.
    $t.BotonAbrir.Add_PreviewMouseLeftButtonDown({
        $onda = $script:Tarjetas[$this.Tag].OndaAbrir
        if ((Get-EstadoAbrir $this.Tag) -ne 'abriendo') { Start-Onda $onda ([System.Windows.Media.Colors]::White) $_.GetPosition($onda) }
    })
    $t.BotonAbrir.Add_Click({
        if (-not $this.IsMouseOver -and (Get-EstadoAbrir $this.Tag) -ne 'abriendo') { Start-Onda $script:Tarjetas[$this.Tag].OndaAbrir ([System.Windows.Media.Colors]::White) }
        Open-Cuenta $this.Tag
    })
    $t.BotonReinicio.Add_Click({ Show-CuadroReinicio $this.Tag })
    $t.BotonEnlace.Add_Click({ Show-CuadroEnlace $this.Tag })
    $t.BotonCarpeta.Add_Click({ Edit-Carpeta $this.Tag })
    $t.BotonColor.Add_Click({ Edit-Color $this.Tag })
    $t.BotonNombre.Add_Click({ Edit-Nombre $this.Tag })
    $t.BotonMas.Add_Click({ Open-Menu $this })
    $t.OpcionNombre.Add_Click({ Edit-Nombre $this.Tag })
    $t.OpcionColor.Add_Click({ Edit-Color $this.Tag })
    $t.OpcionQuitar.Add_Click({ Show-CuadroQuitar $this.Tag })
    $t.CampoNombre.Add_PreviewKeyDown({
        if ($_.Key -eq 'Return') { $_.Handled = $true; Save-Nombre $this.Tag -DevolverFoco }
        elseif ($_.Key -eq 'Escape') { $_.Handled = $true; Save-Nombre $this.Tag -Descartar -DevolverFoco }
    })
    $t.CampoNombre.Add_LostKeyboardFocus({ Save-Nombre $this.Tag })
    $t
}

# El menú de los tres puntos se abre debajo, con su lado derecho a la altura del botón.
function Open-Menu($Boton) {
    $menu = $Boton.ContextMenu
    $menu.PlacementTarget = $Boton
    $menu.Placement = 'Bottom'
    if ([System.Windows.SystemParameters]::MenuDropAlignment) { $menu.HorizontalOffset = 12 }
    else { $menu.HorizontalOffset = $Boton.ActualWidth + 12 - $menu.MinWidth }
    $menu.IsOpen = $true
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
        if ($cuenta.EsNormal) { $texto = (T 'Tu Claude de siempre') } else { $texto = (T 'En su propia ventana') }
    }
    elseif ($faltaClaude) { $texto = (T 'Falta Claude Code') }
    elseif ($iniciada) {
        $texto = [string]$sesion.Dato.Correo
        if (-not $texto) { $texto = (T 'Sesión iniciada') }
        $plan = [string]$sesion.Dato.Plan
        $detalle = [string]$sesion.Dato.Detalle
    }
    elseif ($sinSesion) {
        $texto = (T 'Falta iniciar sesión')
        $detalle = [string]$sesion.Dato.Detalle
    }
    elseif ($sesion -and $sesion.Fallo -and $script:HayClaude) {
        $texto = (T 'No se ha podido comprobar la sesión')
        $detalle = $sesion.Fallo
    }
    else {
        $texto = (T 'Comprobando la sesión…')
        $comprobando = $true
    }
    if ($plan -and $plan -notlike 'Plan*') { $plan = T 'Plan {0}' ($plan.Substring(0, 1).ToUpper() + $plan.Substring(1)) }
    if ($enApp -and $Id -eq (Get-MasLibre)) { $plan = (@($plan, (T 'La más libre ahora')) | Where-Object { $_ }) -join '. ' }
    $t.TextoSesion.Text = $texto
    $t.Aro.Visibility = Get-Visibilidad $comprobando
    $t.TextoPlan.Text = $plan
    $t.TextoPlan.Visibility = Get-Visibilidad ($plan -ne '')
    $t.TextoDetalle.Text = $detalle
    $t.TextoDetalle.Visibility = Get-Visibilidad ($detalle -ne '')

    # Carpeta. Detrás de cada barra va un espacio invisible para que la ruta pueda
    # partirse por ahí y se vea entera.
    $t.CajaCarpeta.Visibility = Get-Visibilidad (-not $enApp)
    if ($cuenta.CarpetaTrabajo) { $carpeta = $cuenta.CarpetaTrabajo } else { $carpeta = (T 'Sin elegir') }
    $t.TextoCarpeta.Text = $carpeta.Replace('\', '\' + [char]0x200B)

    # Uso del plan. Hasta que se ha mirado una vez, no se dice nada.
    $t.CajaUso.Visibility = Get-Visibilidad ($enApp -and $ficha)
    $uso = Get-UsoTarjeta $Id
    $perdido = Test-UsoPerdido $Id
    $t.BotonReinicio.Visibility = Get-Visibilidad ($script:FaltaTerminal[$Id] -and -not $script:Ocupado["reinicio:$Id"])
    $t.BarrasUso.Visibility = Get-Visibilidad $uso
    if ($uso) {
        # Un dato de hace rato se ve apagado, para no tomarlo por el de ahora.
        $viejo = ((Get-Date) - $uso.Fecha).TotalMinutes -ge 60
        if ($viejo) { $t.BarrasUso.Opacity = 0.45 } else { $t.BarrasUso.Opacity = 1 }
        $t.TituloUsoSesion.Text = (T 'Sesión actual') + (Get-TextoReinicio $uso.ReinicioSesion (T ' (5 horas)'))
        $t.TituloUsoSemana.Text = (T 'Semana') + (Get-TextoReinicio $uso.ReinicioSemana '')
        Set-BarraUso $t.BarraUsoSesion $t.TextoUsoSesion $uso.Sesion $color (T 'Uso, {0}: {1}' ($t.TituloUsoSesion.Text) ($cuenta.Nombre))
        Set-BarraUso $t.BarraUsoSemana $t.TextoUsoSemana $uso.Semana $color (T 'Uso, {0}: {1}' ($t.TituloUsoSemana.Text) ($cuenta.Nombre))
        $t.TextoFechaUso.Text = Get-TextoFechaUso $uso.Fecha $viejo $perdido
    }
    elseif ($perdido) { $t.TextoFechaUso.Text = (T 'El dato ya no está donde Claude lo guardaba.') }
    else { $t.TextoFechaUso.Text = (T 'El uso saldrá aquí después de abrir esta cuenta.') }

    # Mientras se pregunta, no hace falta mandarle a hacer nada con el dato antiguo.
    $preguntando = $uso -and $viejo -and @($script:Trabajos | Where-Object { $_.Orden -eq 'Get-UsoCuenta' -and $_.Para -eq $Id }).Count
    if ($script:Actualizando[$Id] -or $preguntando) { $t.TextoFechaUso.Text = (T 'Actualizando…') }

    # Botones
    $estado = Get-EstadoAbrir $Id
    if ($estado -eq 'abriendo') { $texto = (T 'Abriendo…') }
    elseif ($estado) { $texto = (T 'Listo') }
    elseif ($sinSesion) { $texto = (T 'Iniciar sesión') }
    else { $texto = (T 'Abrir') }
    Set-TextoBoton $t.TextoAbrir $t.SaleAbrir $texto
    Set-Brillo $t.BrilloAbrir ($estado -eq 'abriendo') $color
    $t.BotonAbrir.IsEnabled = -not $faltaClaude      # mientras abre no se apaga: Open-Cuenta no hace caso a más clics
    Set-ColorBoton $t.BotonAbrir $color ($estado -eq 'abriendo')
    $t.SombraAbrir.Background = New-Pincel $color
    $t.SombraAbrir.Effect.Color = $color
    $t.Color = $color
    if ($t.Estado -ne $estado) {
        $t.Estado = $estado
        Set-BordeTarjeta $Id $t.Raiz.IsMouseOver
        if ($estado -eq 'listo') { Start-Onda $t.OndaAbrir ([System.Windows.Media.Colors]::White) }
    }
    $t.CampoNombre.SelectionBrush = New-Pincel $color

    # En la cuenta normal no hace falta, pero guarda el hueco para que los botones queden a la misma altura.
    if (-not $enApp -or -not $script:HayEnlace) { $t.BotonEnlace.Visibility = 'Collapsed' }
    elseif ($cuenta.EsNormal) { $t.BotonEnlace.Visibility = 'Hidden' }
    else { $t.BotonEnlace.Visibility = 'Visible' }

    # Lo que oye quien usa lector de pantalla: el botón y de qué cuenta es
    Set-NombreAccesible $t.BotonAbrir (T '{0}: {1}' ($t.TextoAbrir.Text) ($cuenta.Nombre))
    Set-NombreAccesible $t.BotonReinicio (T '¿Cuándo se reinicia?: {0}' ($cuenta.Nombre))
    Set-NombreAccesible $t.BotonEnlace (T '¿Problemas para entrar?: {0}' ($cuenta.Nombre))
    Set-NombreAccesible $t.BotonNombre (T 'Cambiar nombre: {0}' ($cuenta.Nombre))
    Set-NombreAccesible $t.BotonColor (T 'Cambiar color: {0}' ($cuenta.Nombre))
    Set-NombreAccesible $t.BotonCarpeta (T 'Cambiar carpeta de trabajo: {0}' ($cuenta.Nombre))
    Set-NombreAccesible $t.BotonMas (T 'Más opciones: {0}' ($cuenta.Nombre))
    Set-NombreAccesible $t.TextoCarpeta $carpeta
}

# El uso que enseña la tarjeta: el dato más reciente entre el que apunta la app y el de Claude Code,
# siempre que sean de la misma cuenta. La hora de reinicio solo la da Claude Code.
# Si el uso ha dejado de estar donde Claude lo guardaba. Con un dato reciente, venga de donde venga, no importa.
function Test-UsoPerdido([string]$Id) {
    $ficha = $script:Fichas[$Id]
    $ilegible = $script:UsoIlegible[$Id]
    # Que Claude Code conteste sin el uso puede ser pasajero, por ejemplo sin conexión: se espera media hora.
    if (-not ($ficha -and $ficha.UsoPerdido) -and -not ($ilegible -and $ilegible -lt (Get-Date).AddMinutes(-30))) { return $false }
    $uso = Get-UsoTarjeta $Id
    -not $uso -or $uso.Fecha -lt (Get-Date).AddMinutes(-60)
}

# El aviso de arriba, uno para todas las cuentas a las que les pase.
function Update-AvisoUso {
    $nombres = @(if (Test-EnApp) { $script:Cuentas | Where-Object { Test-UsoPerdido $_.Id } | ForEach-Object { T '«{0}»' $_.Nombre } }) -join ', '
    if (-not $nombres) { Hide-Mensaje 'uso'; return }
    $texto = (T 'Afecta a {0}. Puede ser que Claude se haya actualizado y lo guarde en otro sitio. Abrir tus cuentas sigue funcionando igual. Si no vuelve, mira si hay una versión nueva de More Claudes.' $nombres)
    if ($script:AvisosCerrados['uso'] -or ($script:Mensajes['uso'] -and $script:Mensajes['uso'].TextoMensaje.Text -eq $texto)) { return }
    Show-Mensaje 'uso' $texto -Titulo (T 'El uso ya no está donde Claude lo guardaba')
}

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
        if ($limite.Cual -eq 'Sesion') { $texto = (T 'Se ha reiniciado su límite de 5 horas.') } else { $texto = (T 'Se ha reiniciado su límite de la semana.') }
        Show-Notificacion (T '«{0}» vuelve a tener uso' ($cuenta.Nombre)) $texto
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

# «, se reinicia hoy, 23:50», o el otro texto si no se sabe.
function Get-TextoReinicio($Cuando, [string]$SiNo) {
    if (-not $Cuando) { return $SiNo }
    $dias = ($Cuando.Date - (Get-Date).Date).Days
    if ($dias -eq 0) { $dia = (T 'hoy') }
    elseif ($dias -eq 1) { $dia = (T 'mañana') }
    else { $dia = T 'el {0}' $Cuando.ToString('dddd d', [cultureinfo](T 'es-ES')) }
    (T ', se reinicia {0}, {1}' $dia ($Cuando.ToString('HH:mm')))
}

# Una de las dos barras de uso. Sin porcentaje queda vacía y con una raya.
function Set-BarraUso($Barra, $Texto, $Porcentaje, $Color, [string]$Nombre) {
    $casiLleno = $null -ne $Porcentaje -and $Porcentaje -ge 90
    $antes = $Barra.Value      # si aún se está moviendo, sigue desde donde vaya
    if ($null -eq $Porcentaje) { $Barra.Value = 0; $Texto.Text = '–'; $leido = (T 'sin datos recientes') }
    else {
        $Barra.Value = $Porcentaje
        $leido = (T '{0} %' $Porcentaje)
        # El número va atado a la barra: sube con ella.
        $propiedad = [System.Windows.Controls.TextBlock]::TextProperty
        if (-not [System.Windows.Data.BindingOperations]::IsDataBound($Texto, $propiedad)) {
            $atado = New-Object System.Windows.Data.Binding 'Value'
            $atado.Source = $Barra
            $atado.StringFormat = (T '{0} %').Replace('{0}', '{0:0}')
            [void]$Texto.SetBinding($propiedad, $atado)
        }
    }
    # La barra se llena hasta su sitio, pero solo si ha cambiado: esto se llama muchas veces.
    if ($Barra.Tag -ne [int]$Porcentaje) {
        $Barra.Tag = [int]$Porcentaje
        if (Test-Animar) { $Barra.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, (New-Animacion $antes ([int]$Porcentaje) 800)) }
    }
    $Barra.Foreground = New-Pincel $Color
    if ($casiLleno) { $Texto.Foreground = $ui.Ventana.FindResource('Fallo') } else { $Texto.Foreground = $ui.Ventana.FindResource('Texto') }
    Set-NombreAccesible $Barra "$Nombre, $leido"
}

# De cuándo es el dato. Si es viejo, cómo ponerlo al día; si Claude ya no lo guarda ahí, que es el último.
function Get-TextoFechaUso([datetime]$Fecha, [bool]$Viejo, [bool]$Perdido) {
    $minutos = [math]::Floor(((Get-Date) - $Fecha).TotalMinutes)
    if ($minutos -lt 1) { return (T 'Actualizado ahora mismo') }
    if (-not $Viejo) { return (T 'Actualizado hace {0} min' $minutos) }
    $dias = ((Get-Date).Date - $Fecha.Date).Days
    if ($dias -eq 0) { $dia = (T 'hoy') } elseif ($dias -eq 1) { $dia = (T 'ayer') } else { $dia = $Fecha.ToString((T 'dd/MM'), [cultureinfo](T 'es-ES')) }
    if ($Perdido) { return (T 'El dato ya no está donde Claude lo guardaba. Este es el último: {0}, {1}.' $dia ($Fecha.ToString('HH:mm'))) }
    # La app no lo apunta por usar la cuenta: lo hace al arrancar y con ese clic derecho.
    (T 'Dato antiguo: {0}, {1}. Para ponerlo al día, abre la cuenta y haz clic derecho en su icono de Claude, junto al reloj.' $dia ($Fecha.ToString('HH:mm')))
}

function Get-Visibilidad($Mostrar) { if ($Mostrar) { 'Visible' } else { 'Collapsed' } }

function Set-NombreAccesible($Pieza, [string]$Texto) {
    [System.Windows.Automation.AutomationProperties]::SetName($Pieza, $Texto)
}

# El día de hoy, arriba: «Miércoles 30», y el mes en pequeño.
function Update-Hoy {
    $cultura = [cultureinfo](T 'es-ES')
    $hoy = Get-Date
    $ui.DiaHoy.Text = $cultura.TextInfo.ToTitleCase($hoy.ToString('dddd d', $cultura))
    $ui.MesHoy.Text = ' ' + $hoy.ToString('MMMM', $cultura)
}

# Pinta lo que no es de una sola cuenta: el día, el selector, el botón grande y el icono.
function Update-Ventana {
    Update-Hoy
    $cuantas = $script:Cuentas.Count
    $enApp = Test-EnApp
    $ui.GrupoModo.Visibility = Get-Visibilidad ($cuantas -and $script:HayEscritorio)
    $script:PintandoModo = $true     # para no tomarlo por un cambio del usuario
    $ui.ModoApp.IsChecked = $enApp
    $ui.ModoTerminal.IsChecked = -not $enApp
    $ui.IdiomaEN.IsChecked = $env:MORECLAUDES_IDIOMA -eq 'en'
    $ui.IdiomaES.IsChecked = $env:MORECLAUDES_IDIOMA -ne 'en'
    $script:PintandoModo = $false
    Update-Pastillas

    $ui.BotonActualizar.Visibility = Get-Visibilidad $enApp      # en la terminal no se enseña el uso
    if ($script:Actualizando.Count) { $texto = (T 'Actualizando…') } else { $texto = (T 'Actualizar usos') }
    Set-TextoBoton $ui.TextoActualizar $ui.SaleActualizar $texto
    Set-Giro ([bool]$script:Actualizando.Count)
    Set-NombreAccesible $ui.BotonActualizar $ui.TextoActualizar.Text

    $estado = ''
    if ($script:Ocupado['todas'] -or $script:VanTodas) { $estado = 'abriendo'; $texto = (T 'Abriendo…') }
    elseif ($script:Listo['todas'] -or $script:Listo['conjunto']) { $estado = 'listo'; $texto = (T 'Listo') }
    elseif ($cuantas -gt 2) { $texto = (T 'Abrir todas') }
    else { $texto = (T 'Abrir las dos') }
    # Mientras cambia el texto, el botón no cambia de ancho.
    if (-not $estado) { $ui.CajaAbrirTodas.MinWidth = 0 }
    elseif (-not $ui.CajaAbrirTodas.MinWidth) { $ui.CajaAbrirTodas.MinWidth = $ui.CajaAbrirTodas.ActualWidth }
    Set-TextoBoton $ui.TextoAbrirTodas $ui.SaleAbrirTodas $texto
    $claro = $ui.Ventana.FindResource('Destacado').Color
    Set-Brillo $ui.BrilloAbrirTodas ($estado -eq 'abriendo') $claro
    Set-ColorBoton $ui.BotonAbrirTodas $claro ($estado -eq 'abriendo')
    Set-NombreAccesible $ui.BotonAbrirTodas $ui.TextoAbrirTodas.Text
    $ui.BotonAbrirTodas.Visibility = Get-Visibilidad ($cuantas -ge 2)
    $ui.BotonAbrirTodas.IsEnabled = $enApp -or $script:HayClaude -ne $false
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
    if ($script:Ocupado[$Clave]) { return }
    if ($script:Relojes[$Clave]) { $script:Relojes[$Clave].Stop() }
    $script:Listo.Remove($Clave)
    $script:Ocupado[$Clave] = Get-Date
    Hide-Mensaje $Clave
    Update-Todo
    Start-Trabajo $Orden -Con $Con -Modulo $Modulo -Para @{ Clave = $Clave; Id = $Id } -Bien {
        param($resultado, $para)
        if ($para.Clave -like 'reinicio:*') { $script:Ocupado.Remove($para.Clave); Update-Todo; return }
        # Hay cuentas que abren al instante: se deja ver «Abriendo…» un momento, para que no sea un parpadeo.
        $falta = 1100 - ((Get-Date) - $script:Ocupado[$para.Clave]).TotalMilliseconds
        Start-Despues $para.Clave ([math]::Max(0, $falta)) {
            $script:Ocupado.Remove($this.Tag)
            $script:Listo[$this.Tag] = $true
            # El botón grande acaba cuando ha acabado la última.
            if ($script:VanTodas -and -not @($script:Ocupado.Keys -like 'abrir:*').Count) {
                $script:VanTodas = $false
                $script:Listo['conjunto'] = $true
                Start-Despues 'conjunto' 2200 { $script:Listo.Remove('conjunto'); Update-Todo }
            }
            Update-Todo
            Start-Despues $this.Tag 2200 { $script:Listo.Remove($this.Tag); Update-Todo }
        }
    } -Mal {
        param($mensaje, $para)
        $script:Ocupado.Remove($para.Clave)
        $script:VanTodas = $false
        Update-Todo
        $cuenta = Get-CuentaDeLaLista $para.Id
        Show-Mensaje $para.Clave $mensaje -Titulo $cuenta.Nombre -Fallo
    }
}

# Hace algo pasado un tiempo. Cada clave tiene un solo reloj: el nuevo quita el anterior.
function Start-Despues([string]$Clave, [double]$Ms, [scriptblock]$Hacer) {
    if ($script:Relojes[$Clave]) { $script:Relojes[$Clave].Stop() }
    $reloj = New-Object System.Windows.Threading.DispatcherTimer
    $reloj.Interval = [timespan]::FromMilliseconds($Ms)
    $reloj.Tag = $Clave
    $reloj.Add_Tick({ $this.Stop() })
    $reloj.Add_Tick($Hacer)
    $script:Relojes[$Clave] = $reloj
    $reloj.Start()
}

function Update-Todo {
    foreach ($cuenta in $script:Cuentas) { Update-Tarjeta $cuenta.Id }
    Update-Ventana
    Update-AvisoUso
}

# En la terminal, «Abrir» e «Iniciar sesión» son lo mismo: si falta la sesión, el motor la inicia allí.
function Open-Cuenta([string]$Id) {
    if ((Get-EstadoAbrir $Id) -eq 'abriendo') { return }
    if (-not (Test-EnApp)) { Invoke-Boton "abrir:$Id" 'Start-Cuenta' @{ Id = $Id } $Id; return }
    if (Test-PrimeraVez $Id) { Show-CuadroPrimeraVez $Id @($Id) } else { Open-EnApp $Id }
}

function Open-Todas {
    if ($script:VanTodas) { return }
    if (-not (Test-EnApp)) { Invoke-Boton 'todas' 'Start-TodasLasCuentas'; return }
    $ids = @($script:Cuentas | ForEach-Object { $_.Id })
    $nueva = $ids | Where-Object { Test-PrimeraVez $_ } | Select-Object -First 1
    if ($nueva) { Show-CuadroPrimeraVez $nueva $ids } else { Open-VariasEnApp $ids }
}

function Open-VariasEnApp([string[]]$Ids) {
    if ($Ids.Count -gt 1) { $script:VanTodas = $true }
    foreach ($id in $Ids) { Open-EnApp $id }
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
    Start-Cambio -Salvo $ui.CajaModo {
        Hide-Mensaje 'modo'
        Hide-Mensaje 'usos'
        Update-Todo
    }
    Request-Repaso
    Start-Trabajo 'Set-Modo' -Con @{ Modo = $Modo } -EnFila -Mal {
        param($mensaje)
        Show-Mensaje 'modo' $mensaje -Fallo
    }
}

# Cambia el idioma de todo y lo recuerda para la próxima vez.
function Set-IdiomaVentana([string]$Idioma) {
    if ($env:MORECLAUDES_IDIOMA -eq $Idioma) { return }
    $env:MORECLAUDES_IDIOMA = $Idioma
    Start-Cambio -Ola -Salvo $ui.CajaIdioma {
        # Los avisos que sigan haciendo falta vuelven solos, ya en el otro idioma.
        foreach ($clave in @($script:Mensajes.Keys)) { Hide-Mensaje $clave }
        Set-Textos $script:TextosFijos
        Initialize-Paleta
        Show-Cuentas $script:Cuentas
        Update-GitHub
    }
    Start-Trabajo 'Set-Idioma' -Con @{ Idioma = $Idioma } -EnFila -Mal {
        param($mensaje)
        Show-Mensaje 'idioma' $mensaje -Fallo
    }
    Read-Cuentas
}

# Guarda un cambio de la cuenta. Se pinta ya; si no se puede guardar, vuelve a como estaba.
function Save-Cambio([string]$Id, [string]$Dato, [string]$Valor) {
    $cuenta = Get-CuentaDeLaLista $Id
    $anterior = $cuenta.$Dato
    if ($anterior -ceq $Valor) { return }
    $cuenta.$Dato = $Valor
    Start-Cambio { Hide-Mensaje "cambio:$Id"; Update-Todo }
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
    $elegida = Select-Carpeta (T 'Carpeta de trabajo de {0}' ($cuenta.Nombre)) $cuenta.CarpetaTrabajo
    if ($elegida) { Save-Cambio $Id 'CarpetaTrabajo' $elegida }
}

# Abre los colores debajo de un botón, con el de ahora marcado. -AlElegir recibe (color, para).
function Show-Paleta([string]$Color, $Boton, [scriptblock]$AlElegir, $Para) {
    $script:EnPaleta = @{ Boton = $Boton; AlElegir = $AlElegir; Para = $Para }
    $primera = $ui.Colores.Children[0]
    foreach ($muestra in $ui.Colores.Children) {
        $elegida = $muestra.Tag -eq $Color
        if ($elegida) { $muestra.Content.Visibility = 'Visible'; $primera = $muestra } else { $muestra.Content.Visibility = 'Hidden' }
    }
    $ui.Paleta.PlacementTarget = $Boton
    # Con el botón pegado a la derecha se abre hacia la izquierda, para no salirse. 218: lo que mide la paleta.
    $x = $Boton.TranslatePoint((New-Object System.Windows.Point 0, 0), $ui.Lienzo).X
    if ($x + 218 -gt $ui.Lienzo.ActualWidth) { $ui.Paleta.HorizontalOffset = $Boton.ActualWidth + 12 - 218 } else { $ui.Paleta.HorizontalOffset = -22 }
    $ui.Paleta.IsOpen = $true
    Set-Foco $primera
}

function Edit-Color([string]$Id) {
    Show-Paleta (Get-CuentaDeLaLista $Id).Color $script:Tarjetas[$Id].BotonColor -Para $Id -AlElegir {
        param($color, $id)
        Save-Cambio $id 'Color' $color
    }
}

# Las muestras de color se crean al arrancar y al cambiar de idioma, por sus nombres.
function Initialize-Paleta {
    $ui.Colores.Children.Clear()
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
        $muestra.ToolTip = T $nombre
        $muestra.Tag = $script:Paleta[$nombre]
        Set-NombreAccesible $muestra (T $nombre)
        $muestra.Add_Click({
            $ui.Paleta.IsOpen = $false
            & $script:EnPaleta.AlElegir $this.Tag $script:EnPaleta.Para
        })
        [void]$ui.Colores.Children.Add($muestra)
    }
}

function Initialize-CierrePaleta {
    $ui.Colores.Add_PreviewKeyDown({ if ($_.Key -eq 'Escape') { $_.Handled = $true; $ui.Paleta.IsOpen = $false } })
    $ui.Paleta.Add_Closed({
        # Avisa con un poco de retraso: si ya se está cambiando un nombre, no se le quita el cursor.
        if ([System.Windows.Input.Keyboard]::FocusedElement -is [System.Windows.Controls.TextBox]) { return }
        [void]$script:EnPaleta.Boton.Focus()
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
    if (Test-Animar) { $ui.Velo.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-Animacion 0 1 200)) }
    if ($ConCampo) { Set-Foco $ui.CuadroCampo }
    elseif ($Directo) { Set-Foco $ui.CuadroAceptar }
    else { Set-Foco $ui.CuadroCancelar }
}

function Hide-Cuadro {
    if (-not $script:Cuadro) { return }
    $antes = $script:Cuadro.FocoAnterior
    $script:Cuadro = $null
    Start-Cambio { $ui.Velo.Visibility = 'Collapsed' }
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
    param([string]$Orden, [hashtable]$Con, [string]$Modulo = 'Motor', [switch]$RecargarCuentas, [scriptblock]$Luego)     # -Luego recibe el resultado
    $script:Cuadro.Ocupado = $true
    Show-FalloCuadro ''
    Update-Cuadro
    Start-Trabajo $Orden -Con $Con -Modulo $Modulo -EnFila -Para @{ Cuadro = $script:Cuadro; Recargar = [bool]$RecargarCuentas; Luego = $Luego } -Bien {
        param($resultado, $para)
        if ($para.Luego) { & $para.Luego $resultado }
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
    Show-Cuadro -Titulo (T 'Añadir cuenta') -Texto (T 'Ponle un nombre para distinguirla. Luego inicias sesión con ella.') `
        -Boton (T 'Añadir') -ConCampo -Pista (T 'Por ejemplo, Trabajo') -MaximoLetras 80 -AlAceptar {
            param($nombre)
            Invoke-Cuadro 'Add-Cuenta' @{ Nombre = $nombre } -RecargarCuentas
        }
}

function Show-CuadroQuitar([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    Show-Cuadro -Titulo (T '¿Quitar «{0}»?' ($cuenta.Nombre)) `
        -Texto (T 'Solo desaparece de esta lista. Sus datos no se borran: siguen guardados en este PC.') `
        -Boton (T 'Quitar') -Para $Id -AlAceptar {
            param($nada, $id)
            Invoke-Cuadro 'Remove-Cuenta' @{ Id = $id } -RecargarCuentas
        }
}

# Sale antes de abrir por primera vez otra cuenta en la app. Windows manda a la ventana normal la
# respuesta de Google y el enlace del correo, así que hay que entrar con el código. Si el enlace se
# abre en este PC, es la ventana normal la que enseña ese código.
function Show-CuadroPrimeraVez([string]$Id, [string[]]$Abrir) {
    $cuenta = Get-CuentaDeLaLista $Id
    $pasos = (T 'Se abrirá otra ventana de Claude. Entra en ella así:'),
        (T "1. Pulsa «Comenzar».`n2. Escribe el correo de esa cuenta. No uses el botón de Google.`n3. Abre el correo que te llegue y pulsa el enlace. Saldrá un código.`n4. En la ventana nueva, pulsa «Ingresa el código de verificación» y escríbelo."),
        (T 'Si abres el enlace en este PC, el código sale en tu Claude de siempre. Ahí pulsa «Copiar código», no «Inicia sesión aquí en su lugar».')
    Show-Cuadro -Titulo (T 'Entrar en «{0}»' ($cuenta.Nombre)) -Texto ($pasos -join "`n`n") -Boton (T 'Abrir') -Directo -Para $Abrir -AlAceptar {
        param($nada, $ids)
        Hide-Cuadro
        Open-VariasEnApp $ids
    }
}

# La hora de reinicio solo la da Claude Code, y su inicio de sesión va aparte del de la app.
function Show-CuadroReinicio([string]$Id) {
    $cuenta = Get-CuentaDeLaLista $Id
    $pasos = (T 'Para saber a qué hora se reinicia tu uso, esta cuenta tiene que entrar también en la terminal. Es una sola vez y mirarlo no gasta uso.'),
        (T "1. Se abrirá una terminal y, desde ella, una ventana privada del navegador.`n2. Entra con la misma cuenta que usas en la app.`n3. Cuando termine, cierra la terminal y vuelve aquí. La hora saldrá en un minuto o dos.")
    Show-Cuadro -Titulo (T '¿Cuándo se reinicia «{0}»?' ($cuenta.Nombre)) -Texto ($pasos -join "`n`n") -Boton (T 'Iniciar sesión') -Directo -Para $Id -AlAceptar {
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
    Show-Cuadro -Titulo (T 'Entrar en «{0}»' ($cuenta.Nombre)) `
        -Texto (T "Lo más fácil es entrar con el correo: pulsa el enlace que te llegue, copia el código que salga y escríbelo en la ventana de esta cuenta.`n`n¿Has entrado con Google y la ventana se ha quedado esperando? Copia en el navegador el enlace que abre Claude y pégalo aquí.") `
        -Boton (T 'Iniciar sesión') -ConCampo -Pista 'claude://…' -Valor $copiado -Para $cuenta.CarpetaEscritorio -AlAceptar {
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
    Read-GitHub

    # Lo que queda solo hace falta en la terminal.
    if (Test-EnApp) { Hide-Mensaje 'claude'; Hide-Mensaje 'instalar'; return }

    Start-Trabajo 'Find-Claude' -Segundos 45 -Bien {
        param($resultado)
        $script:HayClaude = [bool]$resultado[0]
        if ($script:HayClaude -or (Test-EnApp)) { Hide-Mensaje 'claude' }
        elseif (-not $script:Mensajes['claude']) {
            Show-Mensaje 'claude' (T 'Falta Claude Code, el programa con el que se abren las cuentas.') -Fijo -Boton (T 'Instalar') -AlPulsar { Install-Claude }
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
# Con -Ya se pregunta sin esperar, salvo que ya haya una pregunta en marcha.
function Read-UsoTerminal([string]$Id, [switch]$Ya) {
    if (@($script:Trabajos | Where-Object { $_.Orden -eq 'Get-UsoCuenta' -and $_.Para -eq $Id }).Count) { return }
    $ahora = Get-Date
    $antes = $script:PedidoUso[$Id]
    if ($Ya) { $antes = $null }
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
    Start-Trabajo 'Get-UsoCuenta' -Con @{ Id = $Id } -Para $Id -Segundos 120 -Bien {
        param($resultado, $id)
        $uso = $resultado | Select-Object -First 1
        if ($uso -and $uso.Ilegible) {
            if (-not $script:UsoIlegible[$id]) { $script:UsoIlegible[$id] = Get-Date }
            $script:FaltaTerminal[$id] = $false      # sí ha iniciado sesión
            Complete-Actualizar $id $false
            Update-Todo
            return
        }
        $script:UsoIlegible.Remove($id)
        if ($uso) {
            Show-Reinicios
            $script:UsosTerminal[$id] = $uso
            Add-PorReiniciar $id $uso
        }
        $script:FaltaTerminal[$id] = -not $uso -and -not $script:UsosTerminal[$id]
        Complete-Actualizar $id ([bool]$uso)
        Update-Todo
    } -Mal {
        param($mensaje, $id)
        Complete-Actualizar $id $false
        Update-Todo
    }
}

# El botón «Actualizar usos»: pregunta ahora mismo el uso de todas las cuentas. De paso, también mira GitHub.
function Update-Usos {
    Read-GitHub -Ya
    if (-not (Test-EnApp) -or $script:Actualizando.Count -or -not $script:Cuentas.Count) { return }
    Hide-Mensaje 'usos'
    $script:AvisosCerrados.Remove('uso')
    $script:SinActualizar = @()
    foreach ($cuenta in $script:Cuentas) { $script:Actualizando[$cuenta.Id] = $true }
    foreach ($cuenta in $script:Cuentas) { Read-UsoTerminal $cuenta.Id -Ya }
    Read-Fichas
    Update-Todo
}

# Apunta que una cuenta ya ha contestado. Con la última, dice cuáles no se han podido actualizar.
function Complete-Actualizar([string]$Id, [bool]$Bien) {
    if (-not $script:Actualizando[$Id]) { return }
    $script:Actualizando.Remove($Id)
    $cuenta = Get-CuentaDeLaLista $Id
    if (-not $Bien -and $cuenta -and -not (Test-UsoPerdido $Id)) { $script:SinActualizar += T '«{0}»' $cuenta.Nombre }
    if ($script:Actualizando.Count -or -not $script:SinActualizar.Count) { return }
    $texto = (T 'Esa cuenta tiene que haber entrado una vez en la terminal. Si ya lo hizo, prueba otra vez en un rato. También puedes hacer clic derecho en su icono de Claude, junto al reloj de Windows.')
    # Si alguna ha contestado sin el uso, lo de entrar en la terminal no lo arregla.
    if ($script:UsoIlegible.Count) { $texto = (T 'Claude ha contestado, pero sin decir el uso. Puede ser algo pasajero: prueba otra vez en un rato. Si sigue igual, puede que lo haya cambiado de sitio; mira si hay una versión nueva de More Claudes.') }
    Show-Mensaje 'usos' $texto -Titulo (T 'No se ha podido actualizar {0}' ($script:SinActualizar -join ', '))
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
        Show-Mensaje 'claude' (T 'El instalador está abierto en otra ventana. Cuando termine, vuelve a esta.') -Fijo -Boton (T 'Instalar') -AlPulsar { Install-Claude }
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
    Start-Trabajo 'Get-GitHub' -EnFila -Bien {
        param($resultado)
        $script:GitHub.Usuario = $resultado[0].Usuario
        if ($resultado[0].Color) { $script:ColorGitHub = $resultado[0].Color }
        Update-GitHub
    }
    Start-Trabajo 'Get-Cuentas' -EnFila -Bien {
        param($resultado)
        Hide-Mensaje 'cuentas'
        $ui.TextoVacio.Text = (T 'Todavía no hay ninguna cuenta. Añade la primera para empezar.')
        Show-Cuentas $resultado
        $script:CuentasLeidas = $true
        Request-Repaso
    } -Mal {
        param($mensaje)
        $ui.TextoVacio.Text = (T 'No se han podido leer las cuentas.')
        Update-Ventana
        $script:CuentasLeidas = $true
        Show-Mensaje 'cuentas' $mensaje -Fallo -Fijo -Boton (T 'Reintentar') -AlPulsar { Read-Cuentas }
    }
}


# ============ 10. GITHUB ============
# Las contribuciones del último año, debajo de las tarjetas. Salen del perfil público: solo hace falta el usuario.

$script:GitHub = @{ Usuario = ''; Dias = @(); Fallo = ''; Pedido = [datetime]::MinValue }
$script:ColorGitHub = $script:Paleta['Verde']

# Cambia de quién es la gráfica, con lo que devuelve Set-UsuarioGitHub. Sin nada, la quita.
function Set-GitHub($Datos) {
    $script:GitHub = @{ Usuario = [string]$Datos.Usuario; Dias = @($Datos.Dias | Where-Object { $_ }); Fallo = ''; Pedido = Get-Date }
    Update-GitHub
}

# Los cinco tonos de la gráfica, de un día sin nada a los de más.
function Get-TonosGitHub {
    ConvertTo-Color '#383838'
    # Con el verde salen los de GitHub, con los dos oscuros algo más claros para que se vean sobre la tarjeta.
    if ($script:ColorGitHub -eq $script:Paleta['Verde']) { '#17532F', '#0B7A37', '#26A641', '#39D353' | ForEach-Object { ConvertTo-Color $_ }; return }
    $tarjeta = $ui.Ventana.FindResource('Tarjeta').Color
    foreach ($cuanto in 0.32, 0.54, 0.77, 1) { Join-Color $tarjeta (ConvertTo-Color $script:ColorGitHub) $cuanto }
}

# «Martes 20 de octubre: 13 contribuciones», al pasar el ratón por un día.
function Get-TextoDiaGitHub($Dia, $Cultura) {
    $fecha = $Dia.Fecha.ToString((T 'dddd d \d\e MMMM'), $Cultura)
    $fecha = $fecha.Substring(0, 1).ToUpper() + $fecha.Substring(1)
    if (-not $Dia.Cuantas) { (T '{0}: sin contribuciones' $fecha) }
    elseif ($Dia.Cuantas -eq 1) { (T '{0}: 1 contribución' $fecha) }
    else { (T '{0}: {1} contribuciones' $fecha $Dia.Cuantas) }
}

# Pinta la gráfica con lo que se sabe ahora. Mientras no hay datos se ven los cuadros vacíos, para que nada salte al llegar.
function Update-GitHub {
    $g = $script:GitHub
    $ui.PanelGitHub.Visibility = Get-Visibilidad $g.Usuario
    $ui.BotonGitHub.Visibility = Get-Visibilidad (-not $g.Usuario)
    if (-not $g.Usuario) { return }

    $cultura = [cultureinfo](T 'es-ES')
    $hoy = (Get-Date).Date
    $tonos = @(Get-TonosGitHub)
    $pinceles = $tonos | ForEach-Object { New-Pincel $_ }
    # GitHub va con la hora universal: por la noche ya enseña el día de mañana.
    $dias = @($g.Dias | Where-Object { $_.Fecha -le $hoy })

    # Los últimos 7 días, en grande.
    $total = 0
    $ui.SemanaGitHub.Children.Clear()
    foreach ($atras in 6..0) {
        $fecha = $hoy.AddDays(-$atras)
        $dia = $dias | Select-Object -Last 7 | Where-Object { $_.Fecha -eq $fecha }
        $d = New-Pieza 'PlantillaDia'
        # Tres letras: el nombre corto de Windows en español es «ju».
        $nombre = if ($atras) { $fecha.ToString('dddd', $cultura).Substring(0, 3) + ' ' + $fecha.Day } else { (T 'hoy') }
        $d.NombreDia.Text = $cultura.TextInfo.ToTitleCase($nombre)
        $d.CajaDia.Background = $pinceles[[int]$dia.Nivel]
        if ($dia) {
            $total += $dia.Cuantas
            $d.CuantasDia.Text = $dia.Cuantas.ToString('N0', $cultura)
            $d.CajaDia.ToolTip = Get-TextoDiaGitHub $dia $cultura
            $oscuro = $ui.Ventana.FindResource('SobreDestacado')
            if (-not $dia.Cuantas) { $d.CuantasDia.Foreground = $ui.Ventana.FindResource('TextoTenue') }
            elseif ((Get-Contraste $tonos[$dia.Nivel] $oscuro.Color) -ge 4.5) { $d.CuantasDia.Foreground = $oscuro }
            else { $d.CuantasDia.Foreground = [System.Windows.Media.Brushes]::White }
        }
        [void]$ui.SemanaGitHub.Children.Add($d.Raiz)
    }

    $ui.UsuarioGitHub.Text = $g.Usuario
    $ui.TotalSemana.Text = ''
    $ui.TotalGitHub.Text = ''
    $ui.TextoGitHub.Text = ''
    if ($dias) {
        $ui.TotalSemana.Text = $total.ToString('N0', $cultura) + ' '
        $ui.TextoSemana.Text = (T 'en los últimos 7 días')
        $delAnio = ($dias | Measure-Object Cuantas -Sum).Sum
        $ui.TotalGitHub.Text = $delAnio.ToString('N0', $cultura) + ' '
        if ($delAnio -eq 1) { $ui.TextoGitHub.Text = (T 'contribución en el último año') } else { $ui.TextoGitHub.Text = (T 'contribuciones en el último año') }
    }
    elseif ($g.Fallo) { $ui.TextoSemana.Text = (T 'Sin datos de GitHub'); $ui.TextoGitHub.Text = $g.Fallo }
    else { $ui.TextoSemana.Text = (T 'Leyendo GitHub…') }

    # El año: un cuadro por día, de arriba abajo. Cada columna es una semana, de domingo a sábado.
    $estilo = $ui.Ventana.FindResource('DiaGitHub')
    $ui.DiasGitHub.Children.Clear()
    foreach ($dia in $(if ($dias) { $dias } else { @($null) * 371 })) {
        $cuadro = New-Object System.Windows.Shapes.Rectangle
        $cuadro.Style = $estilo
        $cuadro.Fill = $pinceles[[int]$dia.Nivel]
        if ($dia) { $cuadro.ToolTip = Get-TextoDiaGitHub $dia $cultura }
        [void]$ui.DiasGitHub.Children.Add($cuadro)
    }

    # El nombre de cada mes, encima de su primera semana. Si no le quedan tres semanas a la vista, no cabe.
    $semanas = [int][math]::Ceiling($ui.DiasGitHub.Children.Count / 7)
    $ui.MesesGitHub.Children.Clear()
    $ui.MesesGitHub.ColumnDefinitions.Clear()
    for ($s = 0; $s -lt $semanas; $s++) {
        $ui.MesesGitHub.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition))
        if (-not $dias -or $s + 2 -ge $semanas) { continue }
        $mes = $dias[$s * 7].Fecha
        if (($s -and $dias[($s - 1) * 7].Fecha.Month -eq $mes.Month) -or $dias[($s + 2) * 7].Fecha.Month -ne $mes.Month) { continue }
        $texto = New-Object System.Windows.Controls.TextBlock
        $texto.Text = $cultura.TextInfo.ToTitleCase($mes.ToString('MMM', $cultura).Replace('.', ''))
        $texto.FontSize = 12.5
        $texto.Foreground = $ui.Ventana.FindResource('TextoTenue')
        [System.Windows.Controls.Grid]::SetColumn($texto, $s)
        [System.Windows.Controls.Grid]::SetColumnSpan($texto, [math]::Min(4, $semanas - $s))
        [void]$ui.MesesGitHub.Children.Add($texto)
    }
    Set-FormaGitHub
    Set-LadoGitHub
}

# La semana y el año van lado a lado si caben; si no, el año debajo.
function Set-FormaGitHub {
    $ancho = $ui.PanelGitHub.ActualWidth
    $script:GitHubJuntos = $ancho -ge 1000
    $columnas = 2 - [int]$script:GitHubJuntos
    [System.Windows.Controls.Grid]::SetColumnSpan($ui.BloqueSemana, $columnas)
    [System.Windows.Controls.Grid]::SetColumnSpan($ui.BloqueAnio, $columnas)
    [System.Windows.Controls.Grid]::SetColumn($ui.BloqueAnio, [int]$script:GitHubJuntos)
    [System.Windows.Controls.Grid]::SetRow($ui.BloqueAnio, [int](-not $script:GitHubJuntos))
    if ($script:GitHubJuntos) { $ui.BloqueAnio.Margin = '32,0,0,0'; $ui.CabeceraAnio.MinHeight = 37 }
    else { $ui.BloqueAnio.Margin = '0,20,0,0'; $ui.CabeceraAnio.MinHeight = 0 }
    # El motivo de un fallo necesita ese sitio.
    $ui.UsuarioGitHub.Visibility = Get-Visibilidad ($ancho -ge 560 -and ($script:GitHub.Dias -or -not $script:GitHub.Fallo))
}

# El año entero cabe siempre: los cuadros crecen y encogen con la ventana.
function Set-LadoGitHub {
    $lado = $ui.MesesGitHub.ActualWidth / $ui.MesesGitHub.ColumnDefinitions.Count
    if (-not $lado) { return }
    $ui.DiasGitHub.ItemWidth = $lado
    $ui.DiasGitHub.ItemHeight = $lado
    $ui.DiasGitHub.Height = 7 * $lado + 1      # 1 de más: con el redondeo podría no caber el sábado
    $hueco = if ($lado -lt 10) { 0.5 } else { 1.5 }
    $ui.DiasGitHub.Resources['HuecoDia'] = [System.Windows.Thickness]::new($hueco)      # con New-Object, WPF no lo reconoce
    # Los 7 días, igual de altos que el año si van a su lado. 22: el nombre de cada día.
    $ui.SemanaGitHub.Height = 22 + $(if ($script:GitHubJuntos) { 7 * $lado } else { 60 })
}

# Mira GitHub cada cuarto de hora, o al minuto si ha fallado. Con -Ya, sin esperar.
function Read-GitHub([switch]$Ya) {
    $g = $script:GitHub
    if (-not $g.Usuario -or @($script:Trabajos | Where-Object { $_.Orden -eq 'Get-ContribucionesGitHub' }).Count) { return }
    $espera = if ($g.Fallo) { 1 } else { 15 }
    if (-not $Ya -and ((Get-Date) - $g.Pedido).TotalMinutes -lt $espera) { return }
    $g.Pedido = Get-Date
    Start-Trabajo 'Get-ContribucionesGitHub' -Con @{ Usuario = $g.Usuario } -Para $g.Usuario -Segundos 30 -Bien {
        param($resultado, $usuario)
        if ($usuario -ne $script:GitHub.Usuario) { return }      # mientras tanto se ha cambiado o quitado
        $primera = -not $script:GitHub.Dias
        $script:GitHub.Dias = $resultado
        $script:GitHub.Fallo = ''
        Update-GitHub
        if ($primera -and (Test-Animar)) {
            foreach ($pieza in $ui.SemanaGitHub, $ui.DiasGitHub) { $pieza.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-Animacion 0.3 1 500)) }
        }
    } -Mal {
        param($mensaje, $usuario)
        if ($usuario -ne $script:GitHub.Usuario) { return }
        $script:GitHub.Fallo = $mensaje      # si ya había gráfica, se queda la última
        Update-GitHub
    }
}

function Show-CuadroGitHub {
    Show-Cuadro -Titulo (T 'Tu usuario de GitHub') -Texto (T 'Escribe tu usuario y aquí saldrán tus contribuciones del último año. Se leen de tu perfil público, sin contraseña.') `
        -Boton (T 'Conectar') -ConCampo -Valor $script:GitHub.Usuario -MaximoLetras 100 -AlAceptar {
            param($usuario)
            Invoke-Cuadro 'Set-UsuarioGitHub' @{ Usuario = $usuario } -Luego {
                param($resultado)
                Set-GitHub $resultado[0]
                $ui.Ventana.UpdateLayout()
                $ui.PanelGitHub.BringIntoView()
            }
        }
}

function Edit-ColorGitHub {
    Show-Paleta $script:ColorGitHub $ui.BotonMasGitHub {
        param($color)
        if ($color -eq $script:ColorGitHub) { return }
        $script:ColorGitHub = $color
        Start-Cambio { Hide-Mensaje 'github'; Update-GitHub }
        Start-Trabajo 'Set-ColorGitHub' -Con @{ Color = $color } -EnFila -Mal {
            param($mensaje)
            Show-Mensaje 'github' $mensaje -Fallo
        }
    }
}

function Remove-GitHub {
    Start-Cambio { Set-GitHub }
    [void]$ui.BotonGitHub.Focus()
    Start-Trabajo 'Set-UsuarioGitHub' -Con @{ Usuario = '' } -EnFila -Mal {
        param($mensaje)
        Show-Mensaje 'github' $mensaje -Fallo
    }
}


# ============ 11. ARRANQUE ============

# La ventana tal como se ve, en una imagen.
function New-Foto([double]$escala) {
    $foto = New-Object System.Windows.Media.Imaging.RenderTargetBitmap `
        ([int][math]::Ceiling($ui.Lienzo.ActualWidth * $escala)), ([int][math]::Ceiling($ui.Lienzo.ActualHeight * $escala)), `
        (96 * $escala), (96 * $escala), ([System.Windows.Media.PixelFormats]::Pbgra32)
    $foto.Render($ui.Lienzo)
    $foto
}

# Dibuja la ventana en un PNG, a más tamaño del real para que se vea nítida.
function Save-Captura([string]$Ruta) {
    $ui.Ventana.UpdateLayout()
    $foto = New-Foto 1.5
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
    $relojFichas.Add_Tick({ Update-Hoy; Show-Reinicios; Read-Fichas; Read-GitHub })
    if (-not $Captura) { $relojFichas.Start() }
    $script:Hilos = New-Hilos 6
    $script:HiloEnFila = New-Hilos 1
    if (-not (Test-Path -LiteralPath $script:Modulos.Motor)) { throw (T 'Falta el archivo app\Motor.psm1. Copia otra vez la carpeta entera.') }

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

    $script:TextosFijos = @(Get-Textos $ventana.Content)
    Set-Textos $script:TextosFijos
    Initialize-Paleta
    Initialize-CierrePaleta
    $ui.BotonAbrirTodas.Add_PreviewMouseLeftButtonDown({
        if (-not $script:VanTodas -and -not $script:Ocupado['todas']) { Start-Onda $ui.OndaAbrirTodas $ui.Ventana.FindResource('SobreDestacado').Color $_.GetPosition($ui.OndaAbrirTodas) }
    })
    $ui.BotonAbrirTodas.Add_Click({ Open-Todas })
    $ui.BotonAnadir.Add_Click({ Show-CuadroAnadir })
    $ui.BotonActualizar.Add_Click({ Update-Usos })
    $ui.BotonGitHub.Add_Click({ Show-CuadroGitHub })
    $ui.BotonMasGitHub.Add_Click({ Open-Menu $this })
    $ui.OpcionColorGitHub.Add_Click({ Edit-ColorGitHub })
    $ui.OpcionUsuarioGitHub.Add_Click({ Show-CuadroGitHub })
    $ui.OpcionQuitarGitHub.Add_Click({ Remove-GitHub })
    $ui.PanelGitHub.Add_SizeChanged({ if ($_.WidthChanged) { Set-FormaGitHub } })
    $ui.MesesGitHub.Add_SizeChanged({ Set-LadoGitHub })
    $ui.IdiomaEN.Add_Checked({ if (-not $script:PintandoModo) { Set-IdiomaVentana 'en' } })
    $ui.IdiomaES.Add_Checked({ if (-not $script:PintandoModo) { Set-IdiomaVentana 'es' } })
    $ui.ModoApp.Add_Checked({ if (-not $script:PintandoModo) { Set-ModoVentana 'app' } })
    $ui.ModoTerminal.Add_Checked({ if (-not $script:PintandoModo) { Set-ModoVentana 'terminal' } })
    foreach ($opcion in $ui.IdiomaEN, $ui.IdiomaES, $ui.ModoApp, $ui.ModoTerminal) { $opcion.Add_SizeChanged({ Update-Pastillas }) }
    $ui.CuadroAceptar.Add_Click({ Submit-Cuadro })
    $ui.CuadroCancelar.Add_Click({ Hide-Cuadro })
    $ui.CuadroCampo.Add_TextChanged({ Update-Cuadro })
    $ui.Cuadro.Add_IsVisibleChanged({ if ($ui.Cuadro.IsVisible) { Start-Entrada $ui.Cuadro 0 10 } })
    $ui.Cuadro.Add_PreviewKeyDown({
        if ($_.Key -eq 'Escape') { $_.Handled = $true; Hide-Cuadro }
        elseif ($_.Key -eq 'Return' -and $ui.CuadroCampo.IsKeyboardFocused) { $_.Handled = $true; Submit-Cuadro }
    })
    $ventana.Add_PreviewKeyDown({ if ($_.Key -eq 'F5') { $_.Handled = $true; Request-Repaso; Update-Usos } })
    $ui.Zona.Add_SizeChanged({
        Set-Columnas
        # En una ventana estrecha no cabe todo.
        $ancha = $ui.Zona.ActualWidth -ge 560
        $ui.CajaActualizar.Visibility = Get-Visibilidad $ancha
        $ui.TextoAbrirEn.Visibility = Get-Visibilidad $ancha
        $ui.TextoConectar.Visibility = Get-Visibilidad $ancha
        # Con menos, el día se montaría encima del selector: se queda él solo en la primera fila.
        [System.Windows.Controls.Grid]::SetRow($ui.SelectorModo, [int]($ui.Zona.ActualWidth -lt 820))
    })
    $ventana.Add_Activated({ Request-Repaso })
    $ventana.Add_SourceInitialized({
        if ('MoreClaudes.Windows' -as [type]) {
            $c = $ui.Ventana.FindResource('Fondo').Color
            $manejador = (New-Object System.Windows.Interop.WindowInteropHelper $ui.Ventana).Handle
            [MoreClaudes.Windows]::PintarBarra($manejador, ($c.R + 256 * $c.G + 65536 * $c.B))
            # No va el .cmd: la barra de tareas solo acepta programas.
            $orden = '"{0}" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "{1}" -Lanzar' -f (Join-Path $PSHOME 'powershell.exe'), $PSCommandPath
            [MoreClaudes.Windows]::Fijable($manejador, $orden, "$PSScriptRoot\icono.ico,0", 'More Claudes', 'MoreClaudes')
        }
    })
    $ventana.Add_Closing({
        if ('MoreClaudes.Windows' -as [type]) {
            [MoreClaudes.Windows]::Fijable((New-Object System.Windows.Interop.WindowInteropHelper $ui.Ventana).Handle, '', '', '', '')
        }
    })
    # La ventana crece con lo que tiene dentro, sin pasar del alto de la pantalla. Si se sale por abajo, sube.
    # Cuando el tamaño lo pone el usuario ya no hace falta tope: maximizada, dejaría una franja negra abajo.
    $ui.Lienzo.MaxHeight = [System.Windows.SystemParameters]::WorkArea.Height - 40     # 40: la barra de título
    $ventana.Add_SizeChanged({
        $pantalla = [System.Windows.SystemParameters]::WorkArea
        $v = $ui.Ventana
        if ($v.SizeToContent -ne 'Height') { $ui.Lienzo.MaxHeight = [double]::PositiveInfinity }
        elseif ($v.IsLoaded -and $v.Top + $v.ActualHeight -gt $pantalla.Bottom) {
            $v.Top = [math]::Max($pantalla.Top, $pantalla.Bottom - $v.ActualHeight)
        }
    })
    # Si algo falla por sorpresa, se cuenta en la ventana en vez de cerrarla.
    $ventana.Dispatcher.Add_UnhandledException({
        $_.Handled = $true
        Show-Mensaje 'ventana' $_.Exception.Message -Titulo (T 'Algo ha fallado en la ventana') -Fallo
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
    while (@($script:Trabajos | Where-Object { $script:DelRepaso -notcontains $_.Orden -and $_.Orden -notin 'Get-UsoCuenta', 'Get-ContribucionesGitHub' -and -not $_.Espera.IsCompleted }).Count -and (Get-Date) -lt $limite) {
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
        [void][System.Windows.MessageBox]::Show("$(T 'No se ha podido abrir More Claudes.')`n`n$(Get-TextoError $_)", 'More Claudes', 'OK', 'Error')
    }
}
# Termina sin esperar a las comprobaciones que hayan quedado a medias.
[Environment]::Exit(0)
