# More Claudes

App de Windows que abre varias cuentas de Claude a la vez en el mismo PC. Cada cuenta tiene su propio inicio de sesión y todas trabajan sobre los archivos del PC.

Quien la usa puede no ser técnico: explícale los cambios en español sencillo y pruébalos tú antes de darlos por hechos.

## Archivos

| Archivo | Qué hace |
|---|---|
| `Abrir More Claudes.cmd` | Abre la ventana con doble clic |
| `cuentas.json` | Dónde se abren las cuentas (`abrirEn`), el idioma (`idioma`), el usuario y el color de la gráfica de GitHub (`github` y `colorGitHub`) y la lista: nombre, color y carpetas. Se crea al guardar el primer cambio y no se sube a GitHub |
| `app/Interfaz.xaml` | Aspecto de la ventana |
| `app/Interfaz.ps1` | Lo que hace cada botón |
| `app/Motor.psm1` | Cuentas, búsqueda de Claude Code, apertura de terminales y contribuciones de GitHub |
| `app/Escritorio.psm1` | Abre la app de escritorio de Claude con los datos de una cuenta y lee su correo, su plan y lo que lleva gastado |
| `app/Idioma.psm1` | Los textos en inglés y la función `T`, que da cada texto en el idioma elegido |
| `app/Sesion.ps1` | Se ejecuta dentro de cada terminal: prepara el entorno, inicia sesión si falta y abre `claude` |
| `app/Navegador.cmd` | Abre el enlace de inicio de sesión en una ventana privada |
| `pruebas/Probar-Motor.ps1` | Pruebas del motor, sin necesidad de iniciar sesión |
| `docs/Hacer-Imagenes.ps1` | Hace las imágenes del README con cuentas inventadas. Nunca pongas ahí una captura de las de verdad |
| `Empaquetar.ps1` y `Crear zip para otro PC.cmd` | Crean `MoreClaudes.zip` |
| `LEEME.txt` | Guía para quien la usa. Ponla al día si cambias algo que se vea |

## Cómo se separan las cuentas

El selector de arriba cambia `abrirEn` en `cuentas.json`. Si no está la app de escritorio, solo queda la terminal.

**`app`: la app de escritorio**

- Guarda el inicio de sesión en su carpeta de datos. Con `--user-data-dir`, cada cuenta usa la suya: `%USERPROFILE%\.claude-cuentas\<id>\escritorio`. La cuenta 1 usa la normal.
- Anthropic no documenta ese argumento. `Start-EscritorioCuenta` comprueba que la app le hace caso y, si no, avisa: así nadie cambia de cuenta en la ventana equivocada.
- Windows entrega los enlaces `claude://` a la ventana normal. Por eso en las demás se entra con el código del correo y no con Google. Si el enlace del correo se abre en el mismo PC, ese código sale en la ventana normal, junto a un botón para iniciar sesión en ella: hay que copiarlo y escribirlo en la otra. `Send-EnlaceEscritorio` es la salida si alguien se queda atascado.
- Desde aquí no se ve si una ventana tiene la sesión iniciada. La tarjeta enseña el correo y el plan de la última vez, que salen de `oauthAccount` en el `.claude.json` de cada cuenta (la normal: `%USERPROFILE%\.claude.json`).
- El uso del plan sale de `plan-usage-history.json`, que la app escribe en la carpeta de datos de cada cuenta (`fh`: 5 horas, `sd`: semana). Tampoco está documentado. No trae la hora de reinicio. La app lo escribe al arrancar y al hacer clic derecho en su icono junto al reloj; después, cada 5 o 15 minutos, pero solo durante las 24 horas siguientes a ese clic (en su registro: `background poll paused: tray not opened recently`). Usar la cuenta no lo actualiza, así que la tarjeta dice siempre de cuándo es y apaga el dato si pasa de una hora. En la terminal no se muestra.
- Si la cuenta también ha iniciado sesión en Claude Code, `Get-UsoCuenta` le pregunta con `claude -p "/usage"`, que no gasta tokens y sí da la hora de reinicio. A los pocos segundos deja el dato en `cachedUsageUtilization` de su `.claude.json`, que es de donde se lee (`Read-UsoApuntado`), y entonces se cierra ese proceso: lo siguiente que hace es repasar los chats de 7 días, y con 5 GB tarda minutos. Si ese apunte desaparece, se lee la respuesta, que es texto en inglés para personas. Se hace cada 10 minutos, o al pulsar «Actualizar usos» (`Update-Usos`). Solo se usa si la organización es la misma que en la app. De ahí salen también los avisos de reinicio (`Show-Reinicios`), que solo funcionan con la ventana abierta o minimizada y `abrirEn` en `app`.

- Si Claude deja de guardar el uso donde estaba, `Test-UsoPerdido` lo nota y salen un aviso y un texto en la tarjeta. Cuenta como perdido: el archivo no se entiende; lleva 3 días sin datos aunque la cuenta se ha abierto; o Claude Code contesta sin el uso durante media hora. No bajes esos plazos sin mirar el registro de la app: pasar horas sin datos es normal, y al abrirse solo pide uno si el que tiene es de hace más de unos 15 minutos. Con un dato de la última hora, de cualquiera de los dos sitios, no se avisa.

