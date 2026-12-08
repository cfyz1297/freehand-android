package io.github.cfyz1297.freehand

import android.content.Context
import android.content.res.AssetManager
import android.system.Os
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream
import org.json.JSONObject
import org.tukaani.xz.XZInputStream
import java.io.BufferedInputStream
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.nio.charset.StandardCharsets
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.Paths
import java.nio.file.StandardCopyOption
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicLong

/**
 * Unpacks the Ubuntu root filesystem and the PRoot binaries from APK assets.
 *
 * The home directory (`/root` inside the guest) is deliberately outside the rootfs, so a
 * runtime update never touches conversations, projects or saved keys.
 */
class RuntimeInstaller(private val context: Context) {
    data class Manifest(
        val abi: String,
        val version: String,
        val freehand: String,
        val rootfsAsset: String,
        val rootfsBytes: Long,
        val rootfsSha256: String,
        val manifestSha256: String,
    )

    data class Installed(val rootfs: File, val prootDir: File, val manifest: Manifest)

    private val files = context.filesDir
    private val runtimeDir = File(files, "runtime")
    private val rootfs = File(runtimeDir, "rootfs")
    private val prootDir = File(runtimeDir, "proot")
    private val marker = File(runtimeDir, "installed.json")

    val home: File get() = File(files, "freehand/home")
    val workspace: File get() = File(home, "workspace")

    fun manifest(): Manifest {
        val bytes = context.assets.open("runtime/manifest.json").use { it.readBytes() }
        val json = JSONObject(String(bytes, StandardCharsets.UTF_8))
        val root = json.getJSONObject("rootfs")
        return Manifest(
            abi = json.optString("abi", "arm64-v8a"),
            version = json.optString("ubuntu", "24.04"),
            freehand = json.optString("freehand", "0.1.3"),
            rootfsAsset = root.getString("asset"),
            rootfsBytes = root.getLong("bytes"),
            rootfsSha256 = root.getString("sha256"),
            manifestSha256 = sha256(bytes),
        )
    }

    fun isInstalled(): Boolean = runCatching {
        val manifest = manifest()
        val saved = marker.takeIf { it.isFile }?.readText()?.let { JSONObject(it) }
        saved?.optString("manifest") == manifest.manifestSha256 &&
            File(rootfs, "opt/python/bin/python3").isFile &&
            File(rootfs, "opt/freehand/freehand/cli.py").isFile
    }.getOrDefault(false)

    fun installedManifest(): Manifest? = runCatching { manifest() }.getOrNull()

    /**
     * Extracts the runtime unless it is already current. Safe to call from a worker thread.
     * [progress] is called with 0..1 and a human readable step.
     */
    fun ensureInstalled(progress: (Double, String) -> Unit): Installed {
        val manifest = manifest()
        installProot()
        if (isInstalled()) {
            prepareHome()
            return Installed(rootfs, prootDir, manifest)
        }
        progress(0.01, "Checking storage")
        val needed = manifest.rootfsBytes * 3 + 200L * 1024 * 1024
        if (files.usableSpace < needed) {
            throw IllegalStateException("Not enough free space: ${files.usableSpace / 1_000_000} MB available, ${needed / 1_000_000} MB needed")
        }
        runtimeDir.mkdirs()
        val staging = File(runtimeDir, "rootfs.tmp")
        if (staging.exists()) staging.deleteRecursively()
        staging.mkdirs()
        val start = System.currentTimeMillis()
        val lastUpdate = AtomicLong(0)
        var extracted = 0L

        val asset = context.assets.open(manifest.rootfsAsset, AssetManager.ACCESS_STREAMING)
        val counting = CountingInputStream(asset)
        XZInputStream(BufferedInputStream(counting, 1 shl 16)).use { xz ->
            TarArchiveInputStream(xz).use { tar ->
                while (true) {
                    val entry = tar.nextEntry ?: break
                    val name = entry.name.removePrefix("./")
                    if (name.isEmpty() || name == ".") continue
                    val path = resolve(staging, name) ?: continue
                    when {
                        entry.isDirectory -> {
                            path.mkdirs()
                            path.setReadable(true, false)
                            path.setExecutable(true, false)
                        }
                        entry.isSymbolicLink -> {
                            path.parentFile?.mkdirs()
                            path.delete()
                            try {
                                Files.createSymbolicLink(path.toPath(), Paths.get(entry.linkName))
                            } catch (_: Exception) {
                                // A symlink we cannot create is better skipped than fatal.
                            }
                        }
                        entry.isCharacterDevice || entry.isBlockDevice || entry.isFIFO -> {
                            // Android cannot create device nodes from an app; the guest does not need them.
                        }
                        entry.isLink -> {
                            val target = resolve(staging, entry.linkName)
                            path.parentFile?.mkdirs()
                            path.delete()
                            if (target != null && target.isFile) {
                                try {
                                    Files.createLink(path.toPath(), target.toPath())
                                } catch (_: Exception) {
                                    target.copyTo(path, overwrite = true)
                                }
                            }
                        }
                        else -> {
                            path.parentFile?.mkdirs()
                            FileOutputStream(path).use { out ->
                                val buffer = ByteArray(1 shl 16)
                                var left = entry.size
                                while (left > 0) {
                                    val read = tar.read(buffer, 0, minOf(buffer.size.toLong(), left).toInt())
                                    if (read <= 0) break
                                    out.write(buffer, 0, read)
                                    left -= read
                                }
                            }
                            applyMode(path, entry.mode)
                            path.setLastModified(entry.modTime.time)
                        }
                    }
                    extracted += entry.size.coerceAtLeast(0)
                    val now = System.currentTimeMillis()
                    if (now - lastUpdate.get() > 220) {
                        lastUpdate.set(now)
                        val total = manifest.rootfsBytes
                        val ratio = if (total > 0) (counting.bytes * 1.0 / total).coerceIn(0.02, 0.97) else 0.5
                        progress(ratio, "Unpacking Linux · ${formatMb(counting.bytes)} of ${formatMb(total)}")
                    }
                }
            }
        }
        progress(0.97, "Writing runtime state")
        // Replacement is atomic enough: the old root moves away first, and a crash leaves the staging dir.
        if (rootfs.exists()) {
            val old = File(runtimeDir, "rootfs.old")
            old.deleteRecursively()
            if (!rootfs.renameTo(old)) rootfs.deleteRecursively()
            old.deleteRecursively()
        }
        if (!staging.renameTo(rootfs)) {
            staging.copyRecursively(rootfs, overwrite = true)
            staging.deleteRecursively()
        }
        marker.writeText(JSONObject().put("manifest", manifest.manifestSha256).put("at", System.currentTimeMillis()).toString())
        prepareHome()
        progress(1.0, "Freehand is ready")
        return Installed(rootfs, prootDir, manifest)
    }

