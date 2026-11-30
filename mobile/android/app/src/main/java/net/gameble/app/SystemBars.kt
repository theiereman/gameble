package net.gameble.app

import android.graphics.Color
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge

fun ComponentActivity.drawBehindDarkSystemBars() {
    val transparentWithLightIcons = SystemBarStyle.dark(Color.TRANSPARENT)
    enableEdgeToEdge(statusBarStyle = transparentWithLightIcons, navigationBarStyle = transparentWithLightIcons)
}
