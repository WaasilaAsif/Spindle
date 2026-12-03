package io.github.waasilaasif.spindle

import android.content.Intent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

// AudioServiceActivity shares one FlutterEngine between the UI and the
// playback service, so music keeps playing after the activity is gone.
class MainActivity : AudioServiceActivity() {
    private var scanner: MediaStoreScanner? = null
    private var documents: DocumentsHandler? = null
    private var extractor: AudioExtractor? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val s = MediaStoreScanner(applicationContext, LibraryFlutterApi(messenger))
        scanner = s
        LibraryHostApi.setUp(messenger, s)
        ArtworkHostApi.setUp(messenger, ArtworkProvider(applicationContext))
        val d = DocumentsHandler(this)
        documents = d
        DocumentsHostApi.setUp(messenger, d)
        SpatialEffects.init(applicationContext)
        EffectsHostApi.setUp(messenger, SpatialEffects)
        val x = AudioExtractor(applicationContext, ExtractorFlutterApi(messenger))
        extractor = x
        ExtractorHostApi.setUp(messenger, x)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (documents?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        scanner?.dispose() // unregister ContentObserver, cancel pending callbacks
        scanner = null
        documents?.dispose()
        documents = null
        extractor?.dispose() // cancels running jobs
        extractor = null
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        LibraryHostApi.setUp(messenger, null)
        ArtworkHostApi.setUp(messenger, null)
        DocumentsHostApi.setUp(messenger, null)
        EffectsHostApi.setUp(messenger, null) // effects themselves keep running
        ExtractorHostApi.setUp(messenger, null)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
