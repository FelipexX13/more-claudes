<div align="center">

<img src="docs/icono.png" width="88" alt="">

# More Claudes

**All your Claude accounts open at once on Windows, each in its own window.**

[![Download for Windows](https://img.shields.io/badge/Download_for_Windows-D97757?style=for-the-badge)](../../releases/latest/download/MoreClaudes.zip)

[![Latest version](https://img.shields.io/github/v/release/FelipexX13/more-claudes?label=version&color=5B8DEF)](../../releases/latest)
[![MIT license](https://img.shields.io/badge/license-MIT-5B8DEF)](LICENSE)

[Get started](#get-started) | [Questions](#questions) | [Español](#español)

<img src="docs/ventana.png" width="820" alt="The More Claudes window with two accounts. Each one shows its email, plan, session and weekly usage, and a button to open it. Below, the GitHub contributions of the last 7 days and of the last year.">

</div>

## What it does

- **Several accounts at once.** Personal, work and as many as you like, without signing out of any.
- **What you have left in each one.** Session and weekly usage, when they reset, and which account has the most available. It refreshes on its own or with a button.
- **Tells you when you can come back.** If you run out on an account, Windows notifies you when it resets. Keep More Claudes open or minimized, with **Claude app** selected at the top.
- **Your GitHub year.** Click **Connect GitHub**, type your username and your contributions show up below the accounts: the last 7 days up front, and the whole year next to them, in the color you like. No password: it reads your public profile.
- **App or terminal.** Opens the Claude desktop app, or Claude Code with the accounts side by side.
- **Nothing to install.** It is a folder: extract it and open it.
- **English and Spanish.** Switch with **EN / ES** in the top right corner.

## Get started

You need Windows and the [Claude app](https://claude.com/download). Tested on Windows 11.

1. **[Download MoreClaudes.zip](../../releases/latest/download/MoreClaudes.zip)** and extract it.
2. Double-click **Abrir More Claudes** (that is "Open More Claudes").
3. Click **Open both**. Account 1 is your regular Claude; the other one opens in its own window.

### The first time, in the new window

1. Click **Get started** and type the other account's email. Do not use the Google button.
2. Click the link you receive by email. A code will appear.
3. In the new window, click **Enter verification code** and type it.

If you open that link on the same PC, the code shows up in your regular Claude. Click **Copy code** there, not the button that signs you in there.

### To see when usage resets

Click **When does it reset?** on the account's card and sign in once from the terminal. Only Claude Code knows that time, and it signs in separately from the app. Checking it does not spend usage.

### To keep it on the taskbar

With More Claudes open, right-click its icon on the taskbar and choose **Pin to taskbar**. If you move the folder later, pin it again.

## Questions

<details>
<summary><b>Windows warns that the file came from the internet</b></summary>

Right-click the zip, open **Properties**, tick **Unblock** and extract it again.
</details>

<details>
<summary><b>Why is there no .exe?</b></summary>

So you can read everything it does before opening it: it is all text files. Windows also tends to distrust an `.exe` without a digital signature, and signatures cost money.
</details>

<details>
<summary><b>What does it do with my accounts?</b></summary>

Claude keeps your sign-ins in your user folder. More Claudes does not read your passwords or keys, and has no server to send anything to.

For the cards, it reads the email, plan and usage that Claude leaves on your PC. To refresh them, it runs Claude Code's own `/usage` command.

If you connect GitHub, it asks github.com for the public contributions of the username you typed. Nothing else is sent.
</details>

<details>
<summary><b>Could it stop working?</b></summary>

The desktop app part could: Anthropic does not document opening several windows with different accounts, and an update could remove it. If that happens, More Claudes tells you. The same goes for usage: Claude does not document where it keeps it, so if the data is no longer there, the card says so and opening accounts keeps working. The terminal uses a method that [is documented](https://code.claude.com/docs/en/authentication).
</details>

<details>
<summary><b>How do I remove it?</b></summary>

Delete the More Claudes folder. The sign-ins and history of the accounts you added are in `.claude-cuentas`, inside your user folder: delete it too if you no longer want them. Your regular Claude is not touched.
</details>

## How it works

| Opens in | How it separates accounts | Documented? |
|---|---|---|
| Claude app | One data folder per account, with `--user-data-dir` | No |
| Terminal, with Claude Code | One configuration folder per account, with `CLAUDE_CONFIG_DIR` | [Yes](https://code.claude.com/docs/en/authentication) |

It is PowerShell 5.1 and WPF, both included in Windows: no dependencies and no build step.

## Change it

Clone the repository and open it with Claude: [`CLAUDE.md`](CLAUDE.md) explains how it is built. The code comments are in Spanish. To check that everything still works, without touching your accounts:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\Probar-Motor.ps1
```

Found a bug or have an idea? [Open an issue](../../issues/new/choose) or see [how to contribute](CONTRIBUTING.md).

## Español

More Claudes abre varias cuentas de Claude a la vez en Windows, cada una con su inicio de sesión. Cada tarjeta enseña el correo, el plan, el uso de la sesión y de la semana, y cuándo se reinician. Si conectas GitHub, debajo salen tus contribuciones de los últimos 7 días y del último año.

[Descarga el zip](../../releases/latest/download/MoreClaudes.zip), descomprímelo y haz doble clic en **Abrir More Claudes**. El idioma se cambia arriba a la derecha, con **EN / ES**. La guía completa en español está en [`LEEME.txt`](LEEME.txt).

## Notice and license

This is an independent project, not affiliated with Anthropic. "Claude" is a trademark of Anthropic. Use it only with your own accounts and in line with their [terms](https://www.anthropic.com/legal/consumer-terms).

Free and open source under the [MIT](LICENSE) license: you can use it, change it and share it.
