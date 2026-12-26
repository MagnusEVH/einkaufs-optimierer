enum SaveResult {
  /// Gespeichert oder ans Teilen-Menü übergeben.
  done,

  /// Teilen-Menü geschlossen.
  cancelled,

  /// Der Browser verlangt einen frischen Fingertipp (Erstellen hat zu lange gedauert).
  needsTap,

  /// Hier nicht möglich.
  unsupported,
}
