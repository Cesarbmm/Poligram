package ec.poligram.poligram

import android.app.Activity
import android.content.Intent
import android.graphics.BitmapFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private val photoRequest = 4281
    private val types = arrayOf("image/jpeg", "image/png", "image/webp")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "poligram/post_photo")
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "choose" -> result.notImplemented()
                    pending != null -> result.error("busy", null, null)
                    else -> {
                        pending = result
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, types)
                        }
                        try {
                            startActivityForResult(intent, photoRequest)
                        } catch (_: Exception) {
                            pending = null
                            result.error("picker", null, null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != photoRequest) return
        val reply = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            reply.success(null)
            return
        }
        Thread {
            try {
                require(uri.scheme == "content")
                val bytes = ByteArrayOutputStream()
                requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                    val chunk = ByteArray(16384)
                    while (true) {
                        val n = input.read(chunk)
                        if (n < 0) break
                        require(bytes.size() + n <= 5242880)
                        bytes.write(chunk, 0, n)
                    }
                }
                val image = bytes.toByteArray()
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(image, 0, image.size, bounds)
                require(bounds.outWidth > 0 && bounds.outHeight > 0 && bounds.outMimeType in types)
                runOnUiThread { reply.success(image) }
            } catch (_: Exception) {
                runOnUiThread { reply.error("image", null, null) }
            }
        }.start()
    }
}
