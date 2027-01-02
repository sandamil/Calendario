package ajat.calendario.turnos

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import org.json.JSONArray

internal object RosterReader {
    private val worker = Executors.newSingleThreadExecutor()
    fun install(messenger: BinaryMessenger, cache: File) {
        MethodChannel(messenger, "calendario/roster").setMethodCallHandler { call, result ->
            val bytes = call.argument<ByteArray>("bytes")
            val pdf = call.argument<Boolean>("pdf") == true
            if (call.method != "read" || bytes == null) {
                result.notImplemented()
            } else worker.execute {
                val main = Handler(Looper.getMainLooper())
                try {
                    val data = read(bytes, pdf, cache, call.argument<Int>("tiles") ?: 0)
                    main.post { result.success(data) }
                } catch (_: Exception) {
                    main.post { result.error("reader", "No se pudo leer el documento", null) }
                }
            }
        }
    }

    // Count dark pixels one scanline at a time to avoid a second full bitmap.
    private fun removeRules(bitmap: Bitmap) {
        val w = bitmap.width
        val h = bitmap.height
        val line = IntArray(w)
        val rows = IntArray(h)
        val cols = IntArray(w)
        for (y in 0 until h) {
            bitmap.getPixels(line, 0, w, 0, y, w, 1)
            for (x in line.indices) {
                val p = line[x]
                if (Color.red(p) + Color.green(p) + Color.blue(p) < 435) {
                    rows[y]++
                    cols[x]++
                }
            }
        }
        val canvas = Canvas(bitmap)
        val white = Paint().apply { color = Color.WHITE }
        fun erase(counts: IntArray, span: Int, vertical: Boolean) {
            var a = 0
            while (a < counts.size) {
                if (counts[a] < span * .67) { a++; continue }
                var b = a + 1
                while (b < counts.size && counts[b] >= span * .67) b++
                if (b-a <= maxOf(4.0, counts.size * .012)) {
                    if (vertical) canvas.drawRect(a-1f, 0f, b+1f, h.toFloat(), white)
                    else canvas.drawRect(0f, a-1f, w.toFloat(), b+1f, white)
                }
                a = b
            }
        }
        erase(rows, w, false)
        erase(cols, h, true)
    }

    private fun read(bytes: ByteArray, pdf: Boolean, cache: File, tiles: Int): String {
        val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        val pages = JSONArray()
        fun scan(bitmap: Bitmap) {
            try {
                removeRules(bitmap)
                val text = Tasks.await(recognizer.process(InputImage.fromBitmap(bitmap, 0)))
                if (tiles > 0) {
                    require(!pdf && tiles in 1..31 && bitmap.width == tiles * 96 && bitmap.height == 96)
                    val whole = text.textBlocks.flatMap { it.lines }.flatMap { it.elements }
                    val cells = JSONArray()
                    for (i in 0 until tiles) {
                        val tile = Bitmap.createBitmap(bitmap, i * 96, 0, 96, 96)
                        try {
                            val second = Tasks.await(recognizer.process(InputImage.fromBitmap(tile, 0)))
                            val isolated = second.text.filterNot { it.isWhitespace() }.uppercase(java.util.Locale.ROOT)
                            val first = whole.filter { (it.boundingBox?.centerX() ?: -96) / 96 == i }
                                .sortedBy { it.boundingBox?.left }.joinToString("") { it.text }.uppercase(java.util.Locale.ROOT)
                            val code = when {
                                isolated.isEmpty() -> first.ifEmpty { "?" }
                                first.isEmpty() || first == isolated -> isolated
                                else -> "?"
                            }
                            // Agreement is a review flag, not an ML Kit probability.
                            val agreement = if (first == isolated && code != "?") 100 else 0
                            cells.put(JSONArray().put(code).put(i * 96 + 48).put(48).put(60).put(agreement))
                        } finally { if (tile !== bitmap) tile.recycle() }
                    }
                    pages.put(cells)
                    return
                }
                val words = JSONArray()
                for (block in text.textBlocks) for (line in block.lines) for (word in line.elements) {
                    val box = word.boundingBox ?: continue
                    words.put(JSONArray().put(word.text).put(box.centerX()).put(box.centerY()).put(box.height()))
                }
                pages.put(words)
            } finally { bitmap.recycle() }
        }
        try {
            if (!pdf) {
                scan(requireNotNull(BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inMutable = true })))
            } else {
                val tmp = File.createTempFile("roster", ".pdf", cache)
                try {
                    tmp.writeBytes(bytes)
                    ParcelFileDescriptor.open(tmp, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
                        PdfRenderer(fd).use { doc ->
                            require(doc.pageCount in 1..8)
                            for (i in 0 until doc.pageCount) doc.openPage(i).use { page ->
                                val scale = 2400.0 / maxOf(page.width, page.height)
                                val image = Bitmap.createBitmap((page.width*scale).toInt(), (page.height*scale).toInt(), Bitmap.Config.ARGB_8888)
                                image.eraseColor(Color.WHITE)
                                page.render(image, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                scan(image)
                            }
                        }
                    }
                } finally { tmp.delete() }
            }
            return pages.toString()
        } finally { recognizer.close() }
    }
}
