package com.performanceiq.performance_iq

import android.content.Intent
import android.print.PrintAttributes
import android.print.PrintManager
import android.webkit.WebView
import android.webkit.WebViewClient
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var printView: WebView? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "iq/reports").setMethodCallHandler { call, result ->
            val text = call.arguments as? String
            if (text == null) {
                result.error("invalid", "Report required", null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "Share" -> {
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    startActivity(Intent.createChooser(send, "Share analysis"))
                    result.success(null)
                }
                "PDF" -> {
                    val view = WebView(this)
                    printView = view
                    view.webViewClient = object : WebViewClient() {
                        override fun onPageFinished(v: WebView, url: String) {
                            val manager = getSystemService(PRINT_SERVICE) as PrintManager
                            manager.print("PerformanceIQ", v.createPrintDocumentAdapter("PerformanceIQ"),
                                PrintAttributes.Builder().build())
                        }
                    }
                    view.loadDataWithBaseURL(null, "<h1>PerformanceIQ</h1><pre style='white-space:pre-wrap'>" +
                        TextUtils.htmlEncode(text) + "</pre>", "text/html", "UTF-8", null)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
    override fun onDestroy() {
        printView?.destroy()
        super.onDestroy()
    }
}