**`terminal`: Claude Code**

- Guarda inicio de sesión, ajustes e historial en la carpeta que indique `CLAUDE_CONFIG_DIR`, el [método documentado](https://code.claude.com/docs/en/authentication) para tener varias cuentas. Cada una usa la suya: `%USERPROFILE%\.claude-cuentas\<id>\claude`.
- Una cuenta con `carpetaConfig` vacía usa la carpeta normal de Claude, `%USERPROFILE%\.claude`, sin definir esa variable.
- `app/Sesion.ps1` quita las variables `ANTHROPIC_*` y `CLAUDE*` heredadas que cambiarían de cuenta. Si una sesión entra con la cuenta equivocada, empieza a mirar por ahí.
- Se inicia sesión en una ventana privada, para no entrar con la cuenta que ya esté abierta en el navegador.

## La gráfica de GitHub

- `Get-ContribucionesGitHub` lee `https://github.com/users/<usuario>/contributions`, el trozo de página que usa el propio perfil. Es público: sin token ni inicio de sesión, y por eso vale para cualquiera que descargue la app. La API oficial sí pide token.
- GitHub no documenta esa página. Si cambia, la función da error en vez de enseñar ceros. El número de cada día está en su `<tool-tip>`, y el color, en `data-level`.
- La cabecera `X-Requested-With` hace falta: sin ella, con un usuario que no existe .NET corta la conexión en vez de dar un 404. Las organizaciones también dan 404.
- Los últimos 7 días mandan: van en grande y con su número. El año va al lado o, si el panel mide menos de 1000, debajo (`Set-FormaGitHub`).
- GitHub cuenta los días con la hora universal: por la noche ya trae el de mañana, que no se enseña.
- El color sale de la misma paleta que el de las cuentas. Con «Verde» se usan los tonos de GitHub; con los demás, mezclas con el fondo de la tarjeta (`Get-TonosGitHub`).
- `Read-GitHub` la mira cada 15 minutos, con F5 y con «Actualizar usos». Si falla y ya había gráfica, se queda la última.

## Publicar una versión

El repositorio de GitHub es público y la descarga es el zip de la última *release*. Créalo sin las cuentas de este PC:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Empaquetar.ps1 -SinCuentas -NoAbrir
```

El zip tiene que llamarse `MoreClaudes.zip`, porque el enlace del README busca ese nombre.

Queda junto a esta carpeta. Con los cambios ya subidos a `main`, publícalo con el número de versión siguiente:

```powershell
gh release create v1.0.1 ..\MoreClaudes.zip --title "More Claudes 1.0.1" --notes "Qué ha cambiado"
```

## Reglas

- Windows PowerShell 5.1 y WPF, sin dependencias ni compilación. No uses sintaxis de PowerShell 7 (`??`, `? :`, `&&`).
- Guarda `.ps1`, `.psm1` y `.xaml` en UTF-8 con BOM. Sin BOM, PowerShell 5.1 estropea las tildes. Los `.cmd`, solo con ASCII.
- Ningún inicio de sesión, clave ni token dentro de esta carpeta: es la que se copia a otros PC.
- En `cuentas.json`, las rutas del perfil van con `%USERPROFILE%`, para que valgan con otro usuario de Windows.
- La ventana no abre procesos por su cuenta: llama a `Motor.psm1` y `Escritorio.psm1`. Lo que tarde va en segundo plano, para que no se congele.
- Todo texto que se vea va en español dentro de `T '...'`, con sus huecos (`T 'Hola, {0}' $nombre`), y en inglés en `app/Idioma.psm1`. Las pruebas avisan si falta alguno. Los del XAML se traducen solos si están en ese archivo.
- La página de GitHub va en inglés, con una sección corta en español. `LEEME.txt` es la guía completa en español.
- Las animaciones pasan por `Test-Animar`, que las quita si Windows tiene apagados los efectos y en las capturas. Pon primero el valor final y anima después, para que nunca quede algo a medias. Los cambios que afectan a media ventana (idioma, modo, color) van dentro de `Start-Cambio`.
- La ventana es un `powershell.exe`. Lo que Windows ancla a la barra de tareas (orden, nombre e icono) lo pone `Fijable`, en `Interfaz.ps1`; sin eso anclaría PowerShell. La orden tiene que empezar por un programa, no por el `.cmd`.
- No cierres procesos `claude.exe` por nombre: puede haber sesiones abiertas de cualquiera de las cuentas, incluida la tuya.

## Probar un cambio

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\Probar-Motor.ps1
```

Usa un Claude falso y una carpeta temporal. Con `-Terminal` abre además Windows Terminal, para ver que cada cuenta recibe lo suyo.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\app\Interfaz.ps1 -Captura .\ventana.png
```

Dibuja la ventana en una imagen, para ver el aspecto sin abrirla. Borra la imagen al terminar.

Variables para las pruebas:

- `MORECLAUDES_CONFIG`: ruta de otro `cuentas.json`, para no tocar el de verdad.
- `MORECLAUDES_GITHUB`: una página de contribuciones guardada, para no depender de internet.
- `MORECLAUDES_NAVEGADOR` y `MORECLAUDES_PRIVADA`: otro navegador para el inicio de sesión y su opción de ventana privada.
