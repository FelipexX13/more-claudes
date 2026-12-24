# Contributing

Thanks for lending a hand. English and Spanish are both welcome.

- **A bug or an idea:** [open an issue](../../issues/new/choose). Hide the emails in your screenshots.
- **A code change:** fork the repository, create a branch and send a pull request explaining what changes and why.

Before sending it:

1. Read [`CLAUDE.md`](CLAUDE.md) (in Spanish): it explains what each file does and the rules. The main ones are to use Windows PowerShell 5.1, without dependencies, and to save files as UTF-8 with BOM.
2. Run the tests. They do not touch your accounts:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\Probar-Motor.ps1
   ```

3. If you add text to the app, write it in Spanish inside `T '...'` and add the English version to `app/Idioma.psm1`. The tests tell you if one is missing.
4. If the window looks different, redo the image with `docs\Hacer-Imagenes.ps1`, which uses made-up accounts.
