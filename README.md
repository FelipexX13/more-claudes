<div align="center">

<img src="docs/icono.png" width="88" alt="">

# More Claudes

**Todas tus cuentas de Claude abiertas a la vez en Windows, cada una en su ventana.**

[![Descargar para Windows](https://img.shields.io/badge/Descargar_para_Windows-D97757?style=for-the-badge)](../../releases/latest/download/MoreClaudes.zip)

[![Última versión](https://img.shields.io/github/v/release/FelipexX13/more-claudes?label=versi%C3%B3n&color=5B8DEF)](../../releases/latest)
[![Licencia MIT](https://img.shields.io/badge/licencia-MIT-5B8DEF)](LICENSE)

[Empezar](#empezar) · [Preguntas](#preguntas) · [English](#english)

<img src="docs/ventana.png" width="820" alt="La ventana de More Claudes con dos cuentas. Cada una muestra su correo, su plan, el uso de la sesión y de la semana, y un botón para abrirla.">

</div>

## Qué hace

- **Varias cuentas a la vez.** La personal, la del trabajo y las que quieras, sin cerrar sesión en ninguna.
- **Cuánto te queda en cada una.** El uso de la sesión y de la semana, y a qué hora se reinician. También te señala la más libre.
- **Te avisa cuando puedes volver.** Si agotas una cuenta, sale una notificación de Windows al reiniciarse. Deja More Claudes abierto o minimizado, con **App de Claude** elegido arriba.
- **App o terminal.** Abre la app de escritorio de Claude o Claude Code, con las cuentas lado a lado.
- **Nada que instalar.** Es una carpeta: la descomprimes y la abres.

## Empezar

Hace falta Windows y la [app de Claude](https://claude.com/download). Está probada en Windows 11.

1. **[Descarga MoreClaudes.zip](../../releases/latest/download/MoreClaudes.zip)** y descomprímelo.
2. Haz doble clic en **Abrir More Claudes**.
3. Pulsa **Abrir las dos**. La cuenta 1 es tu Claude de siempre y la otra se abre en su propia ventana.

### La primera vez, en la ventana nueva

1. Pulsa **Comenzar** y escribe el correo de la otra cuenta. No uses el botón de Google.
2. Pulsa el enlace que te llegue al correo. Saldrá un código.
3. En la ventana nueva pulsa **Ingresa el código de verificación** y escríbelo.

Si abres ese enlace en el mismo PC, el código sale en tu Claude de siempre. Ahí pulsa **Copiar código**, no **Inicia sesión aquí en su lugar**.

### Para ver cuándo se reinicia el uso

Pulsa **¿Cuándo se reinicia?** en la tarjeta de la cuenta y entra una vez en la terminal. Ese dato solo lo da Claude Code, que inicia sesión aparte de la app. Mirarlo no gasta uso.

## Preguntas

<details>
<summary><b>Windows avisa de que el archivo viene de internet</b></summary>

Haz clic derecho en el zip, entra en **Propiedades**, marca **Desbloquear** y descomprímelo otra vez.
</details>

<details>
<summary><b>¿Por qué no hay un .exe?</b></summary>

Porque así puedes leer todo lo que hace antes de abrirlo: son archivos de texto. Además, Windows suele desconfiar de un `.exe` sin firma digital, y la firma se paga.
</details>

<details>
<summary><b>¿Qué hace con mis cuentas?</b></summary>

Los inicios de sesión los guarda Claude en tu carpeta de usuario. More Claudes no lee tus contraseñas ni tus claves, y no envía nada a ningún servidor propio.

Para las tarjetas lee el correo, el plan y el porcentaje de uso que Claude deja apuntados en tu PC. La hora de reinicio se la pregunta a Claude Code con su comando `/usage`.
</details>

<details>
<summary><b>¿Puede dejar de funcionar?</b></summary>

La parte de la app, sí: Anthropic no documenta que se puedan abrir varias ventanas con cuentas distintas, y una actualización podría quitarlo. Si pasa, More Claudes te avisa. La terminal usa un método que [sí está documentado](https://code.claude.com/docs/en/authentication).
</details>

<details>
<summary><b>¿Cómo la quito?</b></summary>

Borra la carpeta de More Claudes. Los inicios de sesión y el historial de las cuentas añadidas están en `.claude-cuentas`, dentro de tu carpeta de usuario: bórrala también si ya no los quieres. Tu Claude de siempre no se toca.
</details>

## Cómo funciona

| Dónde se abren | Cómo separa las cuentas | ¿Documentado? |
|---|---|---|
| App de Claude | Una carpeta de datos por cuenta, con `--user-data-dir` | No |
| Terminal, con Claude Code | Una carpeta de configuración por cuenta, con `CLAUDE_CONFIG_DIR` | [Sí](https://code.claude.com/docs/en/authentication) |

Es PowerShell 5.1 y WPF, que ya vienen con Windows: no hay dependencias ni nada que compilar.

## Cambiarla

Clona el repositorio y ábrelo con Claude: [`CLAUDE.md`](CLAUDE.md) le explica cómo está hecha. Para comprobar que todo sigue funcionando, sin tocar tus cuentas:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\Probar-Motor.ps1
```

¿Has encontrado un fallo o tienes una idea? [Abre una *issue*](../../issues/new/choose) o mira [cómo colaborar](CONTRIBUTING.md).

## English

More Claudes is a small Windows app that opens several Claude accounts side by side, each with its own sign-in. Each card shows the account's email, plan, session and weekly usage, and when they reset. It works with the Claude desktop app and with Claude Code in the terminal.

[Download the zip](../../releases/latest/download/MoreClaudes.zip), extract it and double-click **Abrir More Claudes**. It is plain PowerShell and WPF: no installer, no dependencies, no build step. The interface is in Spanish.

## Aviso y licencia

Es un proyecto independiente, sin relación con Anthropic. «Claude» es una marca de Anthropic. Úsalo solo con cuentas tuyas y respetando sus [condiciones](https://www.anthropic.com/legal/consumer-terms).

Código libre con licencia [MIT](LICENSE): puedes usarlo, cambiarlo y compartirlo.
