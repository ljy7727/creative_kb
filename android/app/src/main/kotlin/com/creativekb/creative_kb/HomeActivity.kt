package com.creativekb.creative_kb

import android.content.ComponentName
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** 桌面入口是清单里的 activity-alias，每个图标一个；真正的界面在这里。 */
class HomeActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "creative_kb/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "powerSaving" ->
                        result.success(getSystemService(PowerManager::class.java).isPowerSaveMode)
                    "launchStyle" -> {
                        // 系统会记住，下次启动时生效。
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            splashScreen.setSplashScreenTheme(
                                if (call.arguments == "light") R.style.LaunchThemeLight
                                else R.style.LaunchTheme,
                            )
                        }
                        result.success(null)
                    }
                    "currentIcon" -> result.success(currentIcon())
                    "useIcon" -> {
                        val id = call.arguments as? String
                        if (id in ICONS) {
                            useIcon(id!!)
                            result.success(null)
                        } else {
                            result.error("unknown_icon", "没有这个图标", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun component(id: String) = ComponentName(packageName, "com.creativekb.creative_kb.$id")

    private fun currentIcon() =
        ICONS.firstOrNull {
            packageManager.getComponentEnabledSetting(component(it)) ==
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        } ?: ICONS.first()

    private fun useIcon(id: String) {
        // 先打开新入口再关旧的，桌面上任何时候都有一个图标。
        for (icon in listOf(id) + (ICONS - id)) {
            packageManager.setComponentEnabledSetting(
                component(icon),
                if (icon == id) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
    }

    private companion object {
        /** 第一个沿用旧入口名，老用户桌面上的图标不会丢。发布后不能删除或改名。 */
        val ICONS =
            listOf("MainActivity", "Icon2", "Icon3", "Icon4", "Icon5", "Icon6", "Icon7", "Icon8")
    }
}
