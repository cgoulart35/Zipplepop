package io.github.cgoulart35.zipplepop

import android.content.ActivityNotFoundException
import android.content.Intent
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zipplepop/install")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "info" -> result.success(
                        mapOf(
                            "installer" to installer(),
                            "version" to packageManager.getPackageInfo(packageName, 0).versionName,
                        ),
                    )
                    "openReleases" -> result.success(openReleases())
                    else -> result.notImplemented()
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

    /** The app that installed this one, such as the Play Store, or null if unknown. */
    private fun installer(): String? =
        if (Build.VERSION.SDK_INT >= 30) {
            packageManager.getInstallSourceInfo(packageName).installingPackageName
        } else {
            @Suppress("DEPRECATION")
            packageManager.getInstallerPackageName(packageName)
        }

    /** Opens the browser, so the app itself never needs internet access. */
    private fun openReleases(): Boolean {
        val page = Uri.parse("https://github.com/cgoulart35/Zipplepop/releases/latest")
        return try {
            startActivity(Intent(Intent.ACTION_VIEW, page))
            true
        } catch (_: ActivityNotFoundException) {
            false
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
