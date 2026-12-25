package com.lunacare.lunacare

import android.content.Context
import android.os.Build
import android.os.Bundle
import android.print.PrintAttributes
import android.print.PrintManager
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Printing for lib/platform/device_native.dart: `print {html}` opens the system's print dialog. */
class MainActivity : FlutterActivity() {
    /** Kept until the next print: the system reads from it while the dialog is open. */
    private var printView: WebView? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // No picture of her pages in the list of recent apps: the system takes it before the app
        // can blank itself. Her own screenshots still work. Android 13 and later.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) setRecentsScreenshotEnabled(false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.lunacare/print").setMethodCallHandler { call, result ->
            val html = call.argument<String>("html")
            if (call.method == "print" && html != null) {
                printHtml(html)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    private fun printHtml(html: String) {
        val view = WebView(this) // Scripts are off unless switched on.
        view.settings.blockNetworkLoads = true
        view.webViewClient = object : WebViewClient() {
            private var shown = false

            override fun onPageFinished(page: WebView, url: String) {
                if (shown) return
                shown = true
                val name = page.title?.takeIf { it.isNotBlank() && it != "about:blank" } ?: "document"
                val manager = getSystemService(Context.PRINT_SERVICE) as PrintManager
                manager.print(name, page.createPrintDocumentAdapter(name), PrintAttributes.Builder().build())
            }
        }
        view.loadDataWithBaseURL(null, html, "text/html", "utf-8", null)
        printView = view
    }
}
