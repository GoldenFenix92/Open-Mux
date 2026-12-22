# Uso responsable

Open Mux es una herramienta técnica neutral de código abierto bajo licencia MIT.
Su finalidad es inspeccionar, descargar y convertir contenido multimedia propio
o autorizado, así como mostrar información de hardware y calidad de salida.

## Principios

- **Sin alojamiento de contenido**: el repositorio no incluye contenido de
  terceros, catálogos, enlaces precargados ni binarios de extracción.
- **Sin anuncios, rastreadores ni monetización**: no hay publicidad, analítica
  invasiva, telemetría ni marcas comerciales de terceros.
- **Sin elusión de protecciones**: no se implementan mecanismos para saltar DRM
  ni otras medidas tecnológicas de protección.
- **Control del usuario**: el procesamiento real solo ocurre contra el worker o
  backend que el usuario configure; por defecto la app es un simulador local.

## Responsabilidades de la persona usuaria

1. Descarga o procesa únicamente contenido propio, de dominio público o para el
   que cuentes con autorización expresa.
2. Respeta los derechos de autor, derechos conexos y los términos de servicio de
   cada plataforma.
3. No uses la aplicación para redistribuir, vender o publicar contenido ajeno sin
   permiso.
4. Cumple la legislación aplicable en tu jurisdicción, incluida la normativa de
   protección de datos y de propiedad intelectual.

## Responsabilidades de quien despliega un worker

- Aplicar políticas anti-SSRF, listas de hosts permitidos, límites de tamaño y
  duración, y rate limiting.
- No exponer el worker como proxy abierto.
- Guardar las salidas solo el tiempo necesario y con controles de acceso.
- Respetar la legislación aplicable y los términos de las fuentes que consulte.

## Garantía

El software se entrega «tal cual», sin garantías de ningún tipo. Open Mux no
aloja, controla ni se responsabiliza del contenido ni de los servicios de
terceros que elijas utilizar. Consulta [LICENSE](../LICENSE).
