package com.soundlight.soundlight

import android.os.Handler
import android.os.Looper
import com.ryanheise.audioservice.AudioServiceActivity
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : AudioServiceActivity() {
    private val channelName = "soundlight/ytdlp"
    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    @Volatile private var ready = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel = ch

        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "init" -> {
                    thread {
                        try {
                            if (!ready) {
                                YoutubeDL.getInstance().init(application)
                                FFmpeg.getInstance().init(application)
                                ready = true
                            }
                            main.post { result.success(true) }
                        } catch (e: Exception) {
                            main.post { result.error("INIT", e.message ?: e.toString(), null) }
                        }
                    }
                }

                "download" -> {
                    val url = call.argument<String>("url") ?: ""
                    val isVideo = call.argument<Boolean>("isVideo") ?: false
                    val outDir = call.argument<String>("outDir") ?: ""
                    val prefix = call.argument<String>("prefix") ?: ""

                    thread {
                        try {
                            val req = YoutubeDLRequest(url)
                            req.addOption("--no-playlist")
                            req.addOption("--restrict-filenames")
                            req.addOption("-o", "$outDir/${prefix}_%(title).80s.%(ext)s")

                            if (isVideo) {
                                req.addOption("-f", "b[ext=mp4]/bv*[ext=mp4]+ba[ext=m4a]/b")
                                req.addOption("--merge-output-format", "mp4")
                            } else {
                                req.addOption("-x")
                                req.addOption("--audio-format", "mp3")
                                req.addOption("--audio-quality", "0")
                            }

                            YoutubeDL.getInstance().execute(req, prefix) { progress, _, _ ->
                                main.post {
                                    channel?.invokeMethod(
                                        "progress",
                                        mapOf("prefix" to prefix, "value" to (progress / 100.0))
                                    )
                                }
                            }

                            val out = File(outDir).listFiles()
                                ?.filter {
                                    it.name.startsWith("${prefix}_") &&
                                        !it.name.endsWith(".part") &&
                                        !it.name.endsWith(".ytdl")
                                }
                                ?.maxByOrNull { it.lastModified() }

                            if (out == null) {
                                main.post { result.error("NOFILE", "yt-dlp terminou mas nenhum arquivo foi gerado", null) }
                            } else {
                                main.post { result.success(out.absolutePath) }
                            }
                        } catch (e: Exception) {
                            main.post { result.error("DL", e.message ?: e.toString(), null) }
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}
