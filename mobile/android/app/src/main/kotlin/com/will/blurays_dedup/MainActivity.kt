package com.will.blurays_dedup

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BUILD_CONFIG_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getGoogleFastModel" -> result.success(BuildConfig.GOOGLE_FAST_MODEL)
                else -> result.notImplemented()
            }
        }
    }

    companion object {
        private const val BUILD_CONFIG_CHANNEL = "com.will.blurays_dedup/build_config"
    }
}
