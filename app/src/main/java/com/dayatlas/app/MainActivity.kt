package com.dayatlas.app

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.View
import android.widget.Toast
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AlertDialog
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.recyclerview.widget.LinearLayoutManager
import com.dayatlas.app.data.DayNoteDialog
import com.dayatlas.app.data.DayPhotoAdd
import com.dayatlas.app.data.DayRecord
import com.dayatlas.app.data.DayStore
import com.dayatlas.app.data.DayTitle
import com.dayatlas.app.data.DwellStops
import com.dayatlas.app.data.Geo
import com.dayatlas.app.data.JumpCleanupDialog
import com.dayatlas.app.data.JumpFilter
import com.dayatlas.app.data.PhotoStore
import com.dayatlas.app.data.PhotoViewerDialog
import com.dayatlas.app.data.PointNoteDialog
import com.dayatlas.app.data.RangeStats
import com.dayatlas.app.data.SpeedStats
import com.dayatlas.app.data.TrackHeal
import com.dayatlas.app.data.TrackPoint
import com.dayatlas.app.data.TrackPointLookup
import com.dayatlas.app.billing.PromoCode
import com.dayatlas.app.billing.SubscriptionManager
import com.dayatlas.app.databinding.ActivityMainBinding
import com.dayatlas.app.export.GpxExportDialog
import com.dayatlas.app.location.Intents
import com.dayatlas.app.location.PermissionHelper
import com.dayatlas.app.location.TrackingController
import com.dayatlas.app.prefs.AppPrefs
import com.dayatlas.app.route.DayStatKind
import com.dayatlas.app.route.DayStatsAdapter
import com.dayatlas.app.route.MapTiles
import com.dayatlas.app.route.RouteDayRow
import com.dayatlas.app.route.RouteMapController
import com.dayatlas.app.route.RoutesAdapter
import com.dayatlas.app.stats.StatsRange
import com.dayatlas.app.update.UpdateCheckRunner
import com.dayatlas.app.update.UpdateInstaller
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import android.view.LayoutInflater
import android.widget.TextView

class MainActivity : DayAtlasActivity() {
    private lateinit var binding: ActivityMainBinding
    private lateinit var prefs: AppPrefs
    private val store by lazy { DayStore(this) }
    private val photoStore by lazy { PhotoStore(this) }
    private val dayStatsAdapter = DayStatsAdapter { newOrder ->
        persistDayStatsOrder(newOrder)
    }
    private val routesAdapter = RoutesAdapter(
        onOpen = { date ->
            startActivity(
                DayDetailActivity.intent(
                    this,
                    DayTitle.iso(date),
                    DayDetailActivity.RETURN_ROUTES,
                ),
            )
        },
        onExport = { date -> GpxExportDialog.show(this, store, date) },
    )
    private var pendingStart = false
    private var askedBatteryThisSession = false
    private var askedExactThisSession = false
    private var mapDate: LocalDate = DayTitle.localToday()
    private var mapFullscreen = false
    private val mapFullscreenBackCallback = object : OnBackPressedCallback(false) {
        override fun handleOnBackPressed() {
            setMapFullscreen(false)
        }
    }
    private var mapPhotos: List<String> = emptyList()
    private var statsRange: StatsRange = StatsRange.LAST_7
    /** When [statsRange] is ALL, null = month list; otherwise days for that month. */
    private var statsDrillMonth: YearMonth? = null
    private var statsRecords: List<DayRecord> = emptyList()
    private val uiHandler = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private val refreshGeneration = AtomicInteger(0)
    private val debouncedFullRefresh = Runnable { refresh(rebuildMap = false) }
    private val debouncedMapRebuild = Runnable { refresh(rebuildMap = true) }
    private var pendingLiveGeometry: Intent? = null
    private var liveGeometryUpdates = 0
    private val debouncedLiveMap = Runnable {
        val intent = pendingLiveGeometry
        pendingLiveGeometry = null
        if (intent != null) applyLivePoint(intent, updateMap = true)
    }

