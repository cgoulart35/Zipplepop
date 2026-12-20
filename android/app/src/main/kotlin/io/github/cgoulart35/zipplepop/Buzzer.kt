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

    /** [scale] is for the phone's own crisp click, [millis] and [amplitude] for a plain buzz. */
    private class Kind(val scale: Float, val millis: Int, val amplitude: Int)

    private fun kind(name: String) = when (name) {
        "tick" -> Kind(.55f, 12, 170)
        "light" -> Kind(.75f, 18, 205)
        "medium" -> Kind(.95f, 28, 240)
        else -> Kind(1f, 45, 255)
    }

    fun play(name: String, strength: Float) {
        val vibrator = vibrator ?: return
        if (strength <= 0 || !vibrator.hasVibrator()) return
        val kind = kind(name)
        val millis = (kind.millis * strength).toLong().coerceAtLeast(8)
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION")
            vibrator.vibrate(millis, gameSound)
            return
        }
        val click = Composition.PRIMITIVE_CLICK
        val effect = when {
            // Crisp clicks are short, so the stronger levels use a longer buzz instead.
            strength < 1 && Build.VERSION.SDK_INT >= 30 &&
                vibrator.areAllPrimitivesSupported(click) ->
                VibrationEffect.startComposition()
                    .addPrimitive(click, (kind.scale * strength).coerceIn(.05f, 1f))
                    .compose()
            vibrator.hasAmplitudeControl() ->
                VibrationEffect.createOneShot(
                    millis,
                    (kind.amplitude * strength).toInt().coerceIn(1, 255),
                )
            // On or off is all this motor can do, so stronger only means longer.
            else -> VibrationEffect.createOneShot(millis, VibrationEffect.DEFAULT_AMPLITUDE)
        }
        // Marked as a game's vibration. Phones turn typing and touch feedback down low.
        if (Build.VERSION.SDK_INT >= 33) {
            vibrator.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_MEDIA),
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(effect, gameSound)
        }
    }

    private val gameSound = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_GAME)
        .build()
}
