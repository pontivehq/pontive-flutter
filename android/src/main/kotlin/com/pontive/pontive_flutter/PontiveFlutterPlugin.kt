package com.pontive.pontive_flutter

import io.flutter.embedding.engine.plugins.FlutterPlugin

/** PontiveFlutterPlugin */
class PontiveFlutterPlugin :
    FlutterPlugin,
    PontiveFlutterPluginApi {
    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        PontiveFlutterPluginApi.setUp(flutterPluginBinding.binaryMessenger, this)
    }

    override fun getPlatformVersion(): String = "Android ${android.os.Build.VERSION.RELEASE}"

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        PontiveFlutterPluginApi.setUp(binding.binaryMessenger, null)
    }
}
