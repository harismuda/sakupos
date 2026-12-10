package com.seporsi.seporsi_mini_pos

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothManager
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.DisplayMetrics
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import kotlin.math.max
import kotlin.math.min

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATER_CHANNEL = "com.seporsi.seporsi_mini_pos/updater"
        private const val PRINTER_CHANNEL = "com.seporsi.seporsi_mini_pos/printer"
        private const val PREFS_NAME = "sakupos_prefs"
        private const val KEY_DISPLAY_MODE = "display_mode"
        private const val PHONE_MAX_SHORTEST_SIDE_DP = 500f
        private const val PHONE_MAX_LONGEST_SIDE_DP = 960f
        private const val PHONE_MIN_ASPECT_RATIO = 1.72f
        private const val REQ_BT_CONNECT = 4102
        private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }

    private fun getFullDisplayMetrics(): Triple<Float, Float, Float>? {
        val density = resources.displayMetrics.density.takeIf { it > 0f } ?: 1f
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val bounds = windowManager.maximumWindowMetrics.bounds
                Triple(bounds.width().toFloat(), bounds.height().toFloat(), density)
            } else {
                val dm = DisplayMetrics()
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay.getRealMetrics(dm)
                val realDensity = dm.density.takeIf { it > 0f } ?: density
                Triple(dm.widthPixels.toFloat(), dm.heightPixels.toFloat(), realDensity)
            }
        }.getOrNull()
    }

    private fun isPhoneDevice(): Boolean {
        val metrics = getFullDisplayMetrics()
        if (metrics != null) {
            val (widthPx, heightPx, density) = metrics
            if (widthPx > 0f && heightPx > 0f && density > 0f) {
                val widthDp = widthPx / density
                val heightDp = heightPx / density
                val shortestDp = min(widthDp, heightDp)
                val longestDp = max(widthDp, heightDp)
                val aspectRatio = longestDp / shortestDp
                return shortestDp < PHONE_MAX_SHORTEST_SIDE_DP &&
                    longestDp < PHONE_MAX_LONGEST_SIDE_DP &&
                    aspectRatio >= PHONE_MIN_ASPECT_RATIO
            }
        }
        val smallestWidthDp = resources.configuration.smallestScreenWidthDp
        return smallestWidthDp in 1 until PHONE_MAX_SHORTEST_SIDE_DP.toInt()
    }

    private fun applyPreferredOrientation(mode: String?) {
        val usePortrait = when (mode?.trim()?.lowercase()) {
            "phone" -> true
            "tablet" -> false
            else -> isPhoneDevice()
        }
        requestedOrientation = if (usePortrait) {
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        } else {
            ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Lock cold-start orientation natively before Flutter paints, honoring
        // any manual display_mode override ("phone" / "tablet") saved by the user.
        val savedMode = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(KEY_DISPLAY_MODE, "auto")
        applyPreferredOrientation(savedMode)
        super.onCreate(savedInstanceState)
    }

    private fun buildShortcutIcon(iconPath: String?): IconCompat {
        if (!iconPath.isNullOrBlank()) {
            val file = File(iconPath)
            if (file.exists()) {
                val decoded = BitmapFactory.decodeFile(file.absolutePath)
                if (decoded != null) {
                    val size = 192
                    val output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                    val canvas = Canvas(output)
                    canvas.drawColor(Color.WHITE)

                    val pad = 16
                    val avail = size - (pad * 2)
                    val scale = min(
                        avail.toFloat() / decoded.width.toFloat(),
                        avail.toFloat() / decoded.height.toFloat(),
                    )
                    val drawW = (decoded.width * scale).toInt().coerceAtLeast(1)
                    val drawH = (decoded.height * scale).toInt().coerceAtLeast(1)
                    val scaled = Bitmap.createScaledBitmap(decoded, drawW, drawH, true)
                    val left = (size - drawW) / 2f
                    val top = (size - drawH) / 2f
                    canvas.drawBitmap(scaled, left, top, null)
                    if (scaled != decoded) scaled.recycle()
                    decoded.recycle()
                    return IconCompat.createWithBitmap(output)
                }
            }
        }
        return IconCompat.createWithResource(this, R.mipmap.ic_launcher)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UPDATER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Path file APK tidak valid.", null)
                        return@setMethodCallHandler
                    }
                    val file = File(filePath)
                    if (!file.exists()) {
                        result.error("FILE_NOT_FOUND", "File APK tidak ditemukan.", null)
                        return@setMethodCallHandler
                    }

                    // Android 8+ requires user opt-in for installing APKs from this app
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()
                    ) {
                        val settingsIntent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName"),
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(settingsIntent)
                        result.success("permission_required")
                        return@setMethodCallHandler
                    }

                    try {
                        val apkUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            file,
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(apkUri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success("started")
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message ?: "Gagal membuka installer APK.", null)
                    }
                }
                "pinHomeShortcut" -> {
                    if (!ShortcutManagerCompat.isRequestPinShortcutSupported(this)) {
                        result.success("unsupported")
                        return@setMethodCallHandler
                    }
                    val rawLabel = call.argument<String>("label")?.trim().orEmpty()
                    val label = if (rawLabel.isEmpty()) "SakuPOS" else rawLabel
                    val iconPath = call.argument<String>("iconPath")

                    try {
                        val icon = buildShortcutIcon(iconPath)
                        val launchIntent = Intent(this, MainActivity::class.java).apply {
                            action = Intent.ACTION_MAIN
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                        }
                        val shortcut = ShortcutInfoCompat.Builder(
                            this,
                            "sakupos_brand_${System.currentTimeMillis()}",
                        )
                            .setShortLabel(label)
                            .setLongLabel(label)
                            .setIcon(icon)
                            .setIntent(launchIntent)
                            .build()

                        val ok = ShortcutManagerCompat.requestPinShortcut(this, shortcut, null)
                        result.success(if (ok) "requested" else "unsupported")
                    } catch (e: Exception) {
                        result.error(
                            "SHORTCUT_ERROR",
                            e.message ?: "Gagal membuat shortcut beranda.",
                            null,
                        )
                    }
                }
                "setDisplayMode" -> {
                    val rawMode = call.argument<String>("mode")?.trim()?.lowercase().orEmpty()
                    val normalized = when (rawMode) {
                        "phone", "tablet" -> rawMode
                        else -> "auto"
                    }
                    getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                        .edit()
                        .putString(KEY_DISPLAY_MODE, normalized)
                        .apply()
                    applyPreferredOrientation(normalized)
                    result.success(normalized)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PRINTER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getBondedDevices" -> handleGetBondedDevices(result)
                "printBytes" -> {
                    val address = call.argument<String>("address")?.trim().orEmpty()
                    val bytes = call.argument<ByteArray>("bytes")
                    if (address.isEmpty() || bytes == null || bytes.isEmpty()) {
                        result.error(
                            "INVALID_ARGS",
                            "Alamat printer atau data struk tidak valid.",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    handlePrintBytes(address, bytes, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ensureBluetoothConnectPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.BLUETOOTH_CONNECT,
        ) == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.BLUETOOTH_CONNECT),
                REQ_BT_CONNECT,
            )
            return false
        }
        return true
    }

    @SuppressLint("MissingPermission")
    private fun handleGetBondedDevices(result: MethodChannel.Result) {
        if (!ensureBluetoothConnectPermission()) {
            result.error(
                "PERMISSION_REQUIRED",
                "Izin Bluetooth diperlukan. Silakan izinkan lalu tekan Muat Ulang.",
                null,
            )
            return
        }
        val btManager = getSystemService(BluetoothManager::class.java)
        val adapter = btManager?.adapter
        if (adapter == null) {
            result.error("NO_BLUETOOTH", "Perangkat ini tidak mendukung Bluetooth.", null)
            return
        }
        if (!adapter.isEnabled) {
            result.error(
                "BLUETOOTH_OFF",
                "Bluetooth nonaktif. Aktifkan Bluetooth terlebih dahulu.",
                null,
            )
            return
        }
        val devices = adapter.bondedDevices.orEmpty()
            .sortedBy { it.name ?: it.address }
            .map { device ->
                mapOf(
                    "name" to (device.name ?: "Printer Bluetooth"),
                    "address" to device.address,
                )
            }
        result.success(devices)
    }

    @SuppressLint("MissingPermission")
    private fun handlePrintBytes(
        address: String,
        bytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        if (!ensureBluetoothConnectPermission()) {
            result.error(
                "PERMISSION_REQUIRED",
                "Izin Bluetooth diperlukan untuk mencetak struk.",
                null,
            )
            return
        }
        val btManager = getSystemService(BluetoothManager::class.java)
        val adapter = btManager?.adapter
        if (adapter == null) {
            result.error("NO_BLUETOOTH", "Perangkat ini tidak mendukung Bluetooth.", null)
            return
        }
        if (!adapter.isEnabled) {
            result.error(
                "BLUETOOTH_OFF",
                "Bluetooth nonaktif. Aktifkan Bluetooth lalu coba cetak lagi.",
                null,
            )
            return
        }

        val mainHandler = Handler(Looper.getMainLooper())
        Thread {
            var socket: android.bluetooth.BluetoothSocket? = null
            try {
                val device = adapter.getRemoteDevice(address)
                socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                adapter.cancelDiscovery()
                socket.connect()
                val out = socket.outputStream
                out.write(bytes)
                out.flush()
                // Allow thermal printer buffer to drain before closing RFCOMM socket.
                Thread.sleep(250)
                mainHandler.post { result.success("ok") }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error(
                        "PRINT_ERROR",
                        "Gagal terhubung ke printer ($address). Pastikan printer menyala dan dalam jangkauan.",
                        e.message,
                    )
                }
            } finally {
                try {
                    socket?.close()
                } catch (_: Exception) {
                }
            }
        }.start()
    }
}
