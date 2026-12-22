package com.photalchemy.photalchemy

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val pendingResults = mutableMapOf<Int, MethodChannel.Result>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PERMISSION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestCamera" -> requestSinglePermission(
                    Manifest.permission.CAMERA,
                    REQUEST_CAMERA,
                    result,
                )
                "requestCoarseLocation" -> requestSinglePermission(
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                    REQUEST_COARSE_LOCATION,
                    result,
                )
                "requestNotifications" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        requestSinglePermission(
                            Manifest.permission.POST_NOTIFICATIONS,
                            REQUEST_NOTIFICATIONS,
                            result,
                        )
                    } else {
                        result.success(true)
                    }
                }
                "openAppSettings" -> {
                    val intent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null),
                    )
                    startActivity(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            STORAGE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppFilesDir" -> result.success(filesDir.absolutePath)
                else -> result.notImplemented()
            }
        }
    }

    private fun requestSinglePermission(
        permission: String,
        requestCode: Int,
        result: MethodChannel.Result,
    ) {
        if (ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        pendingResults.remove(requestCode)?.success(false)
        pendingResults[requestCode] = result
        ActivityCompat.requestPermissions(this, arrayOf(permission), requestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val pending = pendingResults.remove(requestCode) ?: return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pending.success(granted)
    }

    companion object {
        private const val PERMISSION_CHANNEL = "photalchemy/permissions"
        private const val STORAGE_CHANNEL = "photalchemy/storage"
        private const val REQUEST_CAMERA = 2001
        private const val REQUEST_COARSE_LOCATION = 2002
        private const val REQUEST_NOTIFICATIONS = 2003
    }
}
