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
import java.nio.file.LinkOption
import java.nio.file.Path
import java.nio.file.Paths
import java.nio.file.StandardCopyOption
import java.nio.file.StandardOpenOption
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
            freehand = json.optString("freehand", "0.1.5"),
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
        if (!verifyRootfsAsset(manifest)) {
            throw IllegalStateException("The runtime asset failed its SHA-256 integrity check. Reinstall the app.")
        }
        runtimeDir.mkdirs()
        val staging = File(runtimeDir, "rootfs.tmp")
        if (existsNoFollow(staging) && !deleteTree(staging)) {
            throw IllegalStateException("Could not clear the previous staging runtime")
        }
        staging.mkdirs()
        val start = System.currentTimeMillis()
        val lastUpdate = AtomicLong(0)
        var extracted = 0L
        val symlinks = mutableListOf<Triple<File, String, Int>>()

        val asset = context.assets.open(manifest.rootfsAsset, AssetManager.ACCESS_STREAMING)
        val counting = CountingInputStream(asset)
        XZInputStream(BufferedInputStream(counting, 1 shl 16)).use { xz ->
            TarArchiveInputStream(xz).use { tar ->
                while (true) {
                    val entry = tar.nextEntry ?: break
                    val name = entry.name.removePrefix("./")
                    if (name.isEmpty() || name == ".") continue
                    val path = resolve(staging, name) ?: continue
                    if (!safeParent(path, staging)) continue
                    when {
                        entry.isDirectory -> {
                            if (path.isFile || Files.isSymbolicLink(path.toPath())) continue
                            path.mkdirs()
                            path.setReadable(true, false)
                            path.setExecutable(true, false)
                        }
                        entry.isSymbolicLink -> {
                            symlinks.add(Triple(path, entry.linkName, entry.mode))
                        }
                        entry.isCharacterDevice || entry.isBlockDevice || entry.isFIFO -> {
                            // Android cannot create device nodes from an app; the guest does not need them.
                        }
                        entry.isLink -> {
                            val target = resolve(staging, entry.linkName)
                            path.delete()
                            val targetCanonical = target?.let { runCatching { it.canonicalFile }.getOrNull() }
                            val rootCanonical = runCatching { staging.canonicalFile }.getOrNull()
                            val inside = targetCanonical != null && rootCanonical != null &&
                                (targetCanonical == rootCanonical || targetCanonical.path.startsWith(rootCanonical.path + File.separator))
                            if (target != null && inside && target.isFile) {
                                try {
                                    Files.createLink(path.toPath(), target.toPath())
                                } catch (_: Exception) {
                                    target.copyTo(path, overwrite = true)
                                }
                            }
                        }
                        else -> {
                            if (path.isDirectory) continue
                            if (path.exists() || Files.isSymbolicLink(path.toPath())) path.delete()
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
        // Create symlinks only after regular files exist, so no archive entry can be written through one.
        for ((path, target, _) in symlinks) {
            if (!safeParent(path, staging) || path.isDirectory) continue
            if (path.exists() || Files.isSymbolicLink(path.toPath())) path.delete()
            runCatching { Files.createSymbolicLink(path.toPath(), Paths.get(target)) }
        }
        progress(0.97, "Writing runtime state")
        // Replacement is atomic enough: the old root moves away first, and a crash leaves the staging dir.
        val old = File(runtimeDir, "rootfs.old")
        if (existsNoFollow(old) && !deleteTree(old)) {
            throw IllegalStateException("Could not remove the previous runtime backup")
        }
        if (existsNoFollow(rootfs) && !rootfs.renameTo(old) && !deleteTree(rootfs)) {
            throw IllegalStateException("Could not replace the previous runtime filesystem")
        }
        if (!staging.renameTo(rootfs)) {
            deleteTree(staging)
            throw IllegalStateException("Could not install the runtime filesystem")
        }
        if (existsNoFollow(old)) deleteTree(old)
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

    /** Removes the unpacked runtime (and optionally the user's home). The caller must stop the process first. */
    fun deleteRuntime(deleteData: Boolean): Boolean {
        var ok = true
        if (existsNoFollow(runtimeDir) && !deleteTree(runtimeDir)) ok = false
        if (deleteData && existsNoFollow(home) && !deleteTree(home)) ok = false
        if (deleteData) {
            val cache = context.cacheDir
            if (existsNoFollow(cache) && !deleteTree(cache)) ok = false
            context.getSharedPreferences("flutter_image_picker_shared_preference", Context.MODE_PRIVATE)
                .edit().clear().apply()
        }
        return ok && !existsNoFollow(runtimeDir) && (!deleteData || !existsNoFollow(home))
    }

    private fun prepareHome() {
        val root = files.toPath().toAbsolutePath().normalize()
        for (dir in listOf(home, workspace, File(home, ".freehand"), File(home, ".freehand/sessions"), File(home, ".config"))) {
            if (!ensureDirectoryNoFollow(dir, root)) return
        }
        // /root is a bind mount over the rootfs, so the guest defaults have to live here.
        writeHomeFileIfMissing(
            File(home, ".bashrc"),
            "export LANG=C.UTF-8\n" +
                "export PATH=/opt/python/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\n" +
                "export PS1='\\u@freehand:\\w\\$ '\n" +
                "alias ll='ls -alF'\n",
        )
        writeHomeFileIfMissing(
            File(home, ".gitconfig"),
            "[user]\n\tname = Freehand\n\temail = freehand@localhost\n" +
                "[init]\n\tdefaultBranch = main\n[safe]\n\tdirectory = *\n",
        )
        writeHomeFileIfMissing(File(home, ".profile"), "[ -f ~/.bashrc ] && . ~/.bashrc\n")
    }

    private fun existsNoFollow(file: File): Boolean =
        Files.exists(file.toPath(), LinkOption.NOFOLLOW_LINKS)

    /** Deletes a tree without following symlinks, including symlinks that point outside the app. */
    private fun deleteTree(file: File): Boolean {
        val path = file.toPath()
        if (!Files.exists(path, LinkOption.NOFOLLOW_LINKS)) return true
        if (Files.isDirectory(path, LinkOption.NOFOLLOW_LINKS)) {
            var ok = true
            try {
                Files.newDirectoryStream(path).use { children ->
                    for (child in children) {
                        if (!deleteTree(child.toFile())) ok = false
                    }
                }
            } catch (_: Exception) {
                return false
            }
            if (!ok) return false
        }
        return runCatching { Files.deleteIfExists(path) }.getOrDefault(false)
    }

    private fun ensureDirectoryNoFollow(dir: File, root: Path): Boolean {
        val path = dir.toPath().toAbsolutePath().normalize()
        if (!path.startsWith(root)) return false
        fun ensure(entry: Path): Boolean {
            if (Files.isSymbolicLink(entry)) return false
            if (Files.exists(entry, LinkOption.NOFOLLOW_LINKS)) {
                return Files.isDirectory(entry, LinkOption.NOFOLLOW_LINKS)
            }
            return runCatching { Files.createDirectory(entry) }.isSuccess
        }
        if (!ensure(root)) return false
        var current = root
        for (part in root.relativize(path)) {
            current = current.resolve(part)
            if (!ensure(current)) return false
        }
        return true
    }

    private fun writeHomeFileIfMissing(file: File, text: String) {
        val path = file.toPath()
        if (Files.exists(path, LinkOption.NOFOLLOW_LINKS)) return
        runCatching {
            Files.write(
                path,
                text.toByteArray(StandardCharsets.UTF_8),
                StandardOpenOption.CREATE_NEW,
                StandardOpenOption.WRITE,
            )
        }
    }

    /** Writes the host's current DNS servers into the guest; keeps HTTPS and API calls working on mobile networks. */
    fun writeResolvConf(dns: List<String>) {
        if (!rootfs.isDirectory) return
        val servers = (dns + listOf("1.1.1.1", "8.8.8.8")).distinct().take(4)
        val text = servers.joinToString("\n") { "nameserver $it" } + "\noptions timeout:2 attempts:2\n"
        runCatching {
            val root = rootfs.canonicalFile
            val etc = File(rootfs, "etc")
            if (!etc.exists() && !Files.isSymbolicLink(etc.toPath())) etc.mkdirs()
            val etcCanonical = etc.canonicalFile
            if (!(etcCanonical == root || etcCanonical.path.startsWith(root.path + File.separator))) return@runCatching
            if (!etc.isDirectory) return@runCatching
            val resolv = File(etc, "resolv.conf")
            if (resolv.isDirectory) return@runCatching
            if (resolv.exists() || Files.isSymbolicLink(resolv.toPath())) resolv.delete()
            resolv.writeText(text)
            @Suppress("DEPRECATION")
            Os.chmod(resolv.absolutePath, 420) // 0644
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

    private fun safeParent(path: File, staging: File): Boolean {
        val parent = path.parentFile ?: return false
        return try {
            val root = staging.canonicalFile
            var ancestor: File? = parent
            while (ancestor != null && !ancestor.exists() && !Files.isSymbolicLink(ancestor.toPath())) {
                ancestor = ancestor.parentFile
            }
            if (ancestor == null) return false
            val canonicalAncestor = ancestor.canonicalFile
            if (!(canonicalAncestor == root || canonicalAncestor.path.startsWith(root.path + File.separator))) return false
            if (!parent.exists() && !parent.mkdirs()) return false
            val canonicalParent = parent.canonicalFile
            canonicalParent == root || canonicalParent.path.startsWith(root.path + File.separator)
        } catch (_: Exception) {
            false
        }
    }

    private fun verifyRootfsAsset(manifest: Manifest): Boolean = runCatching {
        val digest = MessageDigest.getInstance("SHA-256")
        context.assets.open(manifest.rootfsAsset, AssetManager.ACCESS_STREAMING).use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        val actual = digest.digest().joinToString("") { "%02x".format(it) }
        actual.equals(manifest.rootfsSha256, ignoreCase = true)
    }.getOrDefault(false)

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