    fun installProot() {
        prootDir.mkdirs()
        val assets = context.assets
        for (name in listOf("proot", "loader", "libtalloc.so.2", "libandroid-shmem.so")) {
            val out = File(prootDir, name)
            val bytes = assets.open("runtime/proot/$name").use { it.readBytes() }
            // Never truncate a binary that may still be executing: that is ETXTBSY. Compare first,
            // then replace by rename so a running PRoot keeps its old inode.
            if (out.isFile && out.length() == bytes.size.toLong() && out.readBytes().contentEquals(bytes)) {
                out.setReadable(true, true)
                out.setExecutable(true, false)
                continue
            }
            val tmp = File(prootDir, ".$name.new")
            tmp.writeBytes(bytes)
            tmp.setReadable(true, true)
            tmp.setExecutable(true, false)
            runCatching {
                Files.move(tmp.toPath(), out.toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE)
            }.onFailure {
                // Unlink first on the rare provider that copies instead of rename(2): removing an executing
                // file is allowed, while writing its inode is not.
                out.delete()
                Files.move(tmp.toPath(), out.toPath(), StandardCopyOption.REPLACE_EXISTING)
            }
            out.setReadable(true, true)
            out.setExecutable(true, false)
        }
    }

    private fun prepareHome() {
        workspace.mkdirs()
        File(home, ".freehand").mkdirs()
        File(home, ".freehand/sessions").mkdirs()
        File(home, ".config").mkdirs()
        // /root is a bind mount over the rootfs, so the guest defaults have to live here.
        val bashrc = File(home, ".bashrc")
        if (!bashrc.isFile) {
            bashrc.writeText(
                "export LANG=C.UTF-8\n" +
                    "export PATH=/opt/python/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\n" +
                    "export PS1='\\u@freehand:\\w\\$ '\n" +
                    "alias ll='ls -alF'\n",
            )
        }
        val gitconfig = File(home, ".gitconfig")
        if (!gitconfig.isFile) {
            gitconfig.writeText(
                "[user]\n\tname = Freehand\n\temail = freehand@localhost\n" +
                    "[init]\n\tdefaultBranch = main\n[safe]\n\tdirectory = *\n",
            )
        }
        File(home, ".profile").takeIf { !it.isFile }?.writeText("[ -f ~/.bashrc ] && . ~/.bashrc\n")
    }

    /** Writes the host's current DNS servers into the guest; keeps HTTPS and API calls working on mobile networks. */
    fun writeResolvConf(dns: List<String>) {
        if (!rootfs.isDirectory) return
        val servers = (dns + listOf("1.1.1.1", "8.8.8.8")).distinct().take(4)
        val text = servers.joinToString("\n") { "nameserver $it" } + "\noptions timeout:2 attempts:2\n"
        runCatching {
            val etc = File(rootfs, "etc")
            etc.mkdirs()
            File(etc, "resolv.conf").writeText(text)
            @Suppress("DEPRECATION")
            Os.chmod(File(etc, "resolv.conf").absolutePath, 420) // 0644
        }
    }

    private fun resolve(base: File, raw: String): File? {
        val normalized = raw.replace('\\', '/').trimStart('/')
        if (normalized.isEmpty() || normalized.contains("../")) return null
        val basePath: Path = base.toPath().toAbsolutePath().normalize()
        val candidate = basePath.resolve(normalized).normalize()
        if (!candidate.startsWith(basePath)) return null
        return candidate.toFile()
    }

    private fun applyMode(file: File, mode: Int) {
        file.setReadable((mode and 0b100_000_000) != 0, false)
        file.setWritable((mode and 0b010_000_000) != 0, false)
        file.setExecutable((mode and 0b001_000_000) != 0, false)
        runCatching { Os.chmod(file.absolutePath, mode and 0x1FF) }
    }

    private fun formatMb(bytes: Long): String = String.format("%.0f MB", bytes / 1_000_000.0)

    private fun sha256(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }

    private class CountingInputStream(input: InputStream) : InputStream() {
        private val inner = input
        @Volatile var bytes: Long = 0
            private set

        override fun read(): Int = inner.read().also { if (it >= 0) bytes++ }
        override fun read(b: ByteArray, off: Int, len: Int): Int = inner.read(b, off, len).also { if (it > 0) bytes += it }
        override fun skip(n: Long): Long = inner.skip(n).also { bytes += it }
        override fun available(): Int = inner.available()
        override fun close() = inner.close()
    }
}
