import CoreLocation
import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Mirrors SettingsActivity.kt: daily mode, interval, dwell, language,
/// folder backup, paywall toggle, permissions, Android restore.
struct SettingsView: View {
    /// When true (More tab), hide the sheet "Kapat" button — NavigationStack pops instead.
    var embedded: Bool = false

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var locationTracker = LocationTracker.shared
    @State private var dailyMode = AppPrefs.shared.dailyMode
    @State private var interval = AppPrefs.shared.intervalSeconds
    @State private var showDwellStops = AppPrefs.shared.showDwellStops
    @State private var language = AppPrefs.shared.appLanguage
    @State private var backupEnabled = AppPrefs.shared.backupEnabled
    @State private var icloudBackupEnabled = AppPrefs.shared.icloudBackupEnabled
    @State private var driveBackupEnabled = AppPrefs.shared.driveBackupEnabled
    @State private var folderPickerTarget: FolderBackup.Destination = .drive
    @State private var paywallEnabled = AppPrefs.shared.paywallEnabled
    @State private var showImporter = false
    @State private var showFolderPicker = false
    @State private var reviewQueue: [DayRestore.Candidate] = []
    @State private var reviewIndex = 0
    @State private var approvedImports: [DayRecord] = []
    @State private var showImportReview = false
    @State private var statusMessage: String?
    @State private var statusIsError = false
    @State private var backupMessage: String?
    @State private var folderSummary = FolderBackup.folderSummary()

    /// RideAtlas and other apps often tag `.gpx` as XML or plain data.
    /// A GPX-only type leaves those files visible but not selectable.
    private var importTypes: [UTType] {
        var types: [UTType] = [.json, .xml, .data, .item]
        if let gpx = UTType(filenameExtension: "gpx") {
            types.insert(gpx, at: 0)
        }
        return types
    }

    var body: some View {
        Group {
            if embedded {
                formContent
            } else {
                NavigationView { formContent }
            }
        }
    }

