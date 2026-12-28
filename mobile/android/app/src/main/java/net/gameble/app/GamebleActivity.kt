package net.gameble.app

import android.Manifest
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.core.graphics.Insets
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.core.view.isVisible
import androidx.core.view.updateLayoutParams
import com.google.firebase.messaging.FirebaseMessaging
import androidx.lifecycle.Lifecycle
import dev.hotwire.navigation.activities.HotwireActivity
import dev.hotwire.navigation.navigator.Navigator

abstract class GamebleActivity : HotwireActivity() {
    private var pendingGrant: ((String?) -> Unit)? = null
    private lateinit var screenTransition: ScreenTransition
    private var topBar: TopBarView? = null
    private var pullBeam: PullBeamView? = null
    private val topBarScroll = TopBarScroll()
    private var playerTouchedScreen = false
    private var announcedOnRestart = false
    private val renderTopBar: (TopBarReport) -> Unit = { topBar?.render(it) }
    protected var tabsShown = false

    private val notificationPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) fetchPushToken() else finishGrant(null)
    }

    protected open val rootBackLabel: String? get() = null

    override fun onCreate(savedInstanceState: Bundle?) {
        drawBehindDarkSystemBars()
        super.onCreate(savedInstanceState)
    }

    abstract fun openDestination(path: String)

    protected abstract fun currentScreen(): View

    protected open fun leaveRoot(): Boolean = false

    protected open fun showTabs(shown: Boolean) = Unit

    // A season duel takes the whole screen on its side: no bars of the app or the system, and the phone held landscape.
    fun showArena(shown: Boolean) {
        topBar?.isVisible = !shown
        pullBeam?.isVisible = !shown
        findViewById<View>(R.id.status_backdrop).isVisible = !shown
        showTabs(!shown)
        val systemBars = WindowCompat.getInsetsController(window, window.decorView)
        if (shown) {
            systemBars.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            systemBars.hide(WindowInsetsCompat.Type.systemBars())
        } else {
            systemBars.show(WindowInsetsCompat.Type.systemBars())
        }
        requestedOrientation = if (shown) ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE else ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
    }

    protected fun setUpScreens() {
        topBar = findViewById<TopBarView>(R.id.top_bar).apply {
            onBack = { goBack() }
            onCapsules = { openDestination(CAPSULES_PATH) }
            onBell = { togglePanel("bell") }
            onMenu = { togglePanel("menu") }
        }
        pullBeam = findViewById(R.id.pull_beam)
        fitScreensBetweenStatusBarAndTabs()
        screenTransition = ScreenTransition(findViewById(R.id.screens))
        onBackPressedDispatcher.addCallback(this, backWithTransition)
    }

    override fun onStart() {
        super.onStart()
        if (topBar != null) TopBarState.listen(this, renderTopBar)
    }

    override fun onStop() {
        TopBarState.stopListening(renderTopBar)
        super.onStop()
    }

    override fun onRestart() {
        super.onRestart()
        announceScreenShown()
        announcedOnRestart = true
    }

    // The screen coming back from a screen-off or a pause never restarts; onResume follows onRestart, which already announced.
    override fun onResume() {
        super.onResume()
        if (!announcedOnRestart) announceScreenShown()
        announcedOnRestart = false
    }

    // A closing sheet, or pops and pushes run in one fragment transaction, restart no screen; the stack itself decides the left side.
    override fun onNavigatorReady(navigator: Navigator) {
        super.onNavigatorReady(navigator)
        navigator.host.navController.addOnDestinationChangedListener { _, _, _ ->
            window.decorView.post { if (navigator === delegate.currentNavigator) showLeftSide(navigator) }
        }
    }

    fun screenOnView(
        navigator: Navigator,
        screen: GamebleWebFragment? = navigator.takeIf { it.isReady() }?.currentDestination as? GamebleWebFragment
    ) {
        if (navigator !== delegate.currentNavigator) return
        showLeftSide(navigator)
        topBar?.hideBalance()
        setTopBarShown(true)
        topBar?.setDimmed(screen?.dialogOpen == true)
        showTabs(screen?.sheetOpen != true)
        playerTouchedScreen = false
    }

    fun screenTouched(navigator: Navigator) {
        if (navigator !== delegate.currentNavigator) return
        playerTouchedScreen = true
        topBarScroll.reset(navigator.session.webView.scrollY / resources.displayMetrics.density)
    }

    fun screenDialogChanged(navigator: Navigator, open: Boolean) {
        if (navigator === delegate.currentNavigator) topBar?.setDimmed(open)
    }

    fun screenSheetChanged(navigator: Navigator, open: Boolean) {
        if (navigator === delegate.currentNavigator) showTabs(!open)
    }

    fun screenLabelsChanged() {
        delegate.currentNavigator?.let(::showLeftSide)
    }

    private fun showLeftSide(navigator: Navigator) {
        val backLabel = if (navigator.isAtStartDestination()) {
            rootBackLabel
        } else {
            TopBarState.label(navigator.previousLocation) ?: getString(R.string.top_bar_back)
        }
        topBar?.show(backLabel?.let { TopBarView.Left.Back(it) } ?: TopBarView.Left.Home)
    }

    fun screenPulled(navigator: Navigator, progress: Float) {
        if (navigator !== delegate.currentNavigator) return
        if (progress > 0f) setTopBarShown(true)
        pullBeam?.showPull(progress)
    }

    fun screenRefreshing(navigator: Navigator, refreshing: Boolean) {
        if (navigator !== delegate.currentNavigator && refreshing) return
        if (refreshing) setTopBarShown(true)
        pullBeam?.showRefreshing(refreshing)
    }

    fun screenScrolled(navigator: Navigator, scrollY: Int) {
        if (navigator !== delegate.currentNavigator || !playerTouchedScreen) return
        topBarScroll.barShownAfterMovingTo(scrollY / resources.displayMetrics.density)?.let(::setTopBarShown)
    }

    private fun setTopBarShown(shown: Boolean) {
        val bar = topBar ?: return
        if (bar.onScreen == shown) return
        if (!shown) sendPanel(null)
        bar.setShown(shown)
    }

    fun topBarReported(navigator: Navigator, report: TopBarReport) {
        if (isOnView(navigator)) TopBarState.accept(this, report)
    }

    fun balanceReported(navigator: Navigator, amount: String, name: String) {
        if (isOnView(navigator)) topBar?.showBalance(amount, name)
    }

    private fun isOnView(navigator: Navigator) =
        navigator === delegate.currentNavigator && lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED)

    private fun togglePanel(panel: String) {
        val screen = delegate.currentNavigator?.takeIf { it.isReady() }?.currentDestination as? GamebleWebFragment
        if (screen?.pageReady == true) sendPanel(panel)
    }

    private fun sendPanel(panel: String?) {
        val wanted = panel?.let { "'$it'" } ?: "null"
        delegate.currentNavigator?.session?.webView?.evaluateJavascript(
            "window.dispatchEvent(new CustomEvent('gameble:top-bar-panel', { detail: { panel: $wanted } }))",
            null
        )
    }

    protected fun announceScreenShown() {
        delegate.currentNavigator?.session?.webView?.evaluateJavascript(SCREEN_SHOWN, null)
    }

    protected fun dropScreenTransition() = screenTransition.drop()

    fun leaveScreen(forward: Boolean) {
        screenTransition.leave(window, currentScreen(), forward)
    }

    fun screenArrived(page: View) {
        if (page.parent != null && isInside(page, currentScreen())) screenTransition.arrived(page)
    }

    private fun isInside(view: View, ancestor: View): Boolean =
        generateSequence(view) { it.parent as? View }.any { it === ancestor }

    fun goBack(): Boolean {
        val navigator = delegate.currentNavigator ?: return false
        if (navigator.isAtStartDestination()) return leaveRoot()
        leaveScreen(forward = false)
        navigator.pop()
        return true
    }

    private val backWithTransition = object : OnBackPressedCallback(true) {
        override fun handleOnBackPressed() {
            if (!goBack()) {
                isEnabled = false
                onBackPressedDispatcher.onBackPressed()
                isEnabled = true
            }
        }
    }

    fun showNativeSignIn() {
        TopBarState.clear(this)
        SignInActivity.open(this)
        finish()
    }

    fun requestPush(onlyFirstTime: Boolean, grant: (String?) -> Unit) {
        pendingGrant = grant
        val needsPermission = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        val pushPreferences = getSharedPreferences(PUSH_PREFERENCES, MODE_PRIVATE)
        when {
            !needsPermission -> fetchPushToken()
            onlyFirstTime && pushPreferences.getBoolean(PERMISSION_ASKED, false) -> finishGrant(null)
            else -> {
                pushPreferences.edit().putBoolean(PERMISSION_ASKED, true).apply()
                notificationPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
        }
    }

    private fun fetchPushToken() {
        val token = runCatching { FirebaseMessaging.getInstance().token }.getOrNull() ?: return finishGrant(null)
        token.addOnCompleteListener { task -> finishGrant(if (task.isSuccessful) task.result else null) }
    }

    private fun finishGrant(token: String?) {
        pendingGrant?.invoke(token)
        pendingGrant = null
    }

    private fun fitScreensBetweenStatusBarAndTabs() {
        ViewCompat.setOnApplyWindowInsetsListener(findViewById(R.id.screens)) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            view.setPadding(bars.left, bars.top, bars.right, if (tabsShown) 0 else bars.bottom)
            topBar?.clearSystemBars(bars)
            pullBeam?.updateLayoutParams<ViewGroup.MarginLayoutParams> {
                topMargin = bars.top + resources.getDimensionPixelSize(R.dimen.top_bar_height)
            }
            findViewById<View>(R.id.status_backdrop).updateLayoutParams { height = bars.top }
            WindowInsetsCompat.Builder(insets)
                .setInsets(WindowInsetsCompat.Type.systemBars(), Insets.NONE)
                .setInsets(WindowInsetsCompat.Type.displayCutout(), Insets.NONE)
                .build()
        }
    }

    private companion object {
        const val SCREEN_SHOWN = "window.dispatchEvent(new CustomEvent('gameble:screen-shown'))"
        const val CAPSULES_PATH = "/booster"
        const val PUSH_PREFERENCES = "push"
        const val PERMISSION_ASKED = "permission_asked"
    }
}
