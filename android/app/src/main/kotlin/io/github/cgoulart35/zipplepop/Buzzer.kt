package io.github.cgoulart35.zipplepop

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.VibrationEffect.Composition
import android.os.Vibrator
import android.os.VibratorManager

/** Plays short vibrations at a chosen strength, as crisply as the phone allows. */
class Buzzer(context: Context) {
    private val vibrator: Vibrator? =
        if (Build.VERSION.SDK_INT >= 31) {
            context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Vibrator::class.java)
        }

    private class Kind(val primitive: Int, val scale: Float, val millis: Long, val amplitude: Int)

    private fun kind(name: String) = when (name) {
        "tick" -> Kind(Composition.PRIMITIVE_TICK, .6f, 8, 90)
        "light" -> Kind(Composition.PRIMITIVE_TICK, 1f, 12, 140)
        "medium" -> Kind(Composition.PRIMITIVE_CLICK, .75f, 18, 195)
        else -> Kind(Composition.PRIMITIVE_CLICK, 1f, 28, 255)
    }

    fun play(name: String, strength: Float) {
        val vibrator = vibrator ?: return
        if (strength <= 0 || !vibrator.hasVibrator()) return
        val kind = kind(name)
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION")
            vibrator.vibrate((kind.millis * strength).toLong().coerceAtLeast(4), audioTouch)
            return
        }
        val effect = when {
            Build.VERSION.SDK_INT >= 30 && vibrator.areAllPrimitivesSupported(kind.primitive) ->
                VibrationEffect.startComposition()
                    .addPrimitive(kind.primitive, (kind.scale * strength).coerceIn(.05f, 1f))
                    .compose()
            vibrator.hasAmplitudeControl() ->
                VibrationEffect.createOneShot(
                    kind.millis,
                    (kind.amplitude * strength).toInt().coerceIn(1, 255),
                )
            // On or off is all this motor can do, so stronger means longer.
            else -> VibrationEffect.createOneShot(
                (kind.millis * (.5f + strength)).toLong(),
                VibrationEffect.DEFAULT_AMPLITUDE,
            )
        }
        // Marked as touch feedback, so the phone's own vibration settings apply.
        if (Build.VERSION.SDK_INT >= 33) {
            vibrator.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH),
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(effect, audioTouch)
        }
    }

    private val audioTouch = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
        .build()
}
