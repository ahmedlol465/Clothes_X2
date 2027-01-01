package com.smartwardrobe.smartwardrobe

import android.app.Activity
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Hosts the one platform feature Flutter cannot do alone: dictation.
 *
 * The system recogniser is asked for free-form speech in the device language
 * with language detection and switching allowed, so a sentence can be Arabic,
 * English or a mix of both without the user choosing a language first. The
 * transcript comes back as plain text; the app never asks for microphone
 * permission itself because the recogniser owns that prompt.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "smartwardrobe/speech"
    private val speechRequest = 4711
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listen" -> startListening(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun startListening(result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "The microphone is already listening", null)
            return
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault().toLanguageTag())
            // Ask the recogniser to work out the language and switch mid-sentence
            // where the device supports it (Android 13+).
            putExtra("android.speech.extra.ENABLE_LANGUAGE_DETECTION", true)
            putExtra("android.speech.extra.LANGUAGE_SWITCH_ALLOWED", true)
        }
        // No resolveActivity() check: on Android 11+ package visibility can
        // hide the recogniser from us even when it is installed. Starting the
        // intent and catching the failure is the reliable test.
        pending = result
        try {
            startActivityForResult(intent, speechRequest)
        } catch (e: android.content.ActivityNotFoundException) {
            pending = null
            result.error("unavailable", "This device has no speech recogniser", null)
        } catch (e: Exception) {
            pending = null
            result.error("failed", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != speechRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        pending = null
        if (resultCode != Activity.RESULT_OK) {
            result.success(null)
            return
        }
        val texts = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
        result.success(texts?.firstOrNull())
    }
}
