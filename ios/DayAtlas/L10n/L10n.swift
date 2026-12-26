import Foundation

/// Lightweight localization (8 languages). Turkish is embedded; others use *.lproj.
enum L10n {
    private static var bundleOverride: Bundle?

    static func resetBundle() {
        bundleOverride = nil
        let tag = AppPrefs.shared.appLanguage
        guard !tag.isEmpty, tag != "tr",
              let path = Bundle.main.path(forResource: tag, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return
        }
        bundleOverride = bundle
    }

    static func t(_ key: String) -> String {
        if let bundle = bundleOverride {
            let value = NSLocalizedString(key, tableName: "Localizable", bundle: bundle, value: "", comment: "")
            if !value.isEmpty { return value }
        }
        return fallback[key] ?? key
    }

    private static let fallback: [String: String] = [
        "tab_daily": "Günlük",
        "tab_stats": "İstatistik",
        "tab_routes": "Rotalar",
        "tab_more": "Diğer",
        "settings": "Ayarlar",
        "help": "Yardım",
        "about": "Hakkında",
        "version": "Sürüm",
        "daily_mode": "Günlük mod",
        "start": "Başlat",
        "stop": "Durdur",
        "distance": "Mesafe",
        "last_point": "Son nokta",
        "points": "Nokta",
        "gps": "GPS",
        "max_speed": "Max hız",
        "avg_speed": "Ort. hız",
        "active": "Aktif",
        "go_today": "Bugüne dön",
        "past_day": "Geçmiş gün",
        "daily_recording": "Günlük mod — otomatik kayıt",
        "recording_on": "Kayıt açık",
        "recording_off": "Kayıt kapalı",
        "day_note": "Gün notu",
        "save": "Kaydet",
        "cancel": "Vazgeç",
        "close": "Kapat",
        "map_center_here": "Bulunduğum konumu ortala",
        "photos": "Fotoğraflar",
        "add_photo": "Fotoğraf ekle",
        "dwell_stops": "Duraklar (15+ dk)",
        "show_dwell_stops": "Durakları haritada göster",
        "language": "Dil",
        "lang_system": "Sistem",
        "backup": "Otomatik yedek",
        "backup_choose": "Yedek klasörü seç…",
        "backup_clear": "Yedek klasörünü kaldır",
        "backup_now": "Şimdi yedekle",
        "paywall_title": "DayAtlas Pro",
        "paywall_body": "Tüm özellikler için aylık abonelik. Deneme App Store’da tanımlıdır.",
        "subscribe": "Abone ol",
        "restore": "Satın alımları geri yükle",
        "promo": "Promosyon kodu",
        "stats": "İstatistik",
        "routes": "Rotalar",
        "no_routes": "Henüz rota yok.",
        "share_gpx": "GPX paylaş",
        "no_points_today": "Henüz nokta yok — hareket edin veya bekleyin.",
        "no_points_day": "Bu günde kayıt yok.",
        "dwell_note": "Durak notu",
        "dwell_photo": "Durak fotoğrafı",
        "interval": "Örnekleme aralığı",
        "permissions": "İzinler",
        "location_permission": "Konum izni",
        "open_settings": "Ayarlar uygulamasını aç",
        "request_always": "\"Her Zaman\" izni iste",
        "android_restore": "Android / yedek geri yükle",
        "select_json_gpx": "JSON veya GPX seç…",
        "paywall": "Abonelik",
        "enable_paywall": "Paywall’ı aç (App Store)",
    ]
}
