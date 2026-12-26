{{flutter_js}}
{{flutter_build_config}}

// Ohne Flutters (veralteten) Service Worker; Caching übernimmt sw.js.
// Ersatzschriften (Emojis, Sonderzeichen) vom eigenen Server statt von Google,
// geholt mit tool/web_fonts/holen.js. Die Engine selbst: --no-web-resources-cdn.
_flutter.loader.load({ config: { fontFallbackBaseUrl: 'fonts/' } });
