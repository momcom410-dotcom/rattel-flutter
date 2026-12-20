package com.rattel.rattel_flutter

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private var recorder: AudioRecord? = null
    @Volatile private var recording = false
    private var recordThread: Thread? = null
    private var outFile: File? = null
    private var player: MediaPlayer? = null
    private var channel: MethodChannel? = null
    private val pcmLock = Any()
    private var pcm = ByteArrayOutputStream()
    private var speech: SpeechRecognizer? = null
    @Volatile private var liveWanted = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rattel/mic")
        channel!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val path = call.argument<String>("path")!!
                    if (ActivityCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                        != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), 1)
                        result.error("no_permission", "mic permission requested", null)
                    } else {
                        startRecording(path)
                        result.success(true)
                    }
                }
                "stop" -> {
                    stopRecording()
                    result.success(outFile?.absolutePath)
                }
                "snapshot" -> {
                    val path = call.argument<String>("path")!!
                    val bytes = synchronized(pcmLock) { pcm.toByteArray() }
                    writeWav(File(path), bytes, 16000)
                    result.success(bytes.size / 2 * 1000 / 16000)
                }
                "liveAvailable" -> {
                    result.success(SpeechRecognizer.isRecognitionAvailable(this))
                }
                "liveStart" -> {
                    if (ActivityCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                        != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), 1)
                        result.error("no_permission", "mic permission requested", null)
                    } else if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                        result.error("unavailable", "speech recognition not available", null)
                    } else {
                        liveWanted = true
                        startLive()
                        result.success(true)
                    }
                }
                "liveStop" -> {
                    liveWanted = false
                    try { speech?.stopListening() } catch (_: Exception) {}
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

    // Live layer: Android SpeechRecognizer partial results stream to Dart
    // so each correctly-read word appears instantly, Tarteel-style.
    // It never marks errors; final scoring is the offline whisper pass
    // (or this transcript if whisper heard nothing), biased to the user.
    private fun startLive() {
        runOnUiThread {
            try {
                if (speech == null) {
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
                            if (liveWanted) restartLiveSoon()
                        }
                        override fun onError(error: Int) {
                            channel?.invokeMethod("liveError", error)
                            if (liveWanted &&
                                error != SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS &&
                                error != SpeechRecognizer.ERROR_CLIENT) {
                                restartLiveSoon()
                            }
                        }
                        override fun onReadyForSpeech(params: Bundle?) {}
                        override fun onBeginningOfSpeech() {}
                        override fun onRmsChanged(rmsdB: Float) {}
                        override fun onBufferReceived(buffer: ByteArray?) {}
                        override fun onEndOfSpeech() {}
                        override fun onEvent(eventType: Int, params: Bundle?) {}
                    })
                }
                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-EG")
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "ar-EG")
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 2500L)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 2500L)
                }
                speech?.startListening(intent)
            } catch (e: Exception) {
                channel?.invokeMethod("liveError", -1)
            }
        }
    }

    private fun restartLiveSoon() {
        Thread {
            Thread.sleep(350)
            if (liveWanted) startLive()
        }.start()
    }

    private fun startRecording(path: String) {
        val sampleRate = 16000
        val minBuf = AudioRecord.getMinBufferSize(
            sampleRate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        recorder = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION, sampleRate,
            AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
            maxOf(minBuf, sampleRate * 2))
        outFile = File(path)
        synchronized(pcmLock) { pcm = ByteArrayOutputStream() }
        recording = true
        recorder?.startRecording()
        recordThread = thread {
            val buf = ByteArray(4096)
            var speechStarted = false
            var silenceMs = 0L
            var totalMs = 0L
            var lastLevelAt = 0L
            while (recording) {
                val n = recorder?.read(buf, 0, buf.size) ?: 0
                if (n <= 0) continue
                synchronized(pcmLock) { pcm.write(buf, 0, n) }
                var sum = 0.0
                var i = 0
                while (i + 1 < n) {
                    val s = ((buf[i + 1].toInt() shl 8) or (buf[i].toInt() and 0xFF)) / 32768.0
                    sum += s * s
                    i += 2
                }
                val samples = n / 2
                val rms = if (samples > 0) sqrt(sum / samples) else 0.0
                val chunkMs = samples * 1000L / sampleRate
                totalMs += chunkMs
                if (rms > 0.035) {
                    speechStarted = true
                    silenceMs = 0
                } else if (speechStarted) {
                    silenceMs += chunkMs
                }
                if (totalMs - lastLevelAt >= 100) {
                    lastLevelAt = totalMs
                    val level = rms
                    runOnUiThread { channel?.invokeMethod("level", level) }
                }
                if ((speechStarted && silenceMs >= 1300) || totalMs >= 90000) {
                    recording = false
                    val bytes = synchronized(pcmLock) { pcm.toByteArray() }
                    writeWav(outFile!!, bytes, sampleRate)
                    try { recorder?.stop() } catch (_: Exception) {}
                    recorder?.release()
                    recorder = null
                    runOnUiThread { channel?.invokeMethod("autoStopped", null) }
                    break
                }
            }
        }
    }

    private fun stopRecording() {
        if (!recording && recorder == null) return
        recording = false
        recordThread?.join(2000)
        val bytes = synchronized(pcmLock) { pcm.toByteArray() }
        outFile?.let { writeWav(it, bytes, 16000) }
        try { recorder?.stop() } catch (_: Exception) {}
        recorder?.release()
        recorder = null
    }

    private fun writeWav(file: File, pcmBytes: ByteArray, sampleRate: Int) {
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray()); header.putInt(36 + pcmBytes.size)
        header.put("WAVE".toByteArray()); header.put("fmt ".toByteArray())
        header.putInt(16); header.putShort(1); header.putShort(1)
        header.putInt(sampleRate); header.putInt(sampleRate * 2)
        header.putShort(2); header.putShort(16)
        header.put("data".toByteArray()); header.putInt(pcmBytes.size)
        FileOutputStream(file).use { it.write(header.array()); it.write(pcmBytes) }
    }
}
