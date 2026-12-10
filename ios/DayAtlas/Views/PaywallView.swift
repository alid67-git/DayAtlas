import SwiftUI

struct PaywallView: View {
    @ObservedObject private var billing = SubscriptionManager.shared
    @State private var promo = ""
    @State private var promoMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text(L10n.t("paywall_title"))
                    .font(.largeTitle.bold())
                Text(L10n.t("paywall_body"))
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                if let product = billing.product {
                    Text(product.displayPrice)
                        .font(.title2.bold())
                }

                Button {
                    Task { await billing.purchase() }
                } label: {
                    Text(billing.busy ? "…" : L10n.t("subscribe"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.12, green: 0.44, blue: 0.36))
                .disabled(billing.busy)

                Button(L10n.t("restore")) {
                    Task { await billing.restore() }
                }
                .disabled(billing.busy)

                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.t("promo")).font(.caption).foregroundColor(.secondary)
                    HStack {
                        TextField("CODE", text: $promo)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder)
                        Button(L10n.t("save")) {
                            if PromoCode.redeem(promo) {
                                billing.markEntitledFromPromo()
                                promoMessage = nil
                            } else {
                                promoMessage = "Geçersiz kod"
                            }
                        }
                    }
                    if let promoMessage {
                        Text(promoMessage).font(.caption).foregroundColor(.red)
                    }
                }
                .padding(.horizontal)

                if let status = billing.statusMessage {
                    Text(status).font(.footnote).foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding()
            .navigationTitle(L10n.t("paywall"))
            .task { await billing.refresh() }
        }
    }
}
