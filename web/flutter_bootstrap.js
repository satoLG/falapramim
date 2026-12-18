{{flutter_js}}
{{flutter_build_config}}

// Sem serviceWorkerSettings: o service worker do Flutter foi descontinuado e
// hoje só se desregistra. O cache offline do PWA fica em sw.js.
_flutter.loader.load({
  config: {
    // CanvasKit servido pelo próprio site, para abrir sem internet.
    canvasKitBaseUrl: 'canvaskit/',
  },
});

if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('sw.js');
  });
}
