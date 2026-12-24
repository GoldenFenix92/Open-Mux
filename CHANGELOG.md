# Changelog

Todos los cambios notables de **Open Mux** se documentan en este archivo siguiendo [Semantic Versioning](https://semver.org/).

## [1.1.0] - 2026-12-24

### Añadido
- **Sistema de temas Material 3 (`ThemeConfigService`):**
  - Modo **Light** con 4 variantes (`Esmeralda / Teal`, `Azul Cobalto`, `Ámbar Cálido`, `Grafito Neutro`).
  - Modo **Dark** con 4 variantes (`Esmeralda Nocturno`, `Índigo Nocturno`, `Ámbar Nocturno`, `Grafito Nocturno`).
  - **Modo Personalizado** con editor por elemento (fondo, superficie, barra lateral, acento primario, texto principal/secundario, bordes, éxito, advertencia, error), vista previa en vivo, validación de contraste WCAG 2.1 y botón para restaurar valores por defecto.
- **Identidad visual multi-tema y desktop:**
  - Logotipos transparentes en `assets/branding/logo_light.png`, `assets/branding/logo_dark.png` y `open_mux_mark.svg`, con adaptación automática en `OpenMuxLogo`.
  - Icono multi-resolución para Windows (`windows/runner/resources/app_icon.ico`) y paquete de iconos `hicolor` + entrada `.desktop` en `linux/packaging/`.
- **Soporte PC Windows y Linux (`DesktopPlatformAdapter`):**
  - Adaptadores `WindowsEngineAdapter` y `LinuxEngineAdapter` para aislar rutas (`USERPROFILE` vs `XDG_DOWNLOAD_DIR`/`HOME`), binarios (`.exe` vs POSIX) y comandos de apertura (`explorer.exe` vs `xdg-open`).
- **Seguridad, firma y CI:**
  - Flujo de GitHub Actions (`.github/workflows/release.yml`) con compilación nativa en `windows-latest` y `ubuntu-latest`, firma Authenticode/GPG condicional y publicación de `SHA256SUMS.txt`.
  - Verificación de integridad SHA-256 en el primer arranque y a demanda en `Ajustes > Seguridad` (`IntegrityVerificationService`).
- **Interfaz Estándar/Avanzada y PayPal:**
  - Modo **Estándar** predeterminado (estilo descarga directa) y **Avanzada** desplegable.
  - Botón flotante de donación voluntaria por **PayPal** (\$1–\$10 USD y monto personalizado) en la esquina inferior derecha.

### Eliminado
- Modo Demo y adaptadores simulados (`DemoMediaEngineAdapter`).

### Notas de firma y hashes
- Los artefactos locales compilados sin certificado CA comercial se distribuyen **sin firmar** (estado reportado explícitamente en `Ajustes > Seguridad` y en `SHA256SUMS.txt`).
- En CI con secretos configurados (`WINDOWS_PFX_BASE64`, `GPG_PRIVATE_KEY`), `open_mux.exe` se firma con Authenticode y `SHA256SUMS.txt` se firma con GPG (`SHA256SUMS.txt.asc`).

## [1.0.0] - 2026-12-24
- Versión inicial multiplataforma de Open Mux bajo licencia MIT.
