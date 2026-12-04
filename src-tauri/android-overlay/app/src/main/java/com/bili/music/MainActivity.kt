package com.bili.music

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import android.webkit.WebView
import androidx.activity.OnBackPressedCallback
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat

class MainActivity : TauriActivity() {
  private var webViewRef: WebView? = null

  override fun onCreate(savedInstanceState: Bundle?) {
    WebView.setWebContentsDebuggingEnabled(true)
    // 系统栏透明并固定深色前景：浅色模式下默认的白色导航条遮罩会让底部出现白边。
    enableEdgeToEdge(
      statusBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
      navigationBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
    )
    super.onCreate(savedInstanceState)
    applyOrientationPolicy(resources.configuration)
    applyStatusBarVisibility(resources.configuration)
    // 系统返回（侧滑/返回键）先交给页面逐层返回，未处理时退到后台而不是直接杀进程。
    onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
      override fun handleOnBackPressed() {
        Log.d("bili-music", "system back dispatched")
        val view = webViewRef
        if (view == null) {
          Log.w("bili-music", "system back: webViewRef null, moveTaskToBack")
          moveTaskToBack(true)
          return
        }
        view.evaluateJavascript("(window.__androidBack && window.__androidBack()) ? '1' : '0'") { result ->
          Log.d("bili-music", "system back result=$result")
          if (result == null || !result.contains("1")) moveTaskToBack(true)
        }
      }
    })
  }

  override fun onWebViewCreate(webView: WebView) {
    webViewRef = webView
  }

  override fun onConfigurationChanged(newConfig: Configuration) {
    super.onConfigurationChanged(newConfig)
    applyOrientationPolicy(newConfig)
    applyStatusBarVisibility(newConfig)
  }

  // 手机（最小宽度 < 600dp）锁竖屏；平板保持自由旋转。
  private fun applyOrientationPolicy(config: Configuration) {
    val smallest = config.smallestScreenWidthDp
    if (smallest in 1..599) {
      if (requestedOrientation != ActivityInfo.SCREEN_ORIENTATION_PORTRAIT) {
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
      }
    } else if (requestedOrientation != ActivityInfo.SCREEN_ORIENTATION_FULL_SENSOR) {
      requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_FULL_SENSOR
    }
  }

  // 横屏隐藏状态栏（时间/信号/电量），竖屏恢复显示。
  private fun applyStatusBarVisibility(config: Configuration) {
    val controller = WindowCompat.getInsetsController(window, window.decorView) ?: return
    if (config.orientation == Configuration.ORIENTATION_LANDSCAPE) {
      controller.hide(WindowInsetsCompat.Type.statusBars())
    } else {
      controller.show(WindowInsetsCompat.Type.statusBars())
    }
  }
}