    private var formContent: some View {
        Form {
            Section {
                Toggle(L10n.t("daily_mode"), isOn: $dailyMode)
                    .onChange(of: dailyMode) { newValue in
                        if newValue {
                            LocationTracker.shared.requestWhenInUseAuthorization()
                        }
                        TrackingController.setDailyMode(newValue)
                    }
            } footer: {
                Text("Açıkken uygulama açılınca veya reboot sonrası ilk kilit açmada bugünün kaydı onay sormadan başlar / devam eder.")
            }

            Section(L10n.t("interval")) {
                Text("1 dk")
                Text("Aralık her zaman 60 saniye. GPS yalnızca bu anda kısa süre açılır, nokta yazılır, sonra kapanır.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Section {
                Toggle(L10n.t("show_dwell_stops"), isOn: $showDwellStops)
                    .onChange(of: showDwellStops) { newValue in
                        AppPrefs.shared.showDwellStops = newValue
                    }
            }

            Section(L10n.t("language")) {
                Picker(L10n.t("language"), selection: $language) {
                    ForEach(AppLocale.displayNames, id: \.tag) { item in
                        Text(item.title).tag(item.tag)
                    }
                }
                .onChange(of: language) { newValue in
                    AppPrefs.shared.appLanguage = newValue
                    AppLocale.apply(newValue)
                }
            }

            Section {
                backupDestinationToggle(.icloud, isOn: $icloudBackupEnabled)
                backupDestinationToggle(.drive, isOn: $driveBackupEnabled)
                if let folderSummary {
                    Text(folderSummary).font(.footnote).foregroundColor(.secondary)
                }
                Button("iCloud klasörü seç…") {
                    folderPickerTarget = .icloud
                    showFolderPicker = true
                }
                Button("Google Drive klasörü seç…") {
                    folderPickerTarget = .drive
                    showFolderPicker = true
                }
                Button(L10n.t("backup_now")) {
                    FolderBackup.runNow { result in
                        if result.ok {
                            backupMessage = "\(result.uploaded) dosya yedeklendi"
                            statusIsError = false
                        } else {
                            backupMessage = result.message ?? "Yedekleme başarısız"
                            statusIsError = true
                        }
                        self.folderSummary = FolderBackup.folderSummary()
                    }
                }
                .disabled(!FolderBackup.hasFolder())
                Button("Yedekten geri yükle…") {
                    let candidates = FolderBackup.scanRestoreCandidates()
                    if candidates.isEmpty {
                        backupMessage = "Klasörde gün dosyası yok"
                        statusIsError = true
                    } else {
                        reviewQueue = candidates
                        reviewIndex = 0
                        approvedImports = []
                        showImportReview = true
                    }
                }
                .disabled(!FolderBackup.hasFolder())
                if FolderBackup.hasFolder() {
                    Button(L10n.t("backup_clear"), role: .destructive) {
                        FolderBackup.clearFolder()
                        backupEnabled = false
                        icloudBackupEnabled = false
                        driveBackupEnabled = false
                        folderSummary = nil
                        backupMessage = nil
                    }
                }
                if let backupMessage {
                    Text(backupMessage)
                        .font(.footnote)
                        .foregroundColor(statusIsError ? .red : .secondary)
                }
            } header: {
                Text(L10n.t("backup"))
            } footer: {
                Text("iCloud, Google Drive veya ikisi birden açılabilir. İmza iCloud klasörünü açamazsa iCloud Drive klasörünü Dosyalar’dan seçin. Google Drive için Dosyalar’daki Drive klasörünü seçin. Her günün GPX dosyası seçilen yere bir kez kopyalanır.")
            }

            Section(L10n.t("paywall")) {
                Toggle(L10n.t("enable_paywall"), isOn: $paywallEnabled)
                    .onChange(of: paywallEnabled) { newValue in
                        AppPrefs.shared.paywallEnabled = newValue
                    }
                NavigationLink(L10n.t("paywall")) {
                    PaywallView()
                }
            }

            Section(L10n.t("permissions")) {
                LabeledContent(L10n.t("location_permission"), value: authorizationText)
                Button(L10n.t("open_settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                if locationTracker.authorizationStatus == .authorizedWhenInUse {
                    Button(L10n.t("request_always")) {
                        LocationTracker.shared.requestAlwaysAuthorizationIfNeeded()
                    }
                }
            }

            Section {
                Button(L10n.t("select_json_gpx")) {
                    showImporter = true
                }
                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundColor(statusIsError ? .red : .secondary)
                }
            } header: {
                Text(L10n.t("android_restore"))
            } footer: {
                Text("yyyy-MM-dd.gpx, RideAtlas_yyyy-MM-dd.gpx veya .json dosyalarını seç. Aynı gün telefonda varsa üzerine yazılır.")
            }

            Section("Arka plan / yeniden başlatma") {
                Text("""
                Çalışır (Günlük mod + “Her Zaman” — Android ile aynı aralık):
                • Hareket edince aralık ~10 sn’ye iner.
                • Oturunca aralık kademeli kabalaşır; süre dolunca yine nokta alınır.
                • Telefonu yeniden başlatıp kilidi bir kez açınca iOS DayAtlas’ı sessizce uyandırabilir.
                • iOS uygulamayı bellek için durdurursa sonraki konum olayı kaydı sürdürür. Değiştiricide kart görünmeyebilir.

                • Uygulama değiştiricide yukarı kaydırıp kapatmak: günlük mod açıksa son kayıttan yaklaşık 200 m uzaklaşınca kayıt arka planda yeniden başlar.

                Çalışmaz:
                • Android’deki gibi “son kullanılanlarda gizle”: iOS üçüncü parti uygulamalara bunu vermez. Gizlemeye çalışmak uygulamayı öldürmek olur ve arka plan kaydı bozulur.

                İpucu: Kartı görmek normaldir; kapatmayın, sadece Home’a dönün.
                """)
                .font(.footnote)
                .foregroundColor(.secondary)
            }

            Section("Dosyalar") {
                Text(DayStore.shared.daysDirectory.path)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle(L10n.t("settings"))
        .toolbar {
            if !embedded {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("close")) { dismiss() }
                }
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: importTypes,
            allowsMultipleSelection: true
        ) { result in
            handleImport(result)
        }
        .fileImporter(
            isPresented: $showFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            handleFolderPick(result)
        }
        .sheet(isPresented: $showImportReview) {
            importReviewSheet
        }
    }

    private var importReviewSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if reviewIndex < reviewQueue.count {
                    let candidate = reviewQueue[reviewIndex]
                    Text("\(reviewIndex + 1) / \(reviewQueue.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(candidate.incoming.title)
                        .font(.title3.bold())
                    Text(candidate.dateIso)
                        .foregroundColor(.secondary)
                    Text("\(candidate.incoming.points.count) nokta · \(DayTitle.formatDistance(candidate.incoming.distanceMeters))")
                        .font(.headline)
                    if candidate.incoming.distanceMeters < 1, candidate.incoming.points.count >= 2 {
                        Text("Bu dosyada kilometre hesaplanamadı. Saat bilgisi eksik olabilir.")
                            .font(.footnote)
                            .foregroundColor(.orange)
                    }
                    if let current = candidate.current, !current.points.isEmpty {
                        Text("Telefonda bu gün zaten var: \(current.points.count) nokta · \(DayTitle.formatDistance(current.distanceMeters)). Yüklersen üzerine yazılır.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(candidate.hasLocalTrack ? "Üzerine yaz" : "Bu günü yükle") {
                        approvedImports.append(candidate.incoming)
                        advanceImportReview()
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Bu günü atla") {
                        advanceImportReview()
                    }
                    Button("Kalanları iptal et", role: .cancel) {
                        finishReviewedImport()
                    }
                } else {
                    Text("İncelenecek gün kalmadı.")
                    Button("Kapat") { finishReviewedImport() }
                }
            }
            .padding()
            .navigationTitle("GPX onayı")
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
    }

    private func advanceImportReview() {
        if reviewIndex + 1 < reviewQueue.count {
            reviewIndex += 1
        } else {
            finishReviewedImport()
        }
    }

    private func finishReviewedImport() {
        showImportReview = false
        let records = approvedImports
        reviewQueue = []
        reviewIndex = 0
        approvedImports = []
        if records.isEmpty {
            statusIsError = false
            statusMessage = "Hiçbir gün yüklenmedi."
            return
        }
        finishImport(records)
    }

    private var authorizationText: String {
        switch locationTracker.authorizationStatus {
        case .authorizedAlways: return "Her Zaman"
        case .authorizedWhenInUse: return "Yalnızca uygulama açıkken"
        case .denied: return "Reddedildi"
        case .restricted: return "Kısıtlı"
        case .notDetermined: return "Sorulmadı"
        @unknown default: return "Bilinmiyor"
        }
    }

    private func backupDestinationToggle(_ destination: FolderBackup.Destination, isOn: Binding<Bool>) -> some View {
        Toggle(destination.title, isOn: isOn)
            .onChange(of: isOn.wrappedValue) { newValue in
                if newValue && !FolderBackup.hasDestination(destination) {
                    folderPickerTarget = destination
                    showFolderPicker = true
                    isOn.wrappedValue = false
                    return
                }
                FolderBackup.setEnabled(destination, newValue)
                backupEnabled = AppPrefs.shared.backupEnabled
                if newValue {
                    FolderBackup.maybeRunDaily()
                }
                folderSummary = FolderBackup.folderSummary()
            }
    }

    private func handleFolderPick(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            backupMessage = error.localizedDescription
            statusIsError = true
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                try FolderBackup.takeFolder(url, destination: folderPickerTarget)
                FolderBackup.setEnabled(folderPickerTarget, true)
                folderSummary = FolderBackup.folderSummary()
                backupEnabled = true
                icloudBackupEnabled = AppPrefs.shared.icloudBackupEnabled
                driveBackupEnabled = AppPrefs.shared.driveBackupEnabled
                AppPrefs.shared.backupEnabled = true
                backupMessage = "Klasör seçildi"
                statusIsError = false
                FolderBackup.runNow { r in
                    backupMessage = r.ok
                        ? "\(r.uploaded) dosya yedeklendi"
                        : (r.message ?? "Yedekleme başarısız")
                    statusIsError = !r.ok
                }
            } catch {
                backupMessage = error.localizedDescription
                statusIsError = true
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            statusIsError = true
            statusMessage = "Seçim iptal / hata: \(error.localizedDescription)"
        case .success(let urls):
            let candidates = DayRestore.candidates(fromFileURLs: urls)
            if candidates.isEmpty {
                statusIsError = true
                statusMessage = "Geçerli gün dosyası bulunamadı (yyyy-MM-dd.gpx / .json)."
                return
            }
            reviewQueue = candidates
            reviewIndex = 0
            approvedImports = []
            showImportReview = true
        }
    }

    private func finishImport(_ records: [DayRecord]) {
        let count = DayRestore.apply(records)
        statusIsError = false
        statusMessage = "\(count) gün geri yüklendi."
        NotificationCenter.default.post(name: .dayAtlasDaysDidChange, object: nil)
    }
}

extension Notification.Name {
    static let dayAtlasDaysDidChange = Notification.Name("dayAtlasDaysDidChange")
}

#Preview {
    SettingsView()
}
