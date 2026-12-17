{{flutter_js}}
{{flutter_build_config}}

// The drawing engine and the Firebase scripts (requested in index.html) load
// side by side. The app starts when both are ready, or after ten seconds
// without Firebase, when FlutterFire falls back to loading it by itself.
_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    var firebase = Promise.race([
      window.paksaleFirebase || Promise.resolve(),
      new Promise(function (resolve) {
        setTimeout(resolve, 10000);
      }),
    ]);
    var ready = await Promise.all([
      engineInitializer.initializeEngine(),
      firebase,
    ]);
    await ready[0].runApp();
  },
});
