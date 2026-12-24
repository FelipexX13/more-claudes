# More Claudes

Abre varias cuentas de Claude a la vez en el mismo PC con Windows, cada una en su ventana y con su propio inicio de sesión.

![La ventana de More Claudes, con dos cuentas y el botón «Abrir las dos»](docs/ventana.png)

*English: a small Windows app that opens several Claude accounts side by side, each with its own sign-in. The interface is in Spanish.*

## Usarla

**[Descargar MoreClaudes.zip](../../releases/latest/download/MoreClaudes.zip)**

1. Descomprime el zip y haz doble clic en **Abrir More Claudes**.
2. Pulsa **Abrir las dos**. La cuenta 1 es tu Claude de siempre y la otra se abre en su propia ventana.
3. La primera vez, en la ventana nueva pulsa **Comenzar** y escribe el correo de la otra cuenta. No uses el botón de Google.
4. Pulsa el enlace que te llegue al correo. Saldrá un código: en la ventana nueva pulsa **Ingresa el código de verificación** y escríbelo.

Si abres ese enlace en el mismo PC, el código sale en tu Claude de siempre. Ahí pulsa **Copiar código**, no **Inicia sesión aquí en su lugar**.

Hace falta la [app de Claude](https://claude.com/download). Está probada en Windows 11.

Si Windows avisa de que el archivo viene de internet, haz clic derecho en el zip, entra en **Propiedades**, marca **Desbloquear** y descomprímelo otra vez.

## Cómo separa las cuentas

| Dónde se abren | Cómo | ¿Lo documenta Anthropic? |
|---|---|---|
| App de Claude | Una carpeta de datos por cuenta, con `--user-data-dir` | No: una actualización podría quitarlo |
| Terminal, con Claude Code | Una carpeta de configuración por cuenta, con `CLAUDE_CONFIG_DIR` | [Sí](https://code.claude.com/docs/en/authentication) |

Los inicios de sesión los guarda Claude en tu carpeta de usuario. More Claudes no los abre ni los envía a ningún sitio.

## Cambiarla

Es PowerShell y WPF, sin nada que compilar ni instalar. [`CLAUDE.md`](CLAUDE.md) explica cómo está hecha: abre la carpeta con Claude y pídele el cambio.

Para comprobar que todo sigue funcionando:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\Probar-Motor.ps1
```

¿Tienes una mejora o has encontrado un fallo? Abre una *issue* o un *pull request*.

## Aviso

Es un proyecto independiente, sin relación con Anthropic. «Claude» es una marca de Anthropic. Úsalo solo con cuentas tuyas y respetando sus [condiciones](https://www.anthropic.com/legal/consumer-terms).

## Licencia

[MIT](LICENSE): puedes usarlo, cambiarlo y compartirlo.
