package io.github.sphaerox.influx_sensor_widgets

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.github.sphaerox.influx_sensor_widgets.glance.WidgetLaunchLink

class MainActivity : FlutterActivity() {
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var launchChannel: MethodChannel? = null

    /** Widget link the activity was started with; handed to Dart once (`getInitialLink`). */
    private var initialLink: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATIONS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> requestNotificationPermission(result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREEN_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setKeepScreenOn" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        initialLink = widgetLink(intent)
        launchChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_LAUNCH_CHANNEL).apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "getInitialLink" -> {
                            result.success(initialLink)
                            initialLink = null
                        }
                        else -> result.notImplemented()
                    }
                }
            }
    }

    /** `singleTop`: a widget tap while the app runs arrives here. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        widgetLink(intent)?.let { launchChannel?.invokeMethod("onLink", it) }
    }

    private fun widgetLink(intent: Intent?): String? = intent?.dataString?.takeIf { WidgetLaunchLink.isWidgetLink(it) }

    /** Android 13+ asks the user once; older versions grant notifications at install time. */
    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_NOTIFICATIONS) {
            pendingPermissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            pendingPermissionResult = null
        }
    }

    companion object {
        const val NOTIFICATIONS_CHANNEL = "sensor_widgets/notifications"
        const val WIDGET_LAUNCH_CHANNEL = "sensor_widgets/widget_launch"
        const val SCREEN_CHANNEL = "sensor_widgets/screen"
        private const val REQUEST_NOTIFICATIONS = 4711
    }
}
