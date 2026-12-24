# Colaborar

Gracias por echar una mano.

- **Un fallo o una idea:** [abre una *issue*](../../issues/new/choose). Tapa los correos en las capturas.
- **Un cambio en el código:** haz un *fork*, crea una rama y manda un *pull request* que explique qué cambia y por qué.

Antes de mandarlo:

1. Lee [`CLAUDE.md`](CLAUDE.md): explica qué hace cada archivo y las reglas. Las más importantes son usar Windows PowerShell 5.1, sin dependencias, y guardar los archivos en UTF-8 con BOM.
2. Pasa las pruebas. No tocan tus cuentas:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\pruebas\Probar-Motor.ps1
   ```

3. Si cambia el aspecto, rehaz la imagen con `docs\Hacer-Imagenes.ps1`, que usa cuentas inventadas.
