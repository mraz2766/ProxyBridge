import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) var dismiss

    // read from the bundle so the About window always shows the built version
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)
                .padding(.top, 36)

            Text("ProxyBridge")
                .font(.system(size: 20, weight: .semibold))
                .padding(.top, DS.Space.m)
            Text(verbatim: "版本 \(appVersion)")
                .font(DS.Font.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 2)

            Text("让任意应用通过 SOCKS5 或 HTTP 代理连接")
                .font(DS.Font.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, DS.Space.l)

            HStack(spacing: DS.Space.l) {
                Link("官网", destination: URL(string: "https://interceptsuite.com/?utm_source=proxybridge")!)
                Link("GitHub", destination: URL(string: "https://github.com/InterceptSuite/ProxyBridge")!)
            }
            .font(DS.Font.body)
            .padding(.top, DS.Space.l)

            Spacer()

            Text("Sourav Kalal / InterceptSuite · MIT 许可证")
                .font(DS.Font.caption)
                .foregroundStyle(.tertiary)
                .padding(.bottom, DS.Space.xl)
        }
        .frame(width: 360, height: 340)
    }
}
