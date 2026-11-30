package io.github.waasilaasif.spindle

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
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
