package com.rattel.rattel_flutter

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var recorder: AudioRecord? = null
    @Volatile private var recording = false
    private var recordThread: Thread? = null
    private var outFile: File? = null
    private var player: MediaPlayer? = null
    private var channel: MethodChannel? = null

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
                                setOnErrorListener { _, what, extra ->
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
                        player?.stop(); player?.release(); player = null
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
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
        recording = true
        recorder?.startRecording()
        recordThread = thread {
            val pcm = mutableListOf<Byte>()
            val buf = ByteArray(4096)
            while (recording) {
                val n = recorder?.read(buf, 0, buf.size) ?: 0
                if (n > 0) pcm.addAll(buf.take(n))
            }
            writeWav(outFile!!, pcm.toByteArray(), sampleRate)
        }
    }

    private fun stopRecording() {
        recording = false
        recordThread?.join(2000)
        recorder?.stop()
        recorder?.release()
        recorder = null
    }

    private fun writeWav(file: File, pcm: ByteArray, sampleRate: Int) {
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray()); header.putInt(36 + pcm.size)
        header.put("WAVE".toByteArray()); header.put("fmt ".toByteArray())
        header.putInt(16); header.putShort(1); header.putShort(1)
        header.putInt(sampleRate); header.putInt(sampleRate * 2)
        header.putShort(2); header.putShort(16)
        header.put("data".toByteArray()); header.putInt(pcm.size)
        FileOutputStream(file).use { it.write(header.array()); it.write(pcm) }
    }
}
