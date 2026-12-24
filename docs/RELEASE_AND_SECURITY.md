# Release, Firma, Compilación Cruzada y Seguridad

## 1. Instalación en Windows y Linux

### Windows
1. Descarga `open_mux-windows-x64.zip` y `SHA256SUMS.txt` desde Releases.
2. Verifica el hash antes de ejecutar:
   ```powershell
   Get-FileHash .\open_mux-windows-x64.zip -Algorithm SHA256
   ```
3. Extrae el archivo ZIP y ejecuta `open_mux.exe`.
4. En **Ajustes > Dependencias**, descarga bajo demanda `yt-dlp` y `FFmpeg` (opcional si usas un Worker HTTP / Cobalt / OmniRoute).

### Linux (Ubuntu / Debian / Arch / Fedora)
1. Instala las dependencias de sistema mínimas para GTK 3:
   ```bash
   sudo apt-get install -y libgtk-3-0 liblzma5 xdg-utils
   ```
2. Descarga `open_mux-linux-x64.tar.gz` y `SHA256SUMS.txt` y verifica el hash:
   ```bash
   sha256sum -c SHA256SUMS.txt --ignore-missing
   ```
3. Extrae el paquete y ejecuta `./open_mux`. Para integrarlo en el lanzador del sistema, copia `share/applications/open_mux.desktop` a `~/.local/share/applications/` y `share/icons/hicolor/` a `~/.local/share/icons/hicolor/`.

---

## 2. Compilación cruzada y CI (Windows & Linux)

Flutter Desktop requiere las herramientas nativas de cada sistema operativo para enlazar el runner (`MSVC/Win32` en Windows y `Clang/GTK3/CMake` en Linux). Por ello:

- **Recomendado (CI nativo):** la plantilla [docs/ci/release.yml](file:///d:/Respaldos/Proyectos/Flutter/Open%20Mux/docs/ci/release.yml) compila de forma nativa en `windows-latest` (`flutter build windows --release`) y `ubuntu-latest` (`flutter build linux --release`). Para activarla en GitHub Actions, cópiala a `.github/workflows/release.yml` desde la interfaz web de GitHub o con un token que incluya el permiso `workflow`.
- **Compilación local de Linux desde Windows (WSL2 / Docker):**
  ```bash
  # En WSL2 (Ubuntu) con Flutter instalado:
  flutter pub get
  flutter build linux --release
  ```

---

## 3. Firma de código y verificación SHA-256

### Windows (Authenticode)
- En CI, si existen los secretos `WINDOWS_PFX_BASE64` y `WINDOWS_PFX_PASSWORD`, `signtool.exe` firma `open_mux.exe` con SHA-256 y sello de tiempo RFC 3161.
- Sin certificado CA comercial, el binario queda **sin firmar** (o autofirmado localmente). Para comprobar el estado en PowerShell:
  ```powershell
  Get-AuthenticodeSignature .\build\windows\x64\runner\Release\open_mux.exe
  ```

### Linux (GPG)
- En CI, si existe `GPG_PRIVATE_KEY`, se genera `SHA256SUMS.txt.asc`:
  ```bash
  gpg --verify SHA256SUMS.txt.asc SHA256SUMS.txt
  ```

### Verificación en ejecución dentro de la app
- En el **primer arranque**, `IntegrityVerificationService` calcula el SHA-256 de `Platform.resolvedExecutable` y lo compara contra `assets/security/SHA256SUMS.txt`.
- Desde **Ajustes > Seguridad e integridad (SHA-256)** puedes activar la comprobación en cada inicio o ejecutar **Verificar integridad ahora**.

---

## 4. Temas y modo Personalizado

- Configurable desde **Ajustes > Apariencia y temas**:
  - **Light:** Esmeralda / Teal, Azul Cobalto, Ámbar Cálido, Grafito Neutro.
  - **Dark:** Esmeralda Nocturno, Índigo Nocturno, Ámbar Nocturno, Grafito Nocturno.
  - **Personalizado:** editor por elemento (fondo, superficie, barra lateral, acento, texto principal/secundario, bordes, éxito, advertencia, error) con vista previa en vivo, validación WCAG 2.1 (`>= 4.5:1`) y restauración de valores por defecto.

---

## 5. Capturas de interfaz (procedimiento reproducible)

Para capturar y enlazar imágenes reales en `docs/screenshots/`:
1. Ejecuta la app en escritorio: `flutter run -d windows` (o `linux`).
2. Guarda capturas en `docs/screenshots/` con los nombres:
   - `standard-mode.png` (Modo Estándar predeterminado)
   - `advanced-mode.png` (Modo Avanzado desplegado)
   - `theme-variants-custom.png` (Ajustes > Apariencia y editor personalizado)
   - `paypal-modal.png` (Modal de donación PayPal \$1–\$10 y personalizado)
   - `security-integrity.png` (Ajustes > Seguridad con verificación SHA-256)
3. Enlázalas en `README.md` usando rutas relativas (`![Modo Estándar](docs/screenshots/standard-mode.png)`).
