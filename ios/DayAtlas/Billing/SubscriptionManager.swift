import Foundation
import StoreKit

/// StoreKit 2 wrapper for `dayatlas_pro_monthly` (Android Play product id).
@MainActor
final class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()
    static let productId = "dayatlas_pro_monthly"

    @Published private(set) var product: Product?
    @Published private(set) var entitled: Bool = AppPrefs.shared.isEntitled
    @Published private(set) var statusMessage: String?
    @Published private(set) var busy = false

    private var updatesTask: Task<Void, Never>?

    func start() {
        entitled = AppPrefs.shared.isEntitled
        updatesTask?.cancel()
        updatesTask = Task { await listenForTransactions() }
        Task { await refresh() }
    }

    func markEntitledFromPromo() {
        entitled = PromoCode.isActive()
    }

    func refresh() async {
        await loadProduct()
        await refreshEntitlement()
    }

    func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.productId])
            product = products.first
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func purchase() async {
        guard let product else {
            statusMessage = "Ürün bulunamadı (App Store Connect)."
            return
        }
        busy = true
        defer { busy = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                AppPrefs.shared.subscriptionActive = true
                entitled = true
                statusMessage = nil
            case .userCancelled:
                statusMessage = nil
            case .pending:
                statusMessage = "Satın alma beklemede."
            @unknown default:
                statusMessage = nil
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            if !entitled {
                statusMessage = "Aktif abonelik bulunamadı."
            } else {
                statusMessage = nil
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func refreshEntitlement() async {
        if PromoCode.isActive() {
            entitled = true
            return
        }
        var found = false
        for await result in Transaction.currentEntitlements {
            if let transaction = try? checkVerified(result),
               transaction.productID == Self.productId {
                found = true
                break
            }
        }
        AppPrefs.shared.subscriptionActive = found
        entitled = found || PromoCode.isActive()
    }

    private func listenForTransactions() async {
        for await result in Transaction.updates {
            if let transaction = try? checkVerified(result) {
                await transaction.finish()
                if transaction.productID == Self.productId {
                    AppPrefs.shared.subscriptionActive = true
                    entitled = true
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let value):
            return value
        }
    }
}
