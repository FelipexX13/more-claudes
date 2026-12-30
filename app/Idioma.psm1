<#
  Idioma.psm1: los textos de More Claudes en inglés.

  En el resto del código los textos se escriben en español y pasan por T:
      T 'Hola, {0}' $nombre
  Si el idioma elegido es el inglés, T busca aquí ese mismo texto; si no está, sale en español.
  Al añadir o cambiar un texto, ponlo también aquí. Las pruebas avisan de los que falten.

  El idioma va en la variable MORECLAUDES_IDIOMA, que ven todos los hilos y las terminales.
  Guarda este archivo en UTF-8 con BOM. No uses comillas curvas: PowerShell las toma por las suyas.
#>

$script:Ingles = @{
    'No se puede leer «{0}». {1}' = 'Can''t read "{0}". {1}'
    'El archivo de cuentas está mal escrito: quizá le falte una coma o unas comillas, o una ruta tenga una sola barra (se escriben dobles: C:\\Carpeta). Corrígelo, o bórralo para empezar de cero. Está en «{0}».' =
        'The accounts file is not valid: it may be missing a comma or a quote, or a path may have a single backslash (they are written double: C:\\Folder). Fix it, or delete it to start over. It is at "{0}".'
    'En cuentas.json hay una cuenta con el id «{0}». Usa solo letras sin tilde, números, guiones y guiones bajos.' =
        'cuentas.json has an account with the id "{0}". Use only plain letters, numbers, hyphens and underscores.'
    'En cuentas.json hay dos cuentas con el id «{0}». Cambia uno de los dos.' =
        'cuentas.json has two accounts with the id "{0}". Change one of them.'
    'No se han podido guardar los cambios en «{0}». Comprueba que ni el archivo ni la carpeta estén protegidos. {1}' =
        'The changes could not be saved to "{0}". Check that neither the file nor the folder is write-protected. {1}'
    'Escribe un nombre para la cuenta.' = 'Enter a name for the account.'
    'Ese nombre es demasiado largo: como mucho, 40 letras.' = 'That name is too long: 40 characters at most.'
    'El color «{0}» no vale. Tiene que ser como #D97757.' = '"{0}" is not a valid color. It has to look like #D97757.'
    'Ya no hay ninguna cuenta «{0}» en la lista.' = 'There is no account "{0}" in the list anymore.'
    'Escribe la ruta completa de la carpeta, por ejemplo C:\Proyectos. «{0}» no lo es.' =
        'Enter the full path of the folder, for example C:\Projects. "{0}" is not one.'
    'La carpeta «{0}» no existe.' = 'The folder "{0}" does not exist.'
    'Windows no ha podido abrir Claude Code, que está en «{0}». {1}' =
        'Windows could not open Claude Code, located at "{0}". {1}'
    'Falta Claude Code en este PC.' = 'Claude Code is not installed on this PC.'
    'Claude no ha sabido decir si «{0}» tiene la sesión iniciada. Prueba otra vez; si sigue igual, actualiza Claude Code.' =
        'Claude could not tell whether "{0}" is signed in. Try again; if it keeps happening, update Claude Code.'
    '«{0}» debería usar la carpeta «{1}», pero Claude está usando «{2}». Revisa la variable CLAUDE_CONFIG_DIR en los ajustes de Claude.' =
        '"{0}" should use the folder "{1}", but Claude is using "{2}". Check the CLAUDE_CONFIG_DIR variable in Claude''s settings.'
    'La sesión caducó el {0}. Vuelve a iniciarla.' = 'The sign-in expired on {0}. Sign in again.'
    'La sesión caduca el {0}.' = 'The sign-in expires on {0}.'
    'Entra con una clave de API: gasta saldo aparte, no el plan de Claude.' =
        'Signed in with an API key: it is billed separately, not to the Claude plan.'
    'No se ha podido abrir la terminal. {0}' = 'The terminal could not be opened. {0}'
    'Falta Claude Code en este PC. Instálalo desde esta ventana y vuelve a probar.' =
        'Claude Code is not installed on this PC. Install it from this window and try again.'
    'No hay ninguna cuenta en la lista. Añade una primero.' = 'There are no accounts in the list. Add one first.'
    'No se ha podido abrir el instalador. {0}' = 'The installer could not be opened. {0}'
    '{0} guardan sus datos en la misma carpeta, así que entran con la misma cuenta. Cambia «carpetaConfig» en cuentas.json para que cada una tenga la suya.' =
        '{0} keep their data in the same folder, so they sign in with the same account. Change "carpetaConfig" in cuentas.json so that each one has its own.'
    '{0} han entrado con la misma cuenta de Claude ({1}). En una de ellas, escribe /logout y vuelve a abrirla para entrar con la otra.' =
        '{0} are signed in to the same Claude account ({1}). In one of them, type /logout and open it again to sign in with the other.'
    'Los datos de «{0}» están dentro de la carpeta de la app, así que su inicio de sesión se copiaría con ella. Cambia «carpetaConfig» en cuentas.json.' =
        'The data of "{0}" is inside the app folder, so its sign-in would be copied along with it. Change "carpetaConfig" in cuentas.json.'
    'La carpeta de «{0}» ya no existe ({1}). Elige otra; mientras tanto se abrirá en tu carpeta de usuario.' =
        'The folder of "{0}" no longer exists ({1}). Choose another one; meanwhile it will open in your user folder.'
    'En cuentas.json pone que Claude está en «{0}», pero ahí no está. Se usará el que haya en este PC.' =
        'cuentas.json says Claude is at "{0}", but it is not there. The one found on this PC will be used.'
    '{0} trabajan en la misma carpeta ({1}). No les pidas cambiar el mismo archivo a la vez.' =
        '{0} work in the same folder ({1}). Do not ask them to change the same file at the same time.'
    'Algo ha fallado en la ventana' = 'Something went wrong in the window'
    ' y ' = ' and '
    'tu navegador' = 'Your browser'
    'Cuenta' = 'Account'
    'Instalando Claude Code...' = 'Installing Claude Code...'
    'Si no ha salido ningún error, cierra esta ventana y vuelve a More Claudes.' =
        'If no error was shown, close this window and go back to More Claudes.'
    'Esta carpeta no vale: «{0}». Tiene que ser una ruta completa, como C:\Users\Ana\Claude2.' =
        'This folder is not valid: "{0}". It has to be a full path, such as C:\Users\Ana\Claude2.'
    'Falta indicar en qué carpeta se guardan los datos de esta cuenta.' =
        'The folder for this account''s data is missing.'
    'La carpeta de datos de la segunda cuenta no puede llamarse «Claude», porque la app la confundiría con la de tu cuenta normal. Ponle otro nombre.' =
        'The data folder of the second account can''t be named "Claude", because the app would mistake it for your regular account''s. Give it another name.'
    'Windows no ha podido abrir Claude: {0}' = 'Windows could not open Claude: {0}'
    'La app de escritorio de Claude no está instalada en este PC. Descárgala en claude.com/download.' =
        'The Claude desktop app is not installed on this PC. Get it at claude.com/download.'
    'Claude no se ha abierto con los datos de esta cuenta. Si ves una ventana de Claude, es la de tu cuenta normal: no cambies ahí de cuenta.' =
        'Claude did not open with this account''s data. If you see a Claude window, it is your regular account''s: do not switch accounts there.'
    'Eso no es un enlace de Claude. Copia el enlace entero: empieza por claude:// y no lleva espacios.' =
        'That is not a Claude link. Copy the whole link: it starts with claude:// and has no spaces.'
    'La ventana de esta cuenta no está abierta. Ábrela, pide ahí el inicio de sesión y pega después el enlace.' =
        'This account''s window is not open. Open it, start signing in there and then paste the link.'
    'Se está iniciando sesión en otra cuenta. Cuando termine, seguimos con esta.' =
        'Another account is signing in. This one will continue when it finishes.'
    '«{0}» todavía no ha iniciado sesión.' = '"{0}" is not signed in yet.'
    'Se abrirá {0} en una ventana privada: entra ahí con la cuenta de Claude que quieras usar aquí.' =
        '{0} will open in a private window: sign in there with the Claude account you want to use here.'
    'Si ya tienes otra ventana privada abierta, ciérrala antes, o entrarías con la cuenta que haya en ella.' =
        'If you already have another private window open, close it first, or you would sign in with the account in it.'
    'Si no se abre ninguna, copia el enlace que saldrá aquí debajo y pégalo tú en una ventana privada.' =
        'If none opens, copy the link shown below and paste it into a private window yourself.'
    'Copia el enlace que saldrá aquí debajo y pégalo en una ventana privada del navegador.' =
        'Copy the link shown below and paste it into a private browser window.'
    'Pulsa Intro para empezar.' = 'Press Enter to start.'
    'Listo: «{0}» ha entrado como {1}.' = 'Done: "{0}" is signed in as {1}.'
    'Cierra ya la ventana privada y pulsa Intro para abrir Claude.' =
        'Now close the private window and press Enter to open Claude.'
    'Ojo: has entrado como {0}, la misma cuenta que «{1}».' = 'Careful: you signed in as {0}, the same account as "{1}".'
    'Cierra la ventana privada y pulsa Intro para entrar con otra, o escribe S para dejarlo así.' =
        'Close the private window and press Enter to use another one, or type Y to leave it like this.'
    'No se ha completado el inicio de sesión. Probamos otra vez.' = 'The sign-in was not completed. Let''s try again.'
    'La carpeta «{0}» ya no existe, así que se abre en tu carpeta de usuario.' =
        'The folder "{0}" no longer exists, so it opens in your user folder.'
    'Falta Claude Code en este PC. Instálalo desde la ventana de More Claudes y vuelve a probar.' =
        'Claude Code is not installed on this PC. Install it from the More Claudes window and try again.'
    'Ojo: «{0}» y «{1}» han entrado con la misma cuenta, {2}. Para cambiar esta, escribe /logout, cierra la ventana y vuelve a abrirla.' =
        'Careful: "{0}" and "{1}" are signed in to the same account, {2}. To change this one, type /logout, close the window and open it again.'
    'Claude se ha cerrado con un error (código {0}).' = 'Claude closed with an error (code {0}).'
    'Pulsa Intro para cerrar.' = 'Press Enter to close.'
    's' = 'y'
    'Uso, {0}: {1}' = 'Usage, {0}: {1}'
    'Tu Claude de siempre' = 'Your regular Claude'
    'En su propia ventana' = 'In its own window'
    'Falta Claude Code' = 'Claude Code is missing'
    'Sesión iniciada' = 'Signed in'
    'Falta iniciar sesión' = 'Not signed in'
    'No se ha podido comprobar la sesión' = 'The sign-in could not be checked'
    'Comprobando la sesión…' = 'Checking sign-in…'
    'La más libre ahora' = 'Most available now'
    'Sin elegir' = 'Not chosen'
    'Sesión actual' = 'Current session'
    ' (5 horas)' = ' (5 hours)'
    'Semana' = 'Week'
    'El uso saldrá aquí después de abrir esta cuenta.' = 'Usage will appear here after you open this account.'
    'Actualizando…' = 'Refreshing…'
    'El dato ya no está donde Claude lo guardaba.' = 'The data is no longer where Claude used to keep it.'
    'El dato ya no está donde Claude lo guardaba. Este es el último: {0}, {1}.' =
        'The data is no longer where Claude used to keep it. This is the last one: {0}, {1}.'
    'El uso ya no está donde Claude lo guardaba' = 'Usage is no longer where Claude used to keep it'
    'Afecta a {0}. Puede ser que Claude se haya actualizado y lo guarde en otro sitio. Abrir tus cuentas sigue funcionando igual. Si no vuelve, mira si hay una versión nueva de More Claudes.' =
        'Affects {0}. Claude may have been updated and now keeps it somewhere else. Opening your accounts still works as usual. If it does not come back, check for a new version of More Claudes.'
    'Claude ha contestado, pero sin decir el uso. Puede ser algo pasajero: prueba otra vez en un rato. Si sigue igual, puede que lo haya cambiado de sitio; mira si hay una versión nueva de More Claudes.' =
        'Claude answered, but without the usage. It may be temporary: try again in a while. If it stays the same, Claude may have moved it; check for a new version of More Claudes.'
    'Abriendo…' = 'Opening…'
    'Listo' = 'Done'
    'Iniciar sesión' = 'Sign in'
    'Abrir' = 'Open'
    '{0}: {1}' = '{0}: {1}'
    '¿Cuándo se reinicia?: {0}' = 'When does it reset?: {0}'
    '¿Problemas para entrar?: {0}' = 'Trouble signing in?: {0}'
    'Cambiar nombre: {0}' = 'Rename: {0}'
    'Cambiar color: {0}' = 'Change color: {0}'
    'Cambiar carpeta de trabajo: {0}' = 'Change working folder: {0}'
    'Más opciones: {0}' = 'More options: {0}'
    'Se ha reiniciado su límite de 5 horas.' = 'Its 5-hour limit has reset.'
    'Se ha reiniciado su límite de la semana.' = 'Its weekly limit has reset.'
    '«{0}» vuelve a tener uso' = '"{0}" has usage available again'
    ', se reinicia {0}, {1}' = ', resets {0}, {1}'
    'sin datos recientes' = 'no recent data'
    '{0} %' = '{0}%'
    'Actualizado ahora mismo' = 'Updated just now'
    'Actualizado hace {0} min' = 'Updated {0} min ago'
    'Dato antiguo: {0}, {1}. Para ponerlo al día, abre la cuenta y haz clic derecho en su icono de Claude, junto al reloj.' =
        'Old data: {0}, {1}. To refresh it, open the account and right-click its Claude icon, next to the clock.'
    'Actualizar usos' = 'Refresh usage'
    'Abrir todas' = 'Open all'
    'Abrir las dos' = 'Open both'
    'Carpeta de trabajo de {0}' = 'Working folder of {0}'
    'Añadir cuenta' = 'Add account'
    'Ponle un nombre para distinguirla. Luego inicias sesión con ella.' =
        'Give it a name to tell it apart. You sign in with it later.'
    'Añadir' = 'Add'
    'Por ejemplo, Trabajo' = 'For example, Work'
    '¿Quitar «{0}»?' = 'Remove "{0}"?'
    'Solo desaparece de esta lista. Sus datos no se borran: siguen guardados en este PC.' =
        'It only disappears from this list. Its data is not deleted: it stays on this PC.'
    'Quitar' = 'Remove'
    'Se abrirá otra ventana de Claude. Entra en ella así:' = 'Another Claude window will open. Sign in to it like this:'
    "1. Pulsa «Comenzar».`n2. Escribe el correo de esa cuenta. No uses el botón de Google.`n3. Abre el correo que te llegue y pulsa el enlace. Saldrá un código.`n4. En la ventana nueva, pulsa «Ingresa el código de verificación» y escríbelo." =
        "1. Click ""Get started"".`n2. Type that account's email. Do not use the Google button.`n3. Open the email you receive and click the link. A code will appear.`n4. In the new window, click ""Enter verification code"" and type it."
    'Si abres el enlace en este PC, el código sale en tu Claude de siempre. Ahí pulsa «Copiar código», no «Inicia sesión aquí en su lugar».' =
        'If you open the link on this PC, the code shows up in your regular Claude. Click "Copy code" there, not the button that signs you in there.'
    'Entrar en «{0}»' = 'Sign in to "{0}"'
    'Para saber a qué hora se reinicia tu uso, esta cuenta tiene que entrar también en la terminal. Es una sola vez y mirarlo no gasta uso.' =
        'To know when your usage resets, this account also has to sign in from the terminal. It is just once, and checking does not spend usage.'
    "1. Se abrirá una terminal y, desde ella, una ventana privada del navegador.`n2. Entra con la misma cuenta que usas en la app.`n3. Cuando termine, cierra la terminal y vuelve aquí. La hora saldrá en un minuto o dos." =
        "1. A terminal will open and, from it, a private browser window.`n2. Sign in with the same account you use in the app.`n3. When it is done, close the terminal and come back here. The time will show up in a minute or two."
    '¿Cuándo se reinicia «{0}»?' = 'When does "{0}" reset?'
    "Lo más fácil es entrar con el correo: pulsa el enlace que te llegue, copia el código que salga y escríbelo en la ventana de esta cuenta.`n`n¿Has entrado con Google y la ventana se ha quedado esperando? Copia en el navegador el enlace que abre Claude y pégalo aquí." =
        "The easiest way is to sign in with your email: click the link you receive, copy the code that appears and type it in this account's window.`n`nDid you use Google and the window is still waiting? In the browser, copy the link that opens Claude and paste it here."
    'Falta Claude Code, el programa con el que se abren las cuentas.' =
        'Claude Code is missing. It is the program that opens the accounts.'
    'Instalar' = 'Install'
    'Esa cuenta tiene que haber entrado una vez en la terminal. Si ya lo hizo, prueba otra vez en un rato. También puedes hacer clic derecho en su icono de Claude, junto al reloj de Windows.' =
        'That account has to have signed in once from the terminal. If it already did, try again in a while. You can also right-click its Claude icon, next to the Windows clock.'
    'El instalador está abierto en otra ventana. Cuando termine, vuelve a esta.' =
        'The installer is open in another window. When it finishes, come back to this one.'
    'Todavía no hay ninguna cuenta. Añade la primera para empezar.' =
        'There are no accounts yet. Add the first one to get started.'
    'No se han podido leer las cuentas.' = 'The accounts could not be read.'
    'Reintentar' = 'Try again'
    'Falta el archivo app\Motor.psm1. Copia otra vez la carpeta entera.' =
        'The file app\Motor.psm1 is missing. Copy the whole folder again.'
    'Está tardando demasiado en responder.' = 'It is taking too long to respond.'
    'hoy' = 'today'
    'mañana' = 'tomorrow'
    'ayer' = 'yesterday'
    'el {0}' = '{0}'
    'es-ES' = 'en-US'
    'dd/MM' = 'MMM d'
    'Plan {0}' = '{0} plan'
    'No se ha podido actualizar {0}' = 'Couldn''t refresh {0}'
    '«{0}»' = '"{0}"'
    'No se ha podido abrir More Claudes.' = 'More Claudes could not be opened.'
    'Terracota' = 'Terracotta'
    'Ámbar' = 'Amber'
    'Oliva' = 'Olive'
    'Verde' = 'Green'
    'Turquesa' = 'Turquoise'
    'Azul' = 'Blue'
    'Violeta' = 'Violet'
    'Rosa' = 'Pink'
    'Cambiar color' = 'Change color'
    'Cambiar nombre' = 'Rename'
    'Nombre de la cuenta' = 'Account name'
    'Más opciones' = 'More options'
    'Quitar cuenta' = 'Remove account'
    'Carpeta de trabajo' = 'Working folder'
    'Cambiar' = 'Change'
    '¿Cuándo se reinicia?' = 'When does it reset?'
    '¿Problemas para entrar?' = 'Trouble signing in?'
    'Cerrar' = 'Close'
    'Cerrar mensaje' = 'Close message'
    'Actualizar usos (F5)' = 'Refresh usage (F5)'
    'Abrir en' = 'Open in'
    'App de Claude' = 'Claude app'
    'Cancelar' = 'Cancel'
    'Idioma' = 'Language'
    '«{0}» no es un usuario de GitHub. Es lo que sale en la dirección de tu perfil, después de github.com/.' =
        '"{0}" is not a GitHub username. It is what your profile address shows after github.com/.'
    'No hay ningún usuario «{0}» en GitHub.' = 'There is no user "{0}" on GitHub.'
    'No se ha podido leer GitHub. Comprueba la conexión y prueba otra vez. {0}' =
        'GitHub could not be read. Check your connection and try again. {0}'
    'GitHub ha contestado sin la gráfica. Puede que el perfil sea privado o que GitHub haya cambiado su página; mira si hay una versión nueva de More Claudes.' =
        'GitHub answered without the graph. The profile may be private, or GitHub may have changed its page; check for a new version of More Claudes.'
    'Conectar GitHub' = 'Connect GitHub'
    'Conectar' = 'Connect'
    'Tu usuario de GitHub' = 'Your GitHub username'
    'Escribe tu usuario y aquí saldrán tus contribuciones del último año. Se leen de tu perfil público, sin contraseña.' =
        'Type your username and your contributions from the last year will show up here. They are read from your public profile, no password needed.'
    'Cambiar usuario' = 'Change user'
    'Quitar GitHub' = 'Remove GitHub'
    'Leyendo GitHub…' = 'Reading GitHub…'
    'Sin datos de GitHub' = 'No GitHub data'
    'en los últimos 7 días' = 'in the last 7 days'
    'contribución en el último año' = 'contribution in the last year'
    'contribuciones en el último año' = 'contributions in the last year'
    '{0}: sin contribuciones' = '{0}: no contributions'
    '{0}: 1 contribución' = '{0}: 1 contribution'
    '{0}: {1} contribuciones' = '{0}: {1} contributions'
    'dddd d \d\e MMMM' = 'dddd, MMMM d'
}

function T([string]$Texto) {
    if ($env:MORECLAUDES_IDIOMA -eq 'en' -and $script:Ingles.ContainsKey($Texto)) { $Texto = $script:Ingles[$Texto] }
    if ($args.Count) { $Texto -f $args } else { $Texto }
}

# El idioma guardado en cuentas.json. Un archivo sin él es de cuando la app solo estaba en español.
# La primera vez, español si Windows está en español e inglés si no.
function Get-Idioma {
    $ruta = $env:MORECLAUDES_CONFIG
    if (-not $ruta) { $ruta = Join-Path (Split-Path $PSScriptRoot -Parent) 'cuentas.json' }
    try {
        if ([IO.File]::ReadAllText($ruta) -match '"idioma"\s*:\s*"(es|en)"') { return $Matches[1] }
        return 'es'
    }
    catch { }   # todavía no hay archivo
    if ([cultureinfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'es') { 'es' } else { 'en' }
}

Export-ModuleMember -Function T, Get-Idioma
