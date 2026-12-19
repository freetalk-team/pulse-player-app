package io.sipme.pulse_player

import android.content.Context
import android.net.wifi.WifiManager
import com.ryanheise.audioservice.AudioServiceActivity // [NEW IMPORT]
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// CHANGE extension from FlutterActivity to AudioServiceActivity
class MainActivity: AudioServiceActivity() {
    private val CHANNEL = "io.sipme.pulse_player/multicast"
    private var multicastLock: WifiManager.MulticastLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "acquireWifiLock" -> {
                    safeAcquire()
                    result.success(true)
                }
                "releaseWifiLock" -> {
                    safeRelease()
                    result.success(true)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun safeAcquire() {
        try {
            if (multicastLock == null) {
                val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                multicastLock = wifiManager.createMulticastLock("PulsePlayerMulticatsLock")
                multicastLock?.setReferenceCounted(true)
            }
            if (multicastLock?.isHeld == false) {
                multicastLock?.acquire()
            }
        } catch (e: Exception) {}
    }

    private fun safeRelease() {
        try {
            if (multicastLock?.isHeld == true) {
                multicastLock?.release()
            }
        } catch (e: Exception) {}
    }

    override fun onDestroy() {
        safeRelease()
        multicastLock = null
        super.onDestroy()
    }
}
