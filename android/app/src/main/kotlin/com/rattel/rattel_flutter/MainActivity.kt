package com.rattel.rattel_flutter

import android.Manifest
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null
    private var channel: MethodChannel? = null
    private var speech: SpeechRecognizer? = null
    @Volatile private var liveWanted = false
    private var permResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rattel/mic")
        channel!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPermission" -> {
                    result.success(ActivityCompat.checkSelfPermission(
                        this, Manifest.permission.RECORD_AUDIO) ==
                        PackageManager.PERMISSION_GRANTED)
                }
                "requestPermission" -> {
                    if (ActivityCompat.checkSelfPermission(
                            this, Manifest.permission.RECORD_AUDIO) ==
                        PackageManager.PERMISSION_GRANTED) {
                        result.success(true)
                    } else {
                        permResult = result
                        ActivityCompat.requestPermissions(
                            this, arrayOf(Manifest.permission.RECORD_AUDIO), 41)
                    }
                }
                "diagInfo" -> result.success(diagInfo())
                "openAppSettings" -> {
                    try {
                        startActivity(Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("settings_error", e.message, null)
                    }
                }
                "openGoogleAppSettings" -> {
                    try {
                        startActivity(Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:com.google.android.googlequicksearchbox"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("settings_error", e.message, null)
                    }
                }
                "liveAvailable" -> {
                    result.success(SpeechRecognizer.isRecognitionAvailable(this))
                }
                "liveStart" -> {
                    val lang = call.argument<String>("lang") ?: "ar-EG"
                    if (ActivityCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                        != PackageManager.PERMISSION_GRANTED) {
                        result.error("no_permission", "mic permission not granted", null)
                    } else if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                        result.error("unavailable", "speech recognition not available", null)
                    } else {
                        liveWanted = true
                        startLive(lang)
                        result.success(true)
                    }
                }
                "liveStop" -> {
                    liveWanted = false
                    runOnUiThread {
                        try { speech?.stopListening() } catch (_: Exception) {}
                    }
                    result.success(true)
                }
                "liveCancel" -> {
                    liveWanted = false
                    runOnUiThread {
                        try { speech?.cancel() } catch (_: Exception) {}
                        try { speech?.destroy() } catch (_: Exception) {}
                        speech = null
                    }
                    result.success(true)
                }
                "playAudio" -> {
                    val url = call.argument<String>("url")!!
                    try {
                        player?.release()
                        player = MediaPlayer().apply {
                            setDataSource(url)
                            setOnPreparedListener { it.start() }
                            setOnCompletionListener {
                                channel?.invokeMethod("audioCompleted", null)
                            }
                            setOnErrorListener { _, _, _ ->
                                channel?.invokeMethod("audioCompleted", null)
                                true
                            }
                            prepareAsync()
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("audio_error", e.message, null)
                    }
                }
                "pauseAudio" -> { player?.pause(); result.success(true) }
                "resumeAudio" -> { player?.start(); result.success(true) }
                "stopAudio" -> {
                    try { player?.stop() } catch (_: Exception) {}
                    player?.release(); player = null
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 41) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            permResult?.success(granted)
            permResult = null
        }
    }

    private fun diagInfo(): Map<String, Any?> {
        val perm = ActivityCompat.checkSelfPermission(
            this, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        val srAvailable = try {
            SpeechRecognizer.isRecognitionAvailable(this)
        } catch (_: Exception) { false }
        var serviceName = ""
        var servicePkg = ""
        try {
            val intent = Intent("android.speech.RecognitionService")
            val services = packageManager.queryIntentServices(intent, 0)
            if (services.isNotEmpty()) {
                val si = services[0].serviceInfo
                servicePkg = si.packageName
                serviceName = si.loadLabel(packageManager).toString()
            }
        } catch (_: Exception) {}
        var googleEnabled = false
        var googleInstalled = false
        try {
            val ai = packageManager.getApplicationInfo(
                "com.google.android.googlequicksearchbox", 0)
            googleInstalled = true
            googleEnabled = ai.enabled
        } catch (_: Exception) {}
        var online = false
        try {
            val cm = getSystemService(ConnectivityManager::class.java)
            val net = cm?.activeNetwork
            val caps = if (net != null) cm.getNetworkCapabilities(net) else null
            online = caps?.hasCapability(
                NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
        } catch (_: Exception) {}
        return mapOf(
            "permission" to perm,
            "srAvailable" to srAvailable,
            "serviceName" to serviceName,
            "servicePackage" to servicePkg,
            "googleInstalled" to googleInstalled,
            "googleEnabled" to googleEnabled,
            "online" to online,
            "androidVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT
        )
    }

    // Live layer: Android SpeechRecognizer partial results stream to Dart
    // so each correctly-read word appears instantly, Tarteel-style.
    // It never marks errors; final scoring is the offline whisper pass
    // (or this transcript if whisper heard nothing), biased to the user.
    private fun startLive(lang: String) {
        // SpeechRecognizer must be created/used on the main thread, and a
        // fresh recognizer per session avoids RECOGNIZER_BUSY loops.
        // Dart owns the restart policy; Kotlin only reports events.
        runOnUiThread {
            try {
                try { speech?.cancel() } catch (_: Exception) {}
                try { speech?.destroy() } catch (_: Exception) {}
                speech = SpeechRecognizer.createSpeechRecognizer(this)
                speech?.setRecognitionListener(object : RecognitionListener {
                    override fun onPartialResults(partialResults: Bundle?) {
                        val texts = partialResults
                            ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val text = texts?.firstOrNull() ?: return
                        channel?.invokeMethod("livePartial", text)
                    }
                    override fun onResults(results: Bundle?) {
                        val texts = results
                            ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val text = texts?.firstOrNull() ?: ""
                        channel?.invokeMethod("liveFinal", text)
                    }
                    override fun onError(error: Int) {
                        channel?.invokeMethod("liveError", error)
                    }
                    override fun onReadyForSpeech(params: Bundle?) {
                        channel?.invokeMethod("liveReady", null)
                    }
                    override fun onBeginningOfSpeech() {
                        channel?.invokeMethod("liveSpeech", null)
                    }
                    override fun onRmsChanged(rmsdB: Float) {
                        val level = ((rmsdB + 2f) / 12f).coerceIn(0f, 1f) * 0.6
                        channel?.invokeMethod("level", level.toDouble())
                    }
                    override fun onBufferReceived(buffer: ByteArray?) {}
                    override fun onEndOfSpeech() {
                        channel?.invokeMethod("liveEndSpeech", null)
                    }
                    override fun onEvent(eventType: Int, params: Bundle?) {}
                })
                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, lang)
                    putExtra(RecognizerIntent.EXTRA_ONLY_RETURN_LANGUAGE_PREFERENCE, true)
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                    putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, false)
                    putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 3000L)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 3000L)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 5000L)
                }
                speech?.startListening(intent)
            } catch (e: Exception) {
                channel?.invokeMethod("liveError", -1)
            }
        }
    }

}
