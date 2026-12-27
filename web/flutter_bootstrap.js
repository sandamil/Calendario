{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    hostElement: document.getElementById('calendar'),
    canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href,
    canvasKitVariant: 'full',
  },
});

if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register(new URL('offline.js', document.baseURI), {
    updateViaCache: 'none',
  }).catch(error => console.warn('Modo sin conexión no disponible', error));
}
