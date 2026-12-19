import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var mode: AuthMode = .login
    @State private var integritySummary = "Not checked yet"
    @State private var isCheckingIntegrity = false

    private var auth: AuthStore { environment.auth }
    private var sync: SyncServing { environment.sync }
    private var collab: CollaborationServing { environment.collaboration }

    var body: some View {
        ZStack {
            BubblyBackground()

            ScrollView {
                VStack(spacing: DayDreamTheme.Spacing.md) {
                    cloudCard
                    if auth.isSignedIn {
                        syncCard
                        collabCard
                    }
                    diagnosticsCard
                    SoftCard {
                        settingsRow(
                            title: "Appearance",
                            detail: "Lavender · bubbly · cozy",
                            systemImage: "paintpalette.fill"
                        )
                    }
                    SoftCard {
                        settingsRow(
                            title: "Platforms",
                            detail: "iPad primary · iPhone adapted · Mac later",
                            systemImage: "ipad.and.iphone"
                        )
                    }
                    SoftCard {
                        settingsRow(
                            title: "Cloud Host",
                            detail: environment.server.displayHost,
                            systemImage: "server.rack"
                        )
                    }
                    SoftCard {
                        settingsRow(
                            title: "Build",
                            detail: "\(Self.appVersionLabel) · Day 14 MVP beta",
                            systemImage: "hammer.fill"
                        )
                    }
                    SoftCard {
                        VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.xs) {
                            Text("About DayDream")
                                .font(DayDreamTypography.headline())
                                .foregroundStyle(DayDreamTheme.Colors.ink)
                            Text("A native digital notebook for Apple Pencil handwriting, organization, and collaboration. Local notes stay offline-first; cloud backups and live rooms run beside the canvas.")
                                .font(DayDreamTypography.body(15))
                                .foregroundStyle(DayDreamTheme.Colors.muted)
                        }
                    }
                }
                .padding(DayDreamTheme.Spacing.lg)
            }
        }
        .navigationTitle("Settings")
        .task {
            await auth.checkHealth()
            await sync.refreshPendingCount()
            await runIntegrityCheck()
            if auth.isSignedIn {
                await auth.refreshAccount()
            }
        }
        .alert(
            "Cloud",
            isPresented: Binding(
                get: {
                    auth.lastErrorMessage != nil
                        || sync.lastErrorMessage != nil
                        || collab.lastErrorMessage != nil
                },
                set: {
                    if !$0 {
                        auth.clearError()
                        sync.clearError()
                        collab.clearError()
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                auth.clearError()
                sync.clearError()
                collab.clearError()
            }
        } message: {
            Text(
                auth.lastErrorMessage
                    ?? sync.lastErrorMessage
                    ?? collab.lastErrorMessage
                    ?? ""
            )
        }
    }

    private var cloudCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.md) {
                HStack {
                    settingsRow(
                        title: "Cloud",
                        detail: auth.statusLabel,
                        systemImage: "icloud.fill"
                    )
                    Spacer(minLength: 0)
                    Button("Check") {
                        Task { await auth.checkHealth() }
                    }
                    .font(DayDreamTypography.caption())
                    .foregroundStyle(DayDreamTheme.Colors.accent)
                }

                if let user = auth.session?.user {
                    Text(user.displayName)
                        .font(DayDreamTypography.headline(16))
                        .foregroundStyle(DayDreamTheme.Colors.ink)
                    Text(user.email)
                        .font(DayDreamTypography.caption())
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                    if let count = auth.remoteNotebookCount {
                        Text("\(count) notebook\(count == 1 ? "" : "s") on server")
                            .font(DayDreamTypography.caption())
                            .foregroundStyle(DayDreamTheme.Colors.muted)
                    }
                    HStack {
                        Button("Refresh") {
                            Task { await auth.refreshAccount() }
                        }
                        Spacer()
                        Button("Sign Out", role: .destructive) {
                            auth.signOut()
                        }
                    }
                    .font(DayDreamTypography.caption())
                } else {
                    Picker("Mode", selection: $mode) {
                        Text("Sign In").tag(AuthMode.login)
                        Text("Register").tag(AuthMode.register)
                    }
                    .pickerStyle(.segmented)

                    if mode == .register {
                        TextField("Display name", text: $displayName)
                            .textInputAutocapitalization(.words)
                            .padding(10)
                            .background(fieldBackground)
                    }

                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(fieldBackground)

                    SecureField("Password (min 8)", text: $password)
                        .padding(10)
                        .background(fieldBackground)

                    Button {
                        Task { await submitAuth() }
                    } label: {
                        Text(mode == .login ? "Sign In" : "Create Account")
                            .font(DayDreamTypography.headline(15))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(.white)
                            .background(
                                Capsule().fill(DayDreamTheme.Colors.accent)
                            )
                    }
                    .disabled(auth.isBusy || email.isEmpty || password.count < 8)
                    .opacity(auth.isBusy ? 0.6 : 1)

                    Text("Start the API with `docker compose up -d postgres` and `npm run start:dev` in /backend.")
                        .font(DayDreamTypography.caption(11))
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                }
            }
        }
    }

    private var syncCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.md) {
                settingsRow(
                    title: "Sync",
                    detail: sync.statusLabel,
                    systemImage: "arrow.triangle.2.circlepath.icloud"
                )

                Text("Edits queue locally and upload when you’re signed in. Drawing never waits on the network.")
                    .font(DayDreamTypography.caption())
                    .foregroundStyle(DayDreamTheme.Colors.muted)

                HStack {
                    Button("Sync Now") {
                        Task {
                            await sync.processPendingOps()
                            await auth.refreshAccount()
                        }
                    }
                    .font(DayDreamTypography.caption())
                    .foregroundStyle(DayDreamTheme.Colors.accent)
                    .disabled(sync.status == .syncing)

                    Spacer()

                    Text("\(sync.pendingCount) pending")
                        .font(DayDreamTypography.caption())
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                }

                if auth.remoteNotebooks.isEmpty {
                    Text("No cloud notebooks yet — edit a page while signed in to upload a backup.")
                        .font(DayDreamTypography.caption())
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                } else {
                    Text("Restore from cloud")
                        .font(DayDreamTypography.headline(14))
                        .foregroundStyle(DayDreamTheme.Colors.ink)

                    ForEach(auth.remoteNotebooks) { notebook in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(notebook.title)
                                    .font(DayDreamTypography.body(15))
                                    .foregroundStyle(DayDreamTheme.Colors.ink)
                                Text(notebook.id)
                                    .font(DayDreamTypography.caption(11))
                                    .foregroundStyle(DayDreamTheme.Colors.muted)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button("Restore") {
                                Task {
                                    if let id = UUID(uuidString: notebook.id) {
                                        await sync.restoreFromCloud(notebookID: id)
                                    }
                                }
                            }
                            .font(DayDreamTypography.caption())
                            .foregroundStyle(DayDreamTheme.Colors.accent)
                            .disabled(sync.status == .syncing)
                        }
                    }
                }
            }
        }
    }

    private var diagnosticsCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.md) {
                settingsRow(
                    title: "Diagnostics",
                    detail: integritySummary,
                    systemImage: "stethoscope"
                )

                Text("Offline-first checks: local SQLite integrity, pending sync queue, and live room state.")
                    .font(DayDreamTypography.caption())
                    .foregroundStyle(DayDreamTheme.Colors.muted)

                HStack {
                    Button {
                        Task { await runIntegrityCheck() }
                    } label: {
                        Text(isCheckingIntegrity ? "Checking…" : "Run Integrity Check")
                            .font(DayDreamTypography.caption())
                            .foregroundStyle(DayDreamTheme.Colors.accent)
                    }
                    .disabled(isCheckingIntegrity)

                    Spacer()

                    Text("Sync \(sync.pendingCount) · Collab \(collab.connectionState.rawValue)")
                        .font(DayDreamTypography.caption(11))
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                }
            }
        }
    }

    private var collabCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: DayDreamTheme.Spacing.md) {
                settingsRow(
                    title: "Collaboration",
                    detail: collab.statusLabel,
                    systemImage: "person.2.fill"
                )

                Text("Open the same notebook on two signed-in devices to co-ink. Drawings debounce-sync; presence shows who is on which page. Reconnects automatically.")
                    .font(DayDreamTypography.caption())
                    .foregroundStyle(DayDreamTheme.Colors.muted)

                if let notebookID = collab.activeNotebookID {
                    Text("Room \(notebookID.uuidString)")
                        .font(DayDreamTypography.caption(11))
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                        .lineLimit(1)

                    Text("Sequence \(collab.latestSequence) · \(collab.receivedOps.count) ops in memory")
                        .font(DayDreamTypography.caption())
                        .foregroundStyle(DayDreamTheme.Colors.muted)

                    if !collab.peers.isEmpty {
                        ForEach(collab.peers) { peer in
                            let pageHint = collab.presenceByUser[peer.userId]?.pageId
                            Text("\(peer.displayName) · \(peer.role)\(pageHint == nil ? "" : " · page…")")
                                .font(DayDreamTypography.caption())
                                .foregroundStyle(DayDreamTheme.Colors.ink)
                        }
                    }
                } else {
                    Text("No active room — open a notebook from the library.")
                        .font(DayDreamTypography.caption())
                        .foregroundStyle(DayDreamTheme.Colors.muted)
                }
            }
        }
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: DayDreamTheme.Radius.soft, style: .continuous)
            .fill(DayDreamTheme.Colors.wash.opacity(0.65))
    }

    private func runIntegrityCheck() async {
        isCheckingIntegrity = true
        defer { isCheckingIntegrity = false }
        do {
            let report = try await environment.persistence.verifyIntegrity()
            integritySummary = report.ok
                ? "OK · \(report.notebookCount) notebooks · \(report.pageCount) pages"
                : "Issues · \(report.orphanPageCount) orphan page(s)"
            await sync.refreshPendingCount()
        } catch {
            integritySummary = "Couldn't verify local store."
        }
    }

    private func submitAuth() async {
        if mode == .login {
            await auth.login(email: email, password: password)
        } else {
            let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            await auth.register(
                email: email,
                password: password,
                displayName: name.isEmpty ? "DayDreamer" : name
            )
        }
        if auth.isSignedIn {
            password = ""
            await auth.refreshAccount()
            await sync.processPendingOps()
        }
    }

    private func settingsRow(title: String, detail: String, systemImage: String) -> some View {
        HStack(spacing: DayDreamTheme.Spacing.md) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(DayDreamTheme.Colors.accent)
                .frame(width: 36, height: 36)
                .background(Circle().fill(DayDreamTheme.Colors.lavender.opacity(0.28)))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DayDreamTypography.headline(16))
                    .foregroundStyle(DayDreamTheme.Colors.ink)
                Text(detail)
                    .font(DayDreamTypography.caption())
                    .foregroundStyle(DayDreamTheme.Colors.muted)
            }
            Spacer(minLength: 0)
        }
    }
}

private enum AuthMode {
    case login
    case register
}

extension SettingsView {
    static var appVersionLabel: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "v\(version) (\(build))"
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(AppEnvironment())
}