    private val locationLauncher = registerForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions(),
    ) { granted ->
        val ok = granted[Manifest.permission.ACCESS_FINE_LOCATION] == true ||
            granted[Manifest.permission.ACCESS_COARSE_LOCATION] == true
        if (ok) {
            continuePermissionChain()
        } else {
            pendingStart = false
            Toast.makeText(this, R.string.need_location, Toast.LENGTH_LONG).show()
            refresh()
        }
    }

    private val backgroundLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { continuePermissionChain() }

    private val notificationLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { continuePermissionChain() }

    /** Non-null while attaching a photo to a dwell stop instead of the day strip. */
    private var pendingDwellPhotoKey: Long? = null

    private val pickPhotoLauncher = registerForActivityResult(
        ActivityResultContracts.GetContent(),
    ) { uri ->
        if (uri == null) {
            pendingDwellPhotoKey = null
            return@registerForActivityResult
        }
        ingestPhoto(uri)
    }

    private var pendingCameraCapture: DayPhotoAdd.CaptureTarget? = null

    private val takePhotoLauncher = registerForActivityResult(
        ActivityResultContracts.TakePicture(),
    ) { success ->
        val capture = pendingCameraCapture
        pendingCameraCapture = null
        if (success && capture != null) {
            ingestPhoto(capture.uri) { capture.file.delete() }
        } else {
            capture?.file?.delete()
            pendingDwellPhotoKey = null
        }
    }

    private val pointReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent == null) return
            // Same-place ticks only need clock / interval text — never rebuild map.
            if (!intent.getBooleanExtra(Intents.EXTRA_GEOMETRY_CHANGED, true)) {
                applyLivePoint(intent, updateMap = false)
                return
            }
            // Geometry changed: nudge polyline if possible; coalesce rapid ticks.
            pendingLiveGeometry = intent
            uiHandler.removeCallbacks(debouncedLiveMap)
            uiHandler.postDelayed(debouncedLiveMap, LIVE_MAP_DEBOUNCE_MS)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (BuildConfig.PAYWALL_ENABLED &&
            !AppPrefs(this).subscriptionActive &&
            !PromoCode.isActive(this)
        ) {
            startActivity(Intent(this, PaywallActivity::class.java))
            finish()
            return
        }
        binding = ActivityMainBinding.inflate(layoutInflater)
        setContentView(binding.root)
        prefs = AppPrefs(this)

        MapTiles.configure(binding.routeMap)

        onBackPressedDispatcher.addCallback(this, mapFullscreenBackCallback)
        binding.mapExitFullscreen.setOnClickListener { setMapFullscreen(false) }
        binding.mapCenterButton.setOnClickListener { centerMapOnMe() }
        // Empty-state label sits above the MapView and would otherwise swallow taps.
        binding.emptyState.setOnClickListener { setMapFullscreen(true) }
        if (savedInstanceState?.getBoolean(STATE_MAP_FULLSCREEN) == true) {
            setMapFullscreen(true, refreshMapAfter = false)
        }

        binding.todayStats.adapter = dayStatsAdapter
        dayStatsAdapter.attachTo(binding.todayStats, spanCount = DayStatsAdapter.GRID_SPAN)
        // Reserve the grid's real row count (hence height) before the very
        // first layout pass with placeholder values — the actual numbers
        // come from the async refresh() below. Without this, the very first
        // layout runs with an empty (0-row) grid, the map's weighted pane
        // gets that space instead, and only shrinks back once refresh()
        // populates the grid a frame later — the exact "tall white hole
        // with a thin tile strip" RouteMapController's own refit logic is
        // fighting. Reserving the row count up front means the map's pane
        // is already correctly sized on frame one, so there is nothing
        // left for it to resize into once real data arrives.
        submitStatsSkeleton()
        // Same reasoning as submitStatsSkeleton(): toggle/hint default to
        // VISIBLE in the XML and only get corrected once the async refresh()
        // below runs. prefs.dailyMode is already known synchronously, so set
        // them now instead of leaving another post-first-layout resize for
        // the map pane to absorb.
        if (prefs.dailyMode) {
            binding.toggle.visibility = View.GONE
            binding.hint.visibility = View.GONE
        } else {
            binding.hint.text = getString(R.string.manual_hint)
        }

        binding.bottomNav.setOnItemSelectedListener { item ->
            showTab(item.itemId)
            true
        }
        binding.bottomNav.selectedItemId = R.id.nav_daily
        applyOpenTab(intent)

        binding.moreSettings.setOnClickListener {
            startActivity(Intent(this, SettingsActivity::class.java))
        }
        binding.moreHelp.setOnClickListener {
            startActivity(Intent(this, HelpActivity::class.java))
        }
        binding.moreVersion.text = getString(R.string.current_version, BuildConfig.VERSION_NAME)

        setupStatsRangeChips()
        binding.routesList.layoutManager = LinearLayoutManager(this)
        binding.routesList.adapter = routesAdapter
        binding.routesExportRange.setOnClickListener {
            GpxExportDialog.show(this, store, mapDate)
        }

        binding.previousDay.setOnClickListener { shiftMapDay(-1) }
        binding.nextDay.setOnClickListener { shiftMapDay(1) }
        binding.fullscreenPrevDay.setOnClickListener { shiftMapDay(-1) }
        binding.fullscreenNextDay.setOnClickListener { shiftMapDay(1) }
        binding.goToday.setOnClickListener {
            mapDate = DayTitle.localToday()
            if (mapFullscreen) refresh() else refreshMap()
        }

        binding.mapJumpsButton.setOnClickListener {
            JumpCleanupDialog.show(
                this,
                store,
                DayTitle.iso(mapDate),
            ) { refresh() }
        }

        binding.dayNoteButton.setOnClickListener {
            DayNoteDialog.show(
                this,
                store,
                DayTitle.iso(mapDate),
            ) { refresh() }
        }

        binding.mapPhotosButton.setOnClickListener { onMapPhotosTap() }
        binding.mapPhotosButton.setOnLongClickListener {
            if (mapPhotos.size < PhotoStore.MAX_PHOTOS_PER_DAY) {
                promptAddPhoto()
                true
            } else {
                false
            }
        }

        binding.toggle.setOnClickListener {
            if (prefs.trackingEnabled) {
                TrackingController.stop(this, prefs)
                refresh()
            } else {
                ensurePermissionsThenStart()
            }
        }

        if (prefs.dailyMode) {
            // Günlük mod: onay diyaloğu yok; yalnızca sistem izinleri.
            ensurePermissionsThenStart()
        }

        maybeShowChangelog()
        checkForUpdate()
    }

    private fun maybeShowChangelog() {
        if (prefs.lastSeenBuildNoteVersion == BuildConfig.VERSION_NAME) return
        prefs.lastSeenBuildNoteVersion = BuildConfig.VERSION_NAME
        AlertDialog.Builder(this)
            .setTitle(getString(R.string.changelog_title, BuildConfig.VERSION_NAME))
            .setMessage(getString(R.string.build_note))
            .setPositiveButton(R.string.ok, null)
            .show()
    }

    /**
     * Best-effort background check; skipped for debug builds. Uses
     * applicationContext so RecentsHider finishing this activity does not
     * cancel the download. Install UI (if needed) is surfaced via notification
     * when the activity is no longer in the foreground.
     */
    private fun checkForUpdate() {
        // Prefer the midday alarm; only catch up here if noon already passed
        // and today was not checked (e.g. phone was off at 12:00).
        UpdateCheckRunner.maybeCheckAndDownload(this, prefs, requirePastMidday = true)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        applyOpenTab(intent)
    }

    /** Restore a tab when returning from day detail (stats / routes). */
    private fun applyOpenTab(intent: Intent?) {
        if (!::binding.isInitialized) return
        val tab = intent?.getIntExtra(EXTRA_OPEN_TAB, 0) ?: 0
        if (tab == 0) return
        intent?.removeExtra(EXTRA_OPEN_TAB)
        binding.bottomNav.selectedItemId = tab
    }

    override fun onStart() {
        super.onStart()
        ContextCompat.registerReceiver(
            this,
            pointReceiver,
            IntentFilter(Intents.ACTION_POINT_SAVED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        if (BuildConfig.PAYWALL_ENABLED) {
            // Catches a subscription that lapsed/was cancelled while this
            // activity was backgrounded - onCreate's gate only runs once.
            SubscriptionManager.refreshEntitlement(this) { entitled ->
                if (!entitled && !PromoCode.isActive(this) && !isFinishing) {
                    startActivity(Intent(this, PaywallActivity::class.java))
                    finish()
                }
            }
        }
        refresh()
    }

    override fun onResume() {
        super.onResume()
        if (binding.paneDaily.visibility == View.VISIBLE) {
            binding.routeMap.onResume()
        }
        UpdateInstaller.resumePending(this, offerUi = true)
        // onStart already refreshes; avoid a second full map rebuild here.
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean(STATE_MAP_FULLSCREEN, mapFullscreen)
    }

    override fun onPause() {
        binding.routeMap.onPause()
        super.onPause()
    }

    override fun onStop() {
        uiHandler.removeCallbacks(debouncedFullRefresh)
        uiHandler.removeCallbacks(debouncedMapRebuild)
        uiHandler.removeCallbacks(debouncedLiveMap)
        pendingLiveGeometry = null
        runCatching { unregisterReceiver(pointReceiver) }
        super.onStop()
    }

    override fun onDestroy() {
        if (::binding.isInitialized) {
            RouteMapController.clearLiveState(binding.routeMap)
        }
        io.shutdownNow()
        super.onDestroy()
    }

    private fun showTab(itemId: Int) {
        if (itemId != R.id.nav_daily && mapFullscreen) {
            setMapFullscreen(false, refreshMapAfter = false)
        }
        val daily = itemId == R.id.nav_daily
        binding.paneDaily.visibility = if (daily) View.VISIBLE else View.GONE
        binding.paneStats.visibility = if (itemId == R.id.nav_stats) View.VISIBLE else View.GONE
        binding.paneRoutes.visibility = if (itemId == R.id.nav_routes) View.VISIBLE else View.GONE
        binding.paneMore.visibility = if (itemId == R.id.nav_more) View.VISIBLE else View.GONE
        when (itemId) {
            R.id.nav_daily -> {
                binding.routeMap.onResume()
                refreshMap()
            }
            R.id.nav_stats -> {
                binding.routeMap.onPause()
                refreshStats()
            }
            R.id.nav_routes -> {
                binding.routeMap.onPause()
                refreshRoutes()
            }
            else -> binding.routeMap.onPause()
        }
    }

    /**
     * Expand the daily map: hide brand/nav chrome, keep a two-row stats strip
     * for the selected day, and show side arrows for day browsing. System Back
     * / [mapExitFullscreen] restores the normal day layout.
     */
    private fun setMapFullscreen(enabled: Boolean, refreshMapAfter: Boolean = true) {
        if (mapFullscreen == enabled) return
        mapFullscreen = enabled
        mapFullscreenBackCallback.isEnabled = enabled
        val chrome = if (enabled) View.GONE else View.VISIBLE
        binding.toolbar.visibility = chrome
        binding.dailyHeaderChrome.visibility = chrome
        binding.mapOverlay.visibility = chrome
        binding.bottomNav.visibility = chrome
        val fullscreenChrome = if (enabled) View.VISIBLE else View.GONE
        binding.mapExitFullscreen.visibility = fullscreenChrome
        binding.fullscreenPrevDay.visibility = fullscreenChrome
        binding.fullscreenNextDay.visibility = fullscreenChrome
        dayStatsAdapter.setTwoRowLayout(enabled)
        applyDailyHeaderFullscreenPadding(enabled)
        if (refreshMapAfter) refresh()
    }

    /**
     * In fullscreen the brand toolbar (which carries status-bar inset) is
     * hidden, so [dailyHeader] would sit under the clock. Pad it by the
     * status/cutout inset instead of the old 4 dp “tight” top.
     */
    private fun applyDailyHeaderFullscreenPadding(fullscreen: Boolean) {
        val header = binding.dailyHeader
        val density = resources.displayMetrics.density
        val padH = (12 * density).toInt()
        val padBottom = (4 * density).toInt()
        if (!fullscreen) {
            header.setPadding(padH, (12 * density).toInt(), padH, padBottom)
            return
        }
        val bars = ViewCompat.getRootWindowInsets(header)?.getInsets(
            WindowInsetsCompat.Type.statusBars() or WindowInsetsCompat.Type.displayCutout(),
        )
        val padTop = (bars?.top ?: 0) + (8 * density).toInt()
        header.setPadding(padH, padTop, padH, padBottom)
        ViewCompat.requestApplyInsets(header)
    }

    private fun shiftMapDay(delta: Int) {
        val today = DayTitle.localToday()
        val next = mapDate.plusDays(delta.toLong())
        if (next.isAfter(today)) return
        mapDate = next
        if (mapFullscreen) refresh() else refreshMap()
    }

    private fun refreshRoutes() {
        val rows = store.listDates().asReversed().mapNotNull { date ->
            val record = store.load(DayTitle.iso(date)) ?: return@mapNotNull null
            if (record.points.isEmpty()) return@mapNotNull null
            val speed = SpeedStats.compute(record.points)
            val distanceM = Geo.pathLengthMeters(record.points)
            // Geometry pins only — gpsCheckCount includes stationary refreshes
            // and made Samsung look like “2× GPS” next to a Doze-quiet phone.
            val pinCount = record.points.size
            val meta = if (speed.activeMillis > 0) {
                getString(
                    R.string.routes_day_meta,
                    DayTitle.formatDistance(distanceM),
                    pinCount,
                    DayTitle.formatDuration(speed.activeMillis),
                )
            } else {
                getString(
                    R.string.routes_day_meta_short,
                    DayTitle.formatDistance(distanceM),
                    pinCount,
                )
            }
            RouteDayRow(
                date = date,
                title = DayTitle.format(date),
                meta = meta,
                hasNote = !record.note.isNullOrEmpty(),
            )
        }
        routesAdapter.submit(rows)
        binding.routesEmpty.visibility = if (rows.isEmpty()) View.VISIBLE else View.GONE
        binding.routesList.visibility = if (rows.isEmpty()) View.GONE else View.VISIBLE
    }

    private fun setupStatsRangeChips() {
        binding.chipRange7.isChecked = true
        binding.statsRangeChips.setOnCheckedStateChangeListener { _, checkedIds ->
            val id = checkedIds.firstOrNull() ?: return@setOnCheckedStateChangeListener
            statsRange = when (id) {
                R.id.chipRangeToday -> StatsRange.TODAY
                R.id.chipRange7 -> StatsRange.LAST_7
                R.id.chipRange30 -> StatsRange.LAST_30
                R.id.chipRangeMonth -> StatsRange.THIS_MONTH
                R.id.chipRangeAll -> StatsRange.ALL
                else -> return@setOnCheckedStateChangeListener
            }
            statsDrillMonth = null
            refreshStats()
        }
        binding.statsMonthBack.setOnClickListener {
            statsDrillMonth = null
            renderStatsBreakdown()
        }
    }

    private fun refreshStats() {
        val today = DayTitle.localToday()
        val dates = store.listDates()
        val bounds = statsRange.bounds(today, dates.firstOrNull())
        if (bounds == null) {
            statsRecords = emptyList()
            statsDrillMonth = null
            bindStatsSummary(RangeStats.Summary.EMPTY, rangeLabel = null)
            return
        }
        val (from, to) = bounds
        val records = store.loadRange(from, to)
        statsRecords = records
        if (statsRange != StatsRange.ALL) {
            statsDrillMonth = null
        } else if (statsDrillMonth != null) {
            val stillPresent = records.any {
                runCatching { YearMonth.from(LocalDate.parse(it.date)) }.getOrNull() == statsDrillMonth
            }
            if (!stillPresent) statsDrillMonth = null
        }
        val label = if (from == to) {
            getString(R.string.stats_range_label_single, formatStatsDay(from))
        } else {
            getString(
                R.string.stats_range_label,
                formatStatsDay(from),
                formatStatsDay(to),
            )
        }
        bindStatsSummary(RangeStats.summarize(records), label)
    }

    private fun bindStatsSummary(summary: RangeStats.Summary, rangeLabel: String?) {
        binding.statsRangeLabel.text = rangeLabel.orEmpty()
        val empty = summary.dayCount == 0
        binding.statsEmpty.visibility = if (empty) View.VISIBLE else View.GONE
        binding.statsTotalDistance.text =
            if (empty) getString(R.string.em_dash) else DayTitle.formatDistance(summary.totalDistanceMeters)
        binding.statsActiveDays.text =
            if (empty) getString(R.string.em_dash) else summary.dayCount.toString()
        binding.statsMaxSpeed.text =
            if (empty || summary.maxSpeedKmh <= 0) {
                getString(R.string.em_dash)
            } else {
                DayTitle.formatSpeed(summary.maxSpeedKmh)
            }
        binding.statsActiveDuration.text =
            if (empty || summary.activeMillis <= 0) {
                getString(R.string.em_dash)
            } else {
                DayTitle.formatDuration(summary.activeMillis)
            }
        binding.statsAvgSpeed.text =
            if (empty || summary.avgSpeedKmh <= 0) {
                getString(R.string.em_dash)
            } else {
                DayTitle.formatSpeed(summary.avgSpeedKmh)
            }
        binding.statsPointsBest.text = when {
            empty -> getString(R.string.em_dash)
            summary.bestDayIso != null -> getString(
                R.string.stats_points_and_best,
                summary.totalPoints,
                formatStatsDay(LocalDate.parse(summary.bestDayIso)),
                DayTitle.formatDistance(summary.bestDayDistanceMeters),
            )
            else -> getString(R.string.stats_points_only, summary.totalPoints)
        }
        renderStatsBreakdown()
    }

    private fun renderStatsBreakdown() {
        val container = binding.statsDailyBars
        container.removeAllViews()
        val showMonths = statsRange == StatsRange.ALL && statsDrillMonth == null
        val drill = statsDrillMonth
        binding.statsMonthBack.visibility =
            if (statsRange == StatsRange.ALL && drill != null) View.VISIBLE else View.GONE
        binding.statsBreakdownTitle.text = when {
            showMonths -> getString(R.string.stats_monthly_breakdown)
            drill != null -> getString(
                R.string.stats_month_days_heading,
                DayTitle.formatMonthYear(drill.atDay(1)),
            )
            else -> getString(R.string.stats_daily_breakdown)
        }
        if (statsRecords.isEmpty()) return

        if (showMonths) {
            renderMonthBars(RangeStats.byMonth(statsRecords))
            return
        }

        val dayRows = if (drill != null) {
            statsRecords
                .filter {
                    runCatching { YearMonth.from(LocalDate.parse(it.date)) }.getOrNull() == drill
                }
                .map { it.date to it.distanceMeters }
        } else {
            // Shorter ranges: keep the strip readable.
            RangeStats.summarize(statsRecords).dailyDistances.takeLast(60)
        }
        renderDayBars(dayRows)
    }

    private fun renderMonthBars(months: List<RangeStats.MonthTotal>) {
        if (months.isEmpty()) return
        val maxMeters = months.maxOf { it.totalDistanceMeters }.coerceAtLeast(1.0)
        val inflater = LayoutInflater.from(this)
        val container = binding.statsDailyBars
        for (month in months) {
            val row = inflater.inflate(R.layout.item_stats_day_bar, container, false)
            row.findViewById<TextView>(R.id.barDayLabel).text =
                DayTitle.formatMonthYear(month.yearMonth.atDay(1))
            row.findViewById<TextView>(R.id.barDayValue).text =
                if (month.totalDistanceMeters <= 0) {
                    getString(R.string.em_dash)
                } else {
                    DayTitle.formatDistance(month.totalDistanceMeters)
                }
            val fill = row.findViewById<View>(R.id.barFill)
            val meters = month.totalDistanceMeters
            fill.post {
                val trackWidth = (fill.parent as View).width
                val lp = fill.layoutParams
                lp.width = ((meters / maxMeters) * trackWidth).toInt()
                    .coerceAtLeast(if (meters > 0) 4 else 0)
                fill.layoutParams = lp
            }
            row.isClickable = true
            row.isFocusable = true
            row.setOnClickListener {
                statsDrillMonth = month.yearMonth
                renderStatsBreakdown()
            }
            container.addView(row)
        }
    }

    private fun renderDayBars(rows: List<Pair<String, Double>>) {
        if (rows.isEmpty()) return
        val maxMeters = rows.maxOf { it.second }.coerceAtLeast(1.0)
        val inflater = LayoutInflater.from(this)
        val container = binding.statsDailyBars
        for ((iso, meters) in rows) {
            val row = inflater.inflate(R.layout.item_stats_day_bar, container, false)
            row.findViewById<TextView>(R.id.barDayLabel).text =
                formatStatsDay(LocalDate.parse(iso))
            row.findViewById<TextView>(R.id.barDayValue).text =
                if (meters <= 0) getString(R.string.em_dash) else DayTitle.formatDistance(meters)
            val fill = row.findViewById<View>(R.id.barFill)
            fill.post {
                val trackWidth = (fill.parent as View).width
                val lp = fill.layoutParams
                lp.width = ((meters / maxMeters) * trackWidth).toInt()
                    .coerceAtLeast(if (meters > 0) 4 else 0)
                fill.layoutParams = lp
            }
            row.isClickable = true
            row.isFocusable = true
            row.setOnClickListener {
                startActivity(
                    DayDetailActivity.intent(
                        this,
                        iso,
                        DayDetailActivity.RETURN_STATS,
                    ),
                )
            }
            container.addView(row)
        }
    }

    private fun formatStatsDay(date: LocalDate): String = DayTitle.formatShort(date)

    private fun ensurePermissionsThenStart() {
        pendingStart = true
        continuePermissionChain()
    }

    private fun continuePermissionChain() {
        if (!PermissionHelper.hasLocation(this)) {
            // Permission UI is not started via startActivity, so mark retain
            // explicitly - otherwise RecentsHider would tear the task down
            // while the system dialog is up.
            RecentsHider.retainForExternalNavigation()
            locationLauncher.launch(PermissionHelper.foregroundLocationPermissions())
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !PermissionHelper.hasBackgroundLocation(this)
        ) {
            RecentsHider.retainForExternalNavigation()
            backgroundLauncher.launch(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !PermissionHelper.hasNotifications(this)
        ) {
            RecentsHider.retainForExternalNavigation()
            notificationLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
            return
        }
        maybeRequestBatteryExemption()
        maybeRequestExactAlarms()
        if (pendingStart || prefs.dailyMode) {
            TrackingController.start(this, prefs, sampleSoon = true)
        }
        pendingStart = false
        refresh()
    }

    private fun maybeRequestBatteryExemption() {
        if (askedBatteryThisSession) return
        if (PermissionHelper.isIgnoringBatteryOptimizations(this)) return
        askedBatteryThisSession = true
        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
            data = Uri.parse("package:$packageName")
        }
        runCatching { startActivity(intent) }
    }

    private fun maybeRequestExactAlarms() {
        if (askedExactThisSession) return
        if (PermissionHelper.canScheduleExactAlarms(this)) return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        askedExactThisSession = true
        val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
            data = Uri.parse("package:$packageName")
        }
        runCatching { startActivity(intent) }
    }

    private fun refresh(rebuildMap: Boolean = true) {
        val today = DayTitle.localToday()
        if (mapDate.isAfter(today)) mapDate = today
        val mapDateSnapshot = mapDate
        val generation = refreshGeneration.incrementAndGet()
        val dailyMode = prefs.dailyMode
        val trackingEnabled = prefs.trackingEnabled
        val orderRaw = prefs.dayStatsOrderRaw
        val intervalSeconds = prefs.effectiveIntervalSeconds
        val dailyVisible = binding.paneDaily.visibility == View.VISIBLE

        io.execute {
            val record = store.loadToday()
            val mapRecord = if (mapDateSnapshot == today) {
                record
            } else {
                store.load(DayTitle.iso(mapDateSnapshot))
            }
            // Rebuild path for drawing only — never rewrite JSON here (that
            // once preferred the first cluster and erased a real trip).
            val mapPoints = TrackHeal.withoutReconnectTeleports(
                mapRecord?.points.orEmpty(),
            )
            val jumps = JumpFilter.findJumps(mapPoints)
            val dwells = if (prefs.showDwellStops) DwellStops.find(mapPoints) else emptyList()
            val todayPoints = TrackHeal.withoutReconnectTeleports(record.points)
            val todaySpeed = SpeedStats.compute(todayPoints)
            val mapSpeed = if (mapDateSnapshot == today) {
                todaySpeed
            } else {
                SpeedStats.compute(mapPoints)
            }
            uiHandler.post {
                if (isDestroyed || generation != refreshGeneration.get()) return@post
                applyTodayChrome(
                    record,
                    todayPoints,
                    dailyMode,
                    trackingEnabled,
                    orderRaw,
                    intervalSeconds,
                    todaySpeed,
                )
                // Fullscreen strip shows the selected day (not always today).
                if (mapFullscreen) {
                    bindDayStats(mapRecord, mapPoints, mapSpeed, intervalSeconds, orderRaw)
                }
                if (!dailyVisible) return@post
                if (rebuildMap) {
                    applyMapPane(mapDateSnapshot, mapRecord, mapPoints, jumps, dwells, fitCamera = true)
                } else {
                    applyMapLabels(mapDateSnapshot, mapRecord, mapPoints, jumps)
                }
            }
        }
    }

    private fun applyMapLabels(
        date: LocalDate,
        record: DayRecord?,
        points: List<TrackPoint>,
        jumps: List<JumpFilter.Jump>,
    ) {
        val today = DayTitle.localToday()
        val title = DayTitle.format(date)
        binding.mapDayTitle.text = title
        // Fullscreen hides status/toggle chrome — keep the selected day on top.
        if (mapFullscreen) {
            binding.dayTitle.text = title
        }
        binding.nextDay.isEnabled = date < today
        binding.fullscreenNextDay.isEnabled = date < today
        binding.goToday.visibility = if (date == today) View.GONE else View.VISIBLE
        // Bugün zaten üstteki kartlarda özet var — aynı şeridi gizleyip haritaya yer aç.
        binding.mapDayStats.visibility = if (date == today) View.GONE else View.VISIBLE
        val emDash = getString(R.string.em_dash)
        binding.mapDistance.text = if (points.isEmpty()) {
            emDash
        } else {
            // Always recompute — stored distanceMeters can still include
            // pre-1.1.24 airplane reconnect hops.
            DayTitle.formatDistance(Geo.pathLengthMeters(points))
        }
        binding.mapLastPoint.text = points.lastOrNull()?.let { point ->
            Instant.ofEpochMilli(point.lastTimeMillis)
                .atZone(ZoneId.systemDefault())
                .toLocalTime()
                .format(TIME_FMT)
        } ?: emDash
        binding.mapPointCount.text = (record?.checkCount ?: points.size).toString()
        binding.dayNoteButton.imageTintList = ContextCompat.getColorStateList(
            this,
            if (record?.note.isNullOrEmpty()) R.color.md_theme_on_surface else R.color.status_on,
        )
        binding.mapJumpsButton.visibility = if (jumps.isEmpty()) View.GONE else View.VISIBLE
        applyDayPhotos(DayTitle.iso(date), record?.photos.orEmpty())
    }

    private fun onMapPhotosTap() {
        val dateIso = DayTitle.iso(mapDate)
        when {
            mapPhotos.isEmpty() -> promptAddPhoto()
            else -> {
                val name = mapPhotos.first()
                PhotoViewerDialog.show(this, store, photoStore, dateIso, name) { refresh() }
            }
        }
    }

    private fun promptAddPhoto(dwellKey: Long? = null) {
        pendingDwellPhotoKey = dwellKey
        DayPhotoAdd.showSourceChooser(
            activity = this,
            onCamera = {
                val capture = DayPhotoAdd.createCaptureTarget(this)
                pendingCameraCapture = capture
                takePhotoLauncher.launch(capture.uri)
            },
            onGallery = { pickPhotoLauncher.launch("image/*") },
        )
    }

    private fun ingestPhoto(uri: Uri, after: (() -> Unit)? = null) {
        val dateIso = DayTitle.iso(mapDate)
        val dwellKey = pendingDwellPhotoKey
        pendingDwellPhotoKey = null
        if (dwellKey != null) {
            photoStore.importPhotoFileAsync(dateIso, uri) { name ->
                after?.invoke()
                if (name == null) {
                    Toast.makeText(this, R.string.day_photo_add_failed, Toast.LENGTH_SHORT).show()
                } else {
                    val previous = store.load(dateIso)?.dwellPhotos?.get(dwellKey)
                    if (previous != null && previous != name) {
                        photoStore.deletePhotoFiles(dateIso, previous)
                    }
                    store.setDwellPhoto(dateIso, dwellKey, name)
                }
                refresh(rebuildMap = true)
            }
        } else {
            photoStore.addPhotoAsync(dateIso, uri, store) { ok ->
                after?.invoke()
                if (!ok) {
                    Toast.makeText(this, R.string.day_photo_add_failed, Toast.LENGTH_SHORT).show()
                }
                refresh()
            }
        }
    }

    private fun applyDayPhotos(dateIso: String, photos: List<String>) {
        mapPhotos = photos
        val hasPhotos = photos.isNotEmpty()
        binding.mapPhotosButton.alpha = if (hasPhotos) 1f else 0.45f
        binding.mapPhotosButton.imageTintList = ContextCompat.getColorStateList(
            this,
            if (hasPhotos) R.color.status_on else R.color.md_theme_on_surface,
        )
        binding.mapPhotosButton.contentDescription = getString(
            if (hasPhotos) R.string.day_photo_thumbnail else R.string.day_photo_add,
        )
    }

    private fun applyTodayChrome(
        record: DayRecord,
        todayPoints: List<TrackPoint>,
        dailyMode: Boolean,
        trackingEnabled: Boolean,
        orderRaw: String?,
        intervalSeconds: Int,
        todaySpeed: SpeedStats.Stats,
    ) {
        // Outside fullscreen the top title is always "today". In fullscreen
        // applyMapLabels owns dayTitle so left/right day browse stays labeled.
        if (!mapFullscreen) {
            // record.title is whatever locale was active when this day's file
            // was first written — format fresh so it follows the app language.
            binding.dayTitle.text = DayTitle.format(LocalDate.parse(record.date))
        }
        val recording = trackingEnabled || dailyMode
        binding.status.text = when {
            dailyMode -> getString(R.string.status_daily)
            recording -> getString(R.string.status_recording)
            else -> getString(R.string.status_stopped)
        }
        binding.status.setTextColor(
            ContextCompat.getColor(
                this,
                if (recording) R.color.status_on else R.color.status_off,
            ),
        )
        if (dailyMode) {
            binding.toggle.visibility = View.GONE
            binding.hint.visibility = View.GONE
        } else {
            binding.toggle.visibility = View.VISIBLE
            binding.toggle.setText(if (trackingEnabled) R.string.stop else R.string.start)
            binding.hint.visibility = View.VISIBLE
            binding.hint.text = getString(R.string.manual_hint)
        }

        if (!mapFullscreen) {
            bindDayStats(record, todayPoints, todaySpeed, intervalSeconds, orderRaw)
        }
    }

    private fun bindDayStats(
        record: DayRecord?,
        points: List<TrackPoint>,
        speed: SpeedStats.Stats,
        intervalSeconds: Int,
        orderRaw: String?,
    ) {
        val values = dayStatValues(record, points, speed, intervalSeconds)
        val order = DayStatKind.parseOrder(orderRaw)
        dayStatsAdapter.submit(
            order.map { it to (values[it] ?: getString(R.string.em_dash)) },
        )
    }

    /**
     * Live GPS tick: update labels from broadcast extras. Optionally extend
     * the polyline without a full overlay clear / zoom (ANR / blank map).
     */
    private fun applyLivePoint(intent: Intent, updateMap: Boolean) {
        val dateIso = intent.getStringExtra(Intents.EXTRA_DATE_ISO) ?: return
        val geometryCount = intent.getIntExtra(Intents.EXTRA_POINT_COUNT, -1)
        val checkCount = intent.getIntExtra(Intents.EXTRA_CHECK_COUNT, -1).let { stored ->
            if (stored >= 0) stored else geometryCount
        }
        val distanceM = intent.getDoubleExtra(Intents.EXTRA_DISTANCE_M, Double.NaN)
        val timeMillis = intent.getLongExtra(Intents.EXTRA_TIME_MILLIS, -1L)
        val lat = intent.getDoubleExtra(Intents.EXTRA_LAT, Double.NaN)
        val lon = intent.getDoubleExtra(Intents.EXTRA_LON, Double.NaN)
        if (geometryCount < 0 || timeMillis < 0L || distanceM.isNaN() || lat.isNaN() || lon.isNaN()) {
            // Older broadcast without extras — fall back to a full refresh.
            uiHandler.removeCallbacks(debouncedMapRebuild)
            uiHandler.postDelayed(debouncedMapRebuild, LIVE_MAP_DEBOUNCE_MS)
            return
        }

        val today = DayTitle.localToday()
        val todayIso = DayTitle.iso(today)
        // Don't overwrite a past day's fullscreen strip with live today ticks.
        if (dateIso == todayIso && (!mapFullscreen || mapDate == today)) {
            val emDash = getString(R.string.em_dash)
            val timeText = Instant.ofEpochMilli(timeMillis)
                .atZone(ZoneId.systemDefault())
                .toLocalTime()
                .format(TIME_FMT)
            val distanceText = if (checkCount <= 0) emDash else DayTitle.formatDistance(distanceM)
            val intervalText = formatGpsInterval(prefs.effectiveIntervalSeconds)
            // Patch visible today cards without recomputing SpeedStats on main.
            patchTodayStat(DayStatKind.LAST_POINT, timeText)
            patchTodayStat(DayStatKind.POINT_COUNT, checkCount.toString())
            patchTodayStat(DayStatKind.DISTANCE, distanceText)
            patchTodayStat(DayStatKind.GPS_INTERVAL, intervalText)
        }

        if (mapDate != DayTitle.localToday() || DayTitle.iso(mapDate) != dateIso) {
            return
        }
        val emDash = getString(R.string.em_dash)
        binding.mapLastPoint.text = Instant.ofEpochMilli(timeMillis)
            .atZone(ZoneId.systemDefault())
            .toLocalTime()
            .format(TIME_FMT)
        binding.mapPointCount.text = checkCount.toString()
        binding.mapDistance.text = if (checkCount <= 0) emDash else DayTitle.formatDistance(distanceM)

        if (!updateMap || binding.paneDaily.visibility != View.VISIBLE) return

        val ok = RouteMapController.updateLive(
            map = binding.routeMap,
            context = this,
            dateIso = dateIso,
            lat = lat,
            lon = lon,
            pointCount = geometryCount,
        )
        if (!ok) {
            // First point of the day / state lost — one full rebuild off main.
            uiHandler.removeCallbacks(debouncedMapRebuild)
            uiHandler.postDelayed(debouncedMapRebuild, LIVE_MAP_DEBOUNCE_MS)
            return
        }
        // Occasional full refresh keeps max/avg speed cards honest without
        // rebuilding the map on every GPS tick.
        liveGeometryUpdates++
        if (liveGeometryUpdates >= FULL_REFRESH_EVERY_LIVE_UPDATES) {
            liveGeometryUpdates = 0
            uiHandler.removeCallbacks(debouncedFullRefresh)
            uiHandler.postDelayed(debouncedFullRefresh, FULL_REFRESH_DELAY_MS)
        }
    }

    private fun patchTodayStat(kind: DayStatKind, value: String) {
        val items = dayStatsAdapter.currentItems()
        val index = items.indexOfFirst { it.first == kind }
        if (index < 0) return
        if (items[index].second == value) return
        dayStatsAdapter.updateValueAt(index, value)
    }

    private fun refreshMap() {
        val mapDateSnapshot = mapDate
        val generation = refreshGeneration.incrementAndGet()
        io.execute {
            val dateIso = DayTitle.iso(mapDateSnapshot)
            val record = store.load(dateIso)
            val points = TrackHeal.withoutReconnectTeleports(record?.points.orEmpty())
            val jumps = JumpFilter.findJumps(points)
            val dwells = if (prefs.showDwellStops) DwellStops.find(points) else emptyList()
            uiHandler.post {
                if (isDestroyed || generation != refreshGeneration.get()) return@post
                applyMapPane(mapDateSnapshot, record, points, jumps, dwells, fitCamera = true)
            }
        }
    }

    private fun applyMapPane(
        date: LocalDate,
        record: DayRecord?,
        points: List<TrackPoint>,
        jumps: List<JumpFilter.Jump>,
        dwellStops: List<DwellStops.Stop>,
        fitCamera: Boolean,
    ) {
        applyMapLabels(date, record, points, jumps)
        val dateIso = DayTitle.iso(date)

        val activeDwellKeys = buildSet {
            record?.dwellNotes?.keys?.let { addAll(it) }
            record?.dwellPhotos?.keys?.let { addAll(it) }
        }
        RouteMapController.show(
            map = binding.routeMap,
            context = this,
            points = points,
            emptyState = binding.emptyState,
            dateIso = dateIso,
            jumps = jumps,
            dwellStops = dwellStops,
            activeDwellKeys = activeDwellKeys,
            fitCamera = fitCamera,
            onJumpTap = { jump ->
                JumpCleanupDialog.confirmDelete(
                    this,
                    store,
                    dateIso,
                    jump,
                ) { refresh(rebuildMap = true) }
            },
            onDwellTap = { stop ->
                PointNoteDialog.showForDwell(
                    activity = this,
                    store = store,
                    photoStore = photoStore,
                    dateIso = dateIso,
                    stop = stop,
                    onAddPhoto = { promptAddPhoto(dwellKey = stop.noteKey) },
                    onChanged = { refresh(rebuildMap = true) },
                )
            },
            // Compact: any map tap expands. Fullscreen: tap near track for notes.
            onTrackPointTap = if (mapFullscreen) {
                { point -> openPointOrDwellNote(dateIso, points, dwellStops, point) }
            } else {
                null
            },
            onMapTap = if (mapFullscreen) {
                null
            } else {
                { setMapFullscreen(true) }
            },
        )
    }

    private fun centerMapOnMe() {
        val dateIso = DayTitle.iso(mapDate)
        io.execute {
            val here = lastKnownLocation()
            val fallback = store.load(dateIso)?.points?.lastOrNull()
            val lat = here?.latitude ?: fallback?.lat
            val lon = here?.longitude ?: fallback?.lon
            uiHandler.post {
                if (isDestroyed) return@post
                if (lat == null || lon == null) {
                    Toast.makeText(this, R.string.map_center_unavailable, Toast.LENGTH_SHORT).show()
                    return@post
                }
                RouteMapController.centerOn(binding.routeMap, lat, lon)
            }
        }
    }

    private fun lastKnownLocation(): android.location.Location? {
        if (!PermissionHelper.hasLocation(this)) return null
        val manager = getSystemService(android.location.LocationManager::class.java) ?: return null
        val providers = buildList {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                add(android.location.LocationManager.FUSED_PROVIDER)
            }
            add(android.location.LocationManager.GPS_PROVIDER)
            add(android.location.LocationManager.NETWORK_PROVIDER)
            add(android.location.LocationManager.PASSIVE_PROVIDER)
        }
        return providers.mapNotNull { provider ->
            runCatching { manager.getLastKnownLocation(provider) }.getOrNull()
        }.maxByOrNull { it.time }
    }

    private fun openPointOrDwellNote(
        dateIso: String,
        points: List<TrackPoint>,
        dwellStops: List<DwellStops.Stop>,
        point: TrackPoint,
    ) {
        val index = points.indexOfFirst {
            it.timeMillis == point.timeMillis && it.lat == point.lat && it.lon == point.lon
        }
        val dwell = if (index >= 0) TrackPointLookup.dwellCovering(dwellStops, index) else null
        if (dwell != null) {
            PointNoteDialog.showForDwell(
                activity = this,
                store = store,
                photoStore = photoStore,
                dateIso = dateIso,
                stop = dwell,
                onAddPhoto = { promptAddPhoto(dwellKey = dwell.noteKey) },
                onChanged = { refresh(rebuildMap = true) },
            )
        } else {
            PointNoteDialog.showForPoint(
                activity = this,
                store = store,
                photoStore = photoStore,
                dateIso = dateIso,
                point = point,
                onAddPhoto = { promptAddPhoto(dwellKey = point.timeMillis) },
                onChanged = { refresh(rebuildMap = true) },
            )
        }
    }

    private fun dayStatValues(
        record: DayRecord?,
        points: List<TrackPoint>,
        speed: SpeedStats.Stats = SpeedStats.compute(points),
        intervalSeconds: Int = prefs.effectiveIntervalSeconds,
    ): Map<DayStatKind, String> {
        val emDash = getString(R.string.em_dash)
        return mapOf(
            DayStatKind.DISTANCE to if (points.isEmpty()) {
                emDash
            } else {
                DayTitle.formatDistance(Geo.pathLengthMeters(points))
            },
            DayStatKind.LAST_POINT to (
                points.lastOrNull()?.let { point ->
                    Instant.ofEpochMilli(point.lastTimeMillis)
                        .atZone(ZoneId.systemDefault())
                        .toLocalTime()
                        .format(TIME_FMT)
                } ?: emDash
                ),
            DayStatKind.POINT_COUNT to (record?.checkCount ?: points.size).toString(),
            DayStatKind.GPS_INTERVAL to formatGpsInterval(intervalSeconds),
            DayStatKind.MAX_SPEED to if (points.size < 2) emDash else DayTitle.formatSpeed(speed.maxSpeedKmh),
            DayStatKind.AVG_SPEED to if (points.size < 2) emDash else DayTitle.formatSpeed(speed.avgSpeedKmh),
            DayStatKind.ACTIVE_DURATION to if (points.size < 2) {
                emDash
            } else {
                DayTitle.formatDuration(speed.activeMillis)
            },
        )
    }

    /** Placeholder tiles (em dash values) for the visible set, synchronous —
     * see the call site in [onCreate] for why this must run before layout. */
    private fun submitStatsSkeleton() {
        val emDash = getString(R.string.em_dash)
        val order = DayStatKind.parseOrder(prefs.dayStatsOrderRaw)
        dayStatsAdapter.submit(order.map { it to emDash })
    }

    private fun formatGpsInterval(seconds: Int): String = when (seconds) {
        10 -> getString(R.string.interval_10s_short)
        20 -> getString(R.string.interval_20s_short)
        30 -> getString(R.string.interval_30s_short)
        60 -> getString(R.string.interval_1_short)
        180 -> getString(R.string.interval_3_short)
        300 -> getString(R.string.interval_5_short)
        else -> getString(R.string.interval_seconds_short, seconds)
    }

    /** Persist drag-reorder of the always-visible 2+2+3 day-stat grid. */
    private fun persistDayStatsOrder(newVisible: List<DayStatKind>) {
        prefs.dayStatsOrderRaw = DayStatKind.joinOrder(newVisible)
    }

    companion object {
        private val TIME_FMT = DateTimeFormatter.ofPattern("HH:mm")
        private const val LIVE_MAP_DEBOUNCE_MS = 400L
        private const val FULL_REFRESH_EVERY_LIVE_UPDATES = 20
        private const val FULL_REFRESH_DELAY_MS = 1_500L
        private const val STATE_MAP_FULLSCREEN = "map_fullscreen"

        /** Bottom-nav item id to select when MainActivity is re-shown (e.g. from day detail). */
        const val EXTRA_OPEN_TAB = "open_tab"
    }
}
