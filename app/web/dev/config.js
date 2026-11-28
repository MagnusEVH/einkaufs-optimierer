// Wird beim Deploy von der CI ausgefüllt (Repo-Variablen SUPABASE_URL/SUPABASE_KEY).
// Lokal bleibt es leer; dann fragt die Anmeldung nach URL und Key.
window.DEV_CONFIG = {
  url: '__SUPABASE_URL__',
  key: '__SUPABASE_KEY__',
};
