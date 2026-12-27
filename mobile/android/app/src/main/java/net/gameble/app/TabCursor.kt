package net.gameble.app

import android.animation.ValueAnimator
import android.graphics.Canvas
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.drawable.Drawable
import android.graphics.drawable.LayerDrawable
import android.view.View
import androidx.core.content.ContextCompat
import androidx.core.view.animation.PathInterpolatorCompat
import com.google.android.material.bottomnavigation.BottomNavigationView

/** The lit block behind the current tab, which slides to the next one chosen. */
class TabCursor(private val bar: BottomNavigationView, private var selected: Int) : Drawable() {
    private val fill = Paint().apply { color = ContextCompat.getColor(bar.context, R.color.panel_raised) }
    private val accent = Paint().apply { color = ContextCompat.getColor(bar.context, R.color.accent) }
    private val accentHeight = bar.resources.getDimension(R.dimen.tab_cursor_accent)
    private val item = Rect()
    private var left = 0f
    private var running: ValueAnimator? = null

    init {
        bar.background = LayerDrawable(arrayOf(bar.background, this))
        bar.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> if (running?.isRunning != true) place() }
    }

    fun moveTo(index: Int) {
        if (index == selected) return
        selected = index
        running?.cancel()
        if (!measureItem()) return
        running = ValueAnimator.ofFloat(left, item.left.toFloat()).apply {
            duration = SLIDE_MS
            interpolator = EASE_OUT
            addUpdateListener { moveLeftTo(it.animatedValue as Float) }
            start()
        }
    }

    private fun place() {
        if (measureItem()) moveLeftTo(item.left.toFloat())
    }

    private fun measureItem(): Boolean {
        if (selected >= bar.menu.size()) return false
        val view = bar.findViewById<View>(bar.menu.getItem(selected).itemId) ?: return false
        view.getDrawingRect(item)
        bar.offsetDescendantRectToMyCoords(view, item)
        return !item.isEmpty
    }

    private fun moveLeftTo(position: Float) {
        left = position
        invalidateSelf()
    }

    override fun draw(canvas: Canvas) {
        val right = left + item.width()
        canvas.drawRect(left, item.top.toFloat(), right, item.bottom.toFloat(), fill)
        canvas.drawRect(left, item.top.toFloat(), right, item.top + accentHeight, accent)
    }

    override fun setAlpha(alpha: Int) = Unit

    override fun setColorFilter(colorFilter: ColorFilter?) = Unit

    @Deprecated("Deprecated in Java")
    override fun getOpacity(): Int = PixelFormat.TRANSLUCENT

    private companion object {
        const val SLIDE_MS = 260L
        val EASE_OUT = PathInterpolatorCompat.create(0.16f, 1f, 0.3f, 1f)
    }
}
