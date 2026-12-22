/// Formatea una duración como `mm:ss` o `h:mm:ss`.
String formatDuration(Duration? duration) {
  if (duration == null) return 'Duración desconocida';
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) return '$hours:$minutes:$seconds';
  return '$minutes:$seconds';
}
