package io.github.cfyz1297.freehand

import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import org.json.JSONObject
import java.io.File
import java.io.InputStream
import java.net.URI
import java.net.URLDecoder
import java.util.ArrayDeque
import java.util.concurrent.CopyOnWriteArraySet
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Owns the one embedded Freehand server: install state, the PRoot process, its logs and
 * the loopback address the Flutter UI talks to.
 */
class RuntimeController private constructor(private val app: Context) {
    enum class Phase(val wire: String) {
        NOT_INSTALLED("notInstalled"), INSTALLING("installing"), INSTALLED("installed"),
        STARTING("starting"), RUNNING("running"), STOPPING("stopping"), ERROR("error"),
    }

    fun interface Sink { fun emit(event: Map<String, Any?>) }

    companion object {
        private const val TAG = "FreehandRuntime"
        @Volatile private var instance: RuntimeController? = null
        fun get(context: Context): RuntimeController =
            instance ?: synchronized(this) {
                instance ?: RuntimeController(context.applicationContext).also { instance = it }
            }
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor { runnable -> Thread(runnable, "freehand-runtime") }
    private val sinks = CopyOnWriteArraySet<Sink>()
    private val lock = Any()
    private val logs = ArrayDeque<String>()
    private val logFile = File(app.filesDir, "runtime/freehand.log")
    private val installer = RuntimeInstaller(app)
    private val prefs = app.getSharedPreferences("freehand", Context.MODE_PRIVATE)

    @Volatile private var phase: Phase = if (installer.isInstalled()) Phase.INSTALLED else Phase.NOT_INSTALLED
    @Volatile private var progress: Double = 0.0
    @Volatile private var message: String = ""
    @Volatile private var url: String? = null
    @Volatile private var token: String? = null
    @Volatile private var version: String = ""
    @Volatile private var error: String? = null
    @Volatile private var stopping = false
    @Volatile private var currentLaunchMode = 0
    @Volatile private var process: Process? = null
    private var stderrTail = ArrayDeque<String>()
    private var loggedStep = -1

    init {
        runCatching { version = installer.manifest().freehand }.onFailure { Log.w(TAG, "manifest: ${it.message}") }
        // A previous app process can be killed during the long unpack. Leave a durable error instead of
        // silently falling back to the onboarding button with an empty in-memory log.
        if (prefs.getBoolean("install_in_progress", false) && !installer.isInstalled()) {
            error = "The first-time setup was interrupted. Tap Try again; the log below shows where it stopped."
        } else {
            error = prefs.getString("last_error", null)
        }
    }

    val installed: Boolean get() = installer.isInstalled()

    fun statusMap(): Map<String, Any?> = mapOf(
        "type" to "status",
        "phase" to phase.wire,
        "progress" to progress,
        "message" to message,
        "url" to url,
        "token" to token,
        "version" to version,
        "error" to error,
        "installed" to installed,
    )

    fun addSink(sink: Sink) {
        sinks.add(sink)
        sink.emit(statusMap())
    }

    fun removeSink(sink: Sink) {
        sinks.remove(sink)
    }

    private fun emit() {
        val payload = statusMap()
        main.post { for (sink in sinks) runCatching { sink.emit(payload) } }
    }

    private fun setPhase(next: Phase, note: String = "", failure: String? = null) {
        phase = next
        if (note.isNotEmpty()) message = note
        error = failure
        emit()
    }

    private fun setProgress(value: Double, note: String) {
        progress = value.coerceIn(0.0, 1.0)
        message = note
        val step = (progress * 20).toInt()
        if (step != loggedStep) {
            loggedStep = step
            log("install ${step * 5}% · $note", "system")
        }
        emit()
    }

    fun installAsync(done: (Map<String, Any?>) -> Unit) {
        worker.execute {
            prefs.edit().putBoolean("install_in_progress", true).apply()
            try {
                installBlocking()
                prefs.edit().putBoolean("install_in_progress", false).remove("last_error").apply()
            } catch (e: Throwable) {
                Log.e(TAG, "install failed", e)
                error = e.message ?: e.toString()
                prefs.edit().putString("last_error", error).putBoolean("install_in_progress", true).apply()
                phase = Phase.ERROR
                emit()
            }
            main.post { done(statusMap()) }
        }
    }

    private fun installBlocking() {
        if (installer.isInstalled()) {
            prefs.edit().putBoolean("install_in_progress", false).remove("last_error").apply()
            progress = 1.0
            setPhase(Phase.INSTALLED, "Freehand is installed")
            return
        }
        setPhase(Phase.INSTALLING, "Preparing the Linux environment")
        RuntimeService.start(app)
        val result = try {
            installer.ensureInstalled { value, note -> setProgress(value, note) }
        } catch (e: Exception) {
            RuntimeService.stop(app)
            throw e
        }
        version = result.manifest.freehand
        setPhase(Phase.INSTALLED, "Freehand is ready")
    }

    fun startAsync(done: (Map<String, Any?>) -> Unit) {
        worker.execute {
            try {
                startBlocking()
            } catch (e: Throwable) {
                Log.e(TAG, "start failed", e)
                error = e.message ?: e.toString()
                prefs.edit().putString("last_error", error).apply()
                phase = Phase.ERROR
                val next = (currentLaunchMode + 1) % 4
                prefs.edit().putInt("launch_mode", next).remove("launch_mode_ok").apply()
                currentLaunchMode = next
                stopProcessQuietly()
                RuntimeService.stop(app)
                emit()
            }
            main.post { done(statusMap()) }
        }
    }

    private fun startBlocking() {
        synchronized(lock) {
            val running = process?.isAlive == true && phase == Phase.RUNNING
            if (running) return
            stopping = false
            error = null
            if (!installer.isInstalled()) installBlocking()
            val manifest = installer.manifest()
            version = manifest.freehand
            setPhase(Phase.STARTING, "Starting Freehand")
            val rootfs = File(app.filesDir, "runtime/rootfs")
            val prootDir = File(app.filesDir, "runtime/proot")
            val home = installer.home
            home.mkdirs()
            installer.workspace.mkdirs()
            File(home, ".freehand").mkdirs()
            installer.writeResolvConf(dnsServers())

            // Four launch paths, tried in order across retries: app-data or native libraries, each
            // executed directly or through Android's linker. Some ROMs allow only one combination.
            installer.installProot()
            currentLaunchMode = prefs.getInt("launch_mode_ok", -1).takeIf { it in 0..3 }
                ?: (prefs.getInt("launch_mode", 1) % 4)
            val native = File(app.applicationInfo.nativeLibraryDir)
            val appProot = File(prootDir, "proot").takeIf { it.isFile }
            val appLoader = File(prootDir, "loader").takeIf { it.isFile }
            val nativeProot = File(native, "libproot.so").takeIf { it.isFile }
            val nativeLoader = File(native, "libproot-loader.so").takeIf { it.isFile }
            val wantsNative = currentLaunchMode >= 2
            val useNative = (wantsNative && nativeProot != null && nativeLoader != null) || appProot == null
            val proot = if (useNative) nativeProot else appProot
            val loader = if (useNative) nativeLoader else appLoader
            if (proot == null || loader == null) {
                throw IllegalStateException("The PRoot binaries are missing from this build.")
            }
            val libDir = if (useNative) native else prootDir
            val useLinker = currentLaunchMode % 2 == 0
            val linker = File("/system/bin/linker64").takeIf { it.isFile }
            log("launch mode $currentLaunchMode (${if (useNative) "native" else "app-data"}, ${if (useLinker) "linker" else "direct"})", "system")
            val command = mutableListOf<String>()
            if (useLinker && linker != null) {
                command.add(linker.absolutePath)
                command.add(proot.absolutePath)
            } else {
                command.add(proot.absolutePath)
            }
            command.addAll(listOf(
                "--link2symlink",
                "-0",
                "--kill-on-exit",
                "-r", rootfs.absolutePath,
                "-b", "/dev",
                "-b", "/proc",
                "-b", "/sys",
                "-b", "${home.absolutePath}:/root",
                "-w", "/root/workspace",
                "/usr/bin/env", "-i",
                "HOME=/root",
                "PATH=/opt/python/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
                "LANG=C.UTF-8",
                "LC_ALL=C.UTF-8",
                "TERM=xterm-256color",
                "SHELL=/bin/bash",
                "USER=root",
                "LOGNAME=root",
                "PYTHONPATH=/opt/freehand:/opt/freehand/deps",
                "PYTHONUNBUFFERED=1",
                "PYTHONDONTWRITEBYTECODE=1",
                "/opt/python/bin/python3", "-c",
                "from freehand.cli import main; raise SystemExit(main())",
                "web", "--json", "--no-open", "--port", "0",
            ))
            if (prefs.getBoolean("phone_storage", false) && File("/storage/emulated/0").isDirectory) {
                val at = command.indexOf("-w").takeIf { it > 0 } ?: command.size
                command.addAll(at, listOf("-b", "/storage/emulated/0:/sdcard"))
            }

            val tmp = File(app.cacheDir, "proot-tmp").apply { mkdirs() }
            val builder = ProcessBuilder(command).directory(home)
            builder.environment().apply {
                clear()
                put("PATH", "/system/bin:/system/xbin")
                put("HOME", app.filesDir.absolutePath)
                put("TMPDIR", tmp.absolutePath)
                put("PROOT_TMP_DIR", tmp.absolutePath)
                put("PROOT_LOADER", loader.absolutePath)
                put("LD_LIBRARY_PATH", libDir.absolutePath)
                put("PROOT_NO_SECCOMP", "1")
                put("ANDROID_ROOT", System.getenv("ANDROID_ROOT") ?: "/system")
                put("ANDROID_DATA", System.getenv("ANDROID_DATA") ?: "/data")
            }
            log("launch ${command.joinToString(" ")}", "system")
            val started = builder.start()
            process = started
            val ready = CountDownLatch(1)
            val replied = AtomicBoolean(false)
            Thread({ pump(started.inputStream, "stdout", ready, replied) }, "freehand-stdout").start()
            Thread({ pump(started.errorStream, "stderr", ready, replied) }, "freehand-stderr").start()
            Thread({
                val code = runCatching { started.waitFor() }.getOrDefault(-1)
                synchronized(lock) {
                    // stop/reset/restart may already have replaced this process; do not clobber their state.
                    if (process !== started) return@Thread
                    process = null
                    val wasStopping = stopping
                    if (!wasStopping) {
                        val tail = synchronized(stderrTail) { stderrTail.toList().takeLast(6).joinToString("\n") }
                        error = if (tail.isNotBlank()) "Freehand stopped (exit $code)\n$tail" else "Freehand stopped (exit $code)"
                        prefs.edit().putString("last_error", error).apply()
                        phase = Phase.ERROR
                        url = null
                        token = null
                        RuntimeService.stop(app)
                        emit()
                    } else {
                        phase = Phase.INSTALLED
                        url = null
                        token = null
                        emit()
                    }
                }
            }, "freehand-wait").start()

            if (!ready.await(60, TimeUnit.SECONDS)) {
                stopProcessQuietly()
                throw IllegalStateException("Freehand did not start in time. Check the engine log for details.")
            }
            if (!started.isAlive) {
                val tail = synchronized(stderrTail) { stderrTail.toList().takeLast(8).joinToString("\n") }
                throw IllegalStateException(if (tail.isBlank()) "Freehand exited during startup." else "Freehand exited during startup:\n$tail")
            }
            phase = Phase.RUNNING
            message = "Freehand is running on this phone"
            error = null
            progress = 1.0
            prefs.edit().putInt("launch_mode_ok", currentLaunchMode).putBoolean("install_in_progress", false).remove("last_error").apply()
            RuntimeService.start(app)
            emit()
            log("ready at $url", "system")
        }
    }

    private fun pump(input: InputStream, stream: String, ready: CountDownLatch, replied: AtomicBoolean) {
        runCatching {
            input.bufferedReader(Charsets.UTF_8).use { reader ->
                while (true) {
                    val line = reader.readLine() ?: break
                    log(line, stream)
                    if (stream == "stdout" && line.trimStart().startsWith("{")) {
                        runCatching {
                            val json = JSONObject(line)
                            val address = json.optString("url")
                            if (address.isNotEmpty()) {
                                url = address.substringBefore("/?token=")
                                token = queryToken(address)
                                version = json.optString("version", version)
                                if (!replied.getAndSet(true)) ready.countDown()
                            }
                        }
                    }
                }
            }
        }
        if (!replied.getAndSet(true)) ready.countDown()
    }

    private fun queryToken(address: String): String? = runCatching {
        val query = URI(address).rawQuery ?: return@runCatching null
        query.split("&").firstOrNull { it.startsWith("token=") }?.substringAfter("=")?.let {
            URLDecoder.decode(it, "UTF-8")
        }
    }.getOrNull()

    private fun stopProcessQuietly() {
        val p = synchronized(lock) {
            val current = process
            process = null
            current
        } ?: return
        runCatching { p.destroy() }
        runCatching {
            if (!p.waitFor(6, TimeUnit.SECONDS)) {
                p.destroyForcibly()
                p.waitFor(6, TimeUnit.SECONDS)
            }
        }
    }

    fun stopAsync(done: (Map<String, Any?>) -> Unit) {
        worker.execute {
            stopping = true
            setPhase(Phase.STOPPING, "Stopping Freehand")
            stopProcessQuietly()
            url = null
            token = null
            phase = Phase.INSTALLED
            message = "Freehand is stopped"
            RuntimeService.stop(app)
            emit()
            main.post { done(statusMap()) }
        }
    }

    fun restartAsync(done: (Map<String, Any?>) -> Unit) {
        worker.execute {
            stopping = true
            stopProcessQuietly()
            stopping = false
            url = null
            token = null
            try {
                startBlocking()
            } catch (e: Exception) {
                error = e.message ?: e.toString()
                prefs.edit().putString("last_error", error).apply()
                phase = Phase.ERROR
                val next = (currentLaunchMode + 1) % 4
                prefs.edit().putInt("launch_mode", next).remove("launch_mode_ok").apply()
                currentLaunchMode = next
                emit()
            }
            main.post { done(statusMap()) }
        }
    }

    fun resetAsync(deleteData: Boolean, done: (Map<String, Any?>) -> Unit) {
        worker.execute {
            stopping = true
            stopProcessQuietly()
            url = null
            token = null
            progress = 0.0
            version = ""
            RuntimeService.stop(app)
            val ok = installer.deleteRuntime(deleteData)
            prefs.edit()
                .remove("install_in_progress")
                .remove("last_error")
                .remove("launch_mode")
                .remove("launch_mode_ok")
                .apply()
            synchronized(logs) { logs.clear() }
            runCatching { logFile.delete() }
            if (ok) {
                phase = Phase.NOT_INSTALLED
                message = if (deleteData) "Local data was deleted" else "The Linux runtime was reset"
                error = null
            } else {
                phase = if (installer.isInstalled()) Phase.INSTALLED else Phase.NOT_INSTALLED
                error = "Could not remove all local files. Close the app and try again."
                prefs.edit().putString("last_error", error).apply()
            }
            emit()
            main.post { done(statusMap()) }
        }
    }

    fun logs(): String = runCatching {
        if (logFile.isFile) logFile.readText().takeLast(200_000) else synchronized(logs) { logs.joinToString("\n") }
    }.getOrElse { synchronized(logs) { logs.joinToString("\n") } }

    fun setPhoneStorage(enabled: Boolean) {
        prefs.edit().putBoolean("phone_storage", enabled).apply()
    }

    fun phoneStorage(): Boolean = prefs.getBoolean("phone_storage", false)

    private fun dnsServers(): List<String> {
        return runCatching {
            val cm = app.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            val network = cm.activeNetwork ?: return@runCatching emptyList()
            cm.getLinkProperties(network)?.dnsServers?.mapNotNull { it.hostAddress } ?: emptyList()
        }.getOrDefault(emptyList())
    }

    private fun log(line: String, stream: String) {
        val clean = line.replace(Regex("\u001B\\[[0-9;]*m"), "")
            .replace(Regex("(?i)([?&]?\\btoken=)[^&\\s]+"), "$1***")
            .replace(Regex("(?i)([?&]key=)[^&\\s]+"), "$1***")
            .replace(Regex("(?i)((?:https?|wss?)://)[^/\\s@]+@"), "$1***@")
            .replace(Regex("(?i)(Bearer\\s+)\\S+"), "$1***")
            .replace(Regex("(?i)sk-[A-Za-z0-9_-]{8,}"), "***")
            .replace(Regex("(?i)AIza[A-Za-z0-9_-]{8,}|gh[pousr]_[A-Za-z0-9]{8,}|github_pat_[A-Za-z0-9_]{8,}"), "***")
            .replace(Regex("(?i)(Authorization:\\s*(?:Basic|Token|Digest)\\s+)\\S+"), "$1***")
            .replace(Regex("(?i)(Cookie:\\s*)[^\\n]+"), "$1***")
            .replace(Regex("(?i)(x-api-key\\s*:\\s*)\\S+"), "$1***")
            .replace(Regex("(?i)((?:[A-Za-z0-9_-]*(?:api[_-]?key|apikey|password|passwd|secret|token)[A-Za-z0-9_-]*)\\s*[:=]\\s*)[\"']?[^\\s&\"']+"), "$1***")
            .replace(Regex("(?i)(\"[A-Za-z0-9_-]*(?:token|api[_-]?key|apikey|password|secret|authorization|credential)[A-Za-z0-9_-]*\"\\s*:\\s*\")[^\"]*(\")"), "$1***$2")
            .replace(Regex("(?i)hf_[A-Za-z0-9]{8,}|xai-[A-Za-z0-9_-]{8,}|glpat-[A-Za-z0-9_-]{8,}|AKIA[0-9A-Z]{12,}|eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+"), "***")
        val stamped = "[${stream}] $clean"
        synchronized(logs) {
            logs.addLast(stamped.take(4000))
            while (logs.size > 600) logs.removeFirst()
        }
        if (stream == "stderr") {
            synchronized(stderrTail) {
                stderrTail.addLast(clean.take(2000))
                while (stderrTail.size > 40) stderrTail.removeFirst()
            }
        }
        runCatching {
            logFile.parentFile?.mkdirs()
            if (logFile.length() > 2_000_000) logFile.delete()
            logFile.appendText("$stamped\n")
        }
    }
}
