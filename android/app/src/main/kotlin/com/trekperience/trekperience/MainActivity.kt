package com.trekperience.trekperience

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Answers `lib/core/phone/phone.dart`: torch, screen and the tracking notice. */
class MainActivity : FlutterActivity() {
    private var askedToNotify: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "trekperience/phone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "torch" -> result.success(torch(call.arguments == true))
                    "keepAwake" -> {
                        keepAwake(call.arguments == true)
                        result.success(null)
                    }
                    "brightness" -> {
                        brightness((call.arguments as? Number)?.toFloat())
                        result.success(null)
                    }
                    "askToNotify" -> askToNotify(result)
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Back on the first page puts the app away instead of ending it. Flutter
     * would close the activity, and with it a walk that is being recorded.
     */
    override fun popSystemNavigator(): Boolean = moveTaskToBack(true)

    private fun torch(on: Boolean): Boolean {
        val cameras = getSystemService(Context.CAMERA_SERVICE) as CameraManager
        return try {
            val id = cameras.cameraIdList.firstOrNull {
                cameras.getCameraCharacteristics(it)
                    .get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
            } ?: return false
            cameras.setTorchMode(id, on)
            true
        } catch (_: Exception) {
            // Another app is using the camera, or the phone would not say.
            false
        }
    }

    private fun keepAwake(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (on) window.addFlags(flag) else window.clearFlags(flag)
    }

    private fun brightness(level: Float?) {
        window.attributes = window.attributes.apply {
            screenBrightness = level?.coerceIn(0.01f, 1f)
                ?: WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
        }
    }

    private fun askToNotify(result: MethodChannel.Result) {
        val settled = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (settled || askedToNotify != null) {
            result.success(null)
            return
        }
        askedToNotify = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFY)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFY) {
            askedToNotify?.success(null)
            askedToNotify = null
        }
    }

    private companion object {
        const val NOTIFY = 1951
    }
}
