package com.estudio.dia100

import android.annotation.SuppressLint
import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.util.Base64
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.webkit.ConsoleMessage
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import com.k2fsa.sherpa.onnx.OfflineTts
import com.k2fsa.sherpa.onnx.OfflineTtsConfig
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.OutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors

/** Uma tela só: o estúdio (HTML/JS/Python) num WebView, servido dos assets em https://appassets.androidplatform.net/.
 *  A narração usa a voz Piper "Faber" nativa (sherpa-onnx) e o vídeo pronto é salvo em Filmes/Estudio. */
class MainActivity : Activity() {
    private lateinit var web: WebView
    private val fila = Executors.newSingleThreadExecutor()
    private var tts: OfflineTts? = null

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        web = WebView(this)
        // o app desenhava por baixo da barra de status/teclado: aplica as margens do sistema
        val raiz = FrameLayout(this)
        raiz.setBackgroundColor(0xFF14111C.toInt())
        raiz.addView(web, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        raiz.setOnApplyWindowInsetsListener { v, ins ->
            if (Build.VERSION.SDK_INT >= 30) {
                val b = ins.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.ime())
                v.setPadding(b.left, b.top, b.right, b.bottom)
            } else {
                @Suppress("DEPRECATION")
                v.setPadding(ins.systemWindowInsetLeft, ins.systemWindowInsetTop, ins.systemWindowInsetRight, ins.systemWindowInsetBottom)
            }
            ins
        }
        setContentView(raiz)
        with(web.settings) {
            javaScriptEnabled = true
            domStorageEnabled = true
            databaseEnabled = true
            mediaPlaybackRequiresUserGesture = false
            allowFileAccess = false
            allowContentAccess = false
        }
        web.webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(view: WebView, req: WebResourceRequest): WebResourceResponse? {
                val u = req.url
                if (u.host != HOST) return null
                return asset(u.path ?: "/")
            }
            override fun shouldOverrideUrlLoading(view: WebView, req: WebResourceRequest): Boolean {
                if (req.url.host == HOST) return false
                startActivity(Intent(Intent.ACTION_VIEW, req.url)); return true
            }
        }
        web.webChromeClient = object : WebChromeClient() {
            override fun onConsoleMessage(m: ConsoleMessage): Boolean {
                android.util.Log.i("Estudio", "${m.message()} (${m.sourceId()}:${m.lineNumber()})"); return true
            }
        }
        web.addJavascriptInterface(Ponte(), "AndroidApp")
        if (savedInstanceState != null) web.restoreState(savedInstanceState)
        else web.loadUrl("https://$HOST/index.html")
    }

    override fun onSaveInstanceState(out: Bundle) { super.onSaveInstanceState(out); web.saveState(out) }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        web.evaluateJavascript("(document.getElementById('proj')&&!document.getElementById('proj').classList.contains('hidden'))?(home(),1):0") {
            if (it == "0") super.onBackPressed()
        }
    }

    private fun asset(path: String): WebResourceResponse {
        val p = path.trimStart('/').ifEmpty { "index.html" }
        val mime = when (p.substringAfterLast('.', "").lowercase()) {
            "html" -> "text/html"; "js", "mjs" -> "text/javascript"; "json" -> "application/json"
            "wasm" -> "application/wasm"; "css" -> "text/css"; "png" -> "image/png"; "jpg" -> "image/jpeg"
            "wav" -> "audio/wav"; "otf" -> "font/otf"; "ttf" -> "font/ttf"; "zip" -> "application/zip"
            else -> "application/octet-stream"
        }
        return try {
            WebResourceResponse(mime, if (mime.startsWith("text") || mime.endsWith("json")) "utf-8" else null, assets.open("www/$p"))
                .apply { responseHeaders = mapOf("Access-Control-Allow-Origin" to "*", "Cache-Control" to "no-cache") }
        } catch (e: Exception) {
            WebResourceResponse("text/plain", "utf-8", 404, "Not Found", emptyMap(), "nao encontrado".byteInputStream())
        }
    }

    // ---------------- voz nativa ----------------
    private fun copiarAssets(dir: String, destino: File) {
        val itens = assets.list(dir) ?: return
        if (itens.isEmpty()) {
            destino.parentFile?.mkdirs()
            assets.open(dir).use { i -> destino.outputStream().use { o -> i.copyTo(o) } }
            return
        }
        destino.mkdirs()
        for (n in itens) copiarAssets("$dir/$n", File(destino, n))
    }

    private fun motorVoz(): OfflineTts {
        tts?.let { return it }
        val base = File(filesDir, "voz-v1/$VOZ")
        if (!File(base, "pronto").exists()) {
            base.deleteRecursively()
            copiarAssets("voz/$VOZ", base)
            File(base, "pronto").writeText("ok")
        }
        val vits = OfflineTtsVitsModelConfig()
        vits.model = File(base, "pt_BR-faber-medium.onnx").absolutePath
        vits.tokens = File(base, "tokens.txt").absolutePath
        vits.dataDir = File(base, "espeak-ng-data").absolutePath
        vits.lengthScale = 1.06f
        val model = OfflineTtsModelConfig()
        model.vits = vits
        model.numThreads = 4
        val cfg = OfflineTtsConfig()
        cfg.model = model
        return OfflineTts(null, cfg).also { tts = it }
    }

    private fun wav(s: FloatArray, sr: Int): ByteArray {
        val b = ByteBuffer.allocate(44 + s.size * 2).order(ByteOrder.LITTLE_ENDIAN)
        b.put("RIFF".toByteArray()); b.putInt(36 + s.size * 2); b.put("WAVEfmt ".toByteArray())
        b.putInt(16); b.putShort(1); b.putShort(1); b.putInt(sr); b.putInt(sr * 2); b.putShort(2); b.putShort(16)
        b.put("data".toByteArray()); b.putInt(s.size * 2)
        for (x in s) b.putShort((x.coerceIn(-1f, 1f) * 32767).toInt().toShort())
        return b.array()
    }

    private fun js(code: String) = runOnUiThread { web.evaluateJavascript(code, null) }

    // ---------------- salvar vídeo na galeria ----------------
    private val saidas = HashMap<String, Pair<Uri, OutputStream>>()

    inner class Ponte {
        // copiar/colar nativo: o menu de segurar do WebView não aparecia direito
        @JavascriptInterface
        fun colar(): String {
            val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            return cm.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.coerceToText(this@MainActivity)?.toString() ?: ""
        }

        @JavascriptInterface
        fun copiar(texto: String) {
            val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            cm.setPrimaryClip(ClipData.newPlainText("estudio", texto))
        }

        @JavascriptInterface
        fun falar(id: String, texto: String) {
            fila.execute {
                try {
                    val a = motorVoz().generate(texto, 0, 1.0f)
                    val b64 = Base64.encodeToString(wav(a.samples, a.sampleRate), Base64.NO_WRAP)
                    js("window.__vozNativa(${q(id)}, '$b64', null)")
                } catch (e: Throwable) {
                    js("window.__vozNativa(${q(id)}, null, ${q(e.toString())})")
                }
            }
        }

        @JavascriptInterface
        fun inicio(nome: String): String {
            val cv = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, nome)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                if (Build.VERSION.SDK_INT >= 29) {
                    put(MediaStore.Video.Media.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/Estudio")
                    put(MediaStore.Video.Media.IS_PENDING, 1)
                }
            }
            val uri = contentResolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, cv)!!
            val tok = System.nanoTime().toString()
            saidas[tok] = uri to contentResolver.openOutputStream(uri)!!
            return tok
        }

        @JavascriptInterface
        fun pedaco(tok: String, b64: String) {
            saidas[tok]?.second?.write(Base64.decode(b64, Base64.DEFAULT))
        }

        @JavascriptInterface
        fun fim(tok: String) {
            val (uri, out) = saidas.remove(tok) ?: return
            out.close()
            if (Build.VERSION.SDK_INT >= 29) {
                contentResolver.update(uri, ContentValues().apply { put(MediaStore.Video.Media.IS_PENDING, 0) }, null, null)
            }
            runOnUiThread {
                val share = Intent(Intent.ACTION_SEND).apply {
                    type = "video/mp4"; putExtra(Intent.EXTRA_STREAM, uri); addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                startActivity(Intent.createChooser(share, "Compartilhar vídeo"))
            }
        }
    }

    private fun q(s: String) = "'" + s.replace("\\", "\\\\").replace("'", "\\'").replace("\n", " ") + "'"

    companion object {
        const val HOST = "appassets.androidplatform.net"
        const val VOZ = "vits-piper-pt_BR-faber-medium"
    }
}
