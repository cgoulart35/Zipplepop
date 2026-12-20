package io.github.cgoulart35.zipplepop

import android.hardware.display.DisplayManager
import android.view.Display
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Sensors report in device axes, so toys need to know how the screen is turned.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zipplepop/display")
            .setMethodCallHandler { call, result ->
                if (call.method == "pocket") {
                    setPocketMode(call.arguments == true)
                    result.success(null)
                } else if (call.method == "rotation") {
                    val displays = getSystemService(DisplayManager::class.java)
                    result.success(displays.getDisplay(Display.DEFAULT_DISPLAY)?.rotation ?: 0)
                } else {
                    result.notImplemented()
                }
            }

        val buzzer = Buzzer(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zipplepop/buzz")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val strength = call.argument<Double>("strength") ?: 0.0
                    buzzer.play(call.argument<String>("kind") ?: "", strength.toFloat())
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /** Keeps the screen on, but as dim as it goes. Only affects this app's window. */
    private fun setPocketMode(on: Boolean) {
        val keepOn = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (on) window.addFlags(keepOn) else window.clearFlags(keepOn)
        window.attributes = window.attributes.apply {
            screenBrightness =
                if (on) {
                    0.01f
                } else {
                    WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                }
        }
    }
}
