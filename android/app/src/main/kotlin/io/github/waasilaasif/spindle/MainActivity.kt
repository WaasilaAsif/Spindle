package io.github.waasilaasif.spindle

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

// AudioServiceActivity shares one FlutterEngine between the UI and the
// playback service, so music keeps playing after the activity is gone.
class MainActivity : AudioServiceActivity() {
    private var scanner: MediaStoreScanner? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val s = MediaStoreScanner(applicationContext, LibraryFlutterApi(messenger))
        scanner = s
        LibraryHostApi.setUp(messenger, s)
        ArtworkHostApi.setUp(messenger, ArtworkProvider(applicationContext))
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        scanner?.dispose() // unregister ContentObserver, cancel pending callbacks
        scanner = null
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        LibraryHostApi.setUp(messenger, null)
        ArtworkHostApi.setUp(messenger, null)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
