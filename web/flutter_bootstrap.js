{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // Nothing is fetched from another site: the engine is in canvaskit/, and a character that no
    // bundled font has is looked for here (and not found) rather than at Google Fonts.
    canvasKitBaseUrl: '/canvaskit/',
    fontFallbackBaseUrl: '/fonts-none/',
  },
}).catch(function () { window.lunaTrouble(); });
