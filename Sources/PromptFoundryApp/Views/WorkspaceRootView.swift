import AppKit
import PromptFoundryCore
import SwiftUI

struct WorkspaceRootView: View {
    @ObservedObject var viewModel: WorkspaceViewModel
    @ObservedObject private var library: PromptLibraryStore
    @AppStorage(SettingsKeys.appearance) private var appearance = FoundryAppearance.dark
    @AppStorage("workspaceSplit") private var split = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var searching: Bool
    @SceneStorage("historySidebarVisible") private var historySidebarVisible = true
    @AppStorage(SettingsKeys.onboardingCompleted) private var onboardingCompleted = false

    init(viewModel: WorkspaceViewModel) {
        self.viewModel = viewModel
        _library = ObservedObject(wrappedValue: viewModel.library)
    }

    var body: some View {
        HStack(spacing: 0) {
            if historySidebarVisible {
                VStack(spacing: 0) {
                    HistorySidebarView(viewModel: viewModel, searching: $searching)
                    Divider()
                    HStack {
                        connectionIndicator
                        Spacer()
                        SettingsLink { Label("Settings", systemImage: "gearshape").labelStyle(.iconOnly) }
                            .buttonStyle(.plain).help("Settings")
                    }.padding(18)
                }
                .frame(width: 252)
                .background(FoundryStyle.sidebar.opacity(0.74))
                .background(.regularMaterial)
                .transition(.move(edge: .leading).combined(with: .opacity))
                Divider()
            }
            if split {
                HSplitView {
                    RoughIdeaView(viewModel: viewModel, split: true)
                        .frame(minWidth: 384, idealWidth: 425, maxWidth: .infinity, maxHeight: .infinity)
                        .background(FoundryStyle.inset.opacity(0.68))
                    ProfessionalPromptView(viewModel: viewModel, split: true)
                        .frame(minWidth: 462, maxWidth: .infinity)
                }
            } else {
                ProfessionalPromptView(viewModel: viewModel, split: false)
            }
        }
        .background(FoundryStyle.canvas)
        .navigationTitle(viewModel.draft.title)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Toggle Library", systemImage: "sidebar.left") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { historySidebarVisible.toggle() }
                }.help("Show or hide the library (⌃⌘S)").keyboardShortcut("s", modifiers: [.control, .command])
                Button("New Prompt", systemImage: "square.and.pencil") { viewModel.navigate(.new) }
                    .help("New prompt (⌘N)")
            }
            ToolbarItem(placement: .principal) {
                if split {
                    TextField("Prompt title", text: $viewModel.draft.title)
                        .textFieldStyle(.plain).multilineTextAlignment(.center).font(.headline)
                        .frame(width: 320).disabled(viewModel.generationState == .generating)
                }
            }
            ToolbarItemGroup(placement: .primaryAction) {
                if !historySidebarVisible { connectionIndicator }
                Button("Versions", systemImage: "clock.arrow.circlepath") { viewModel.showVersionBrowser = true }
                    .disabled(viewModel.selectedRecord?.versions.isEmpty != false || viewModel.generationState == .generating)
                    .help("Compare and restore previous versions")
                if let record = viewModel.selectedRecord {
                    Button("Favorite", systemImage: record.isFavorite ? "star.fill" : "star") {
                        viewModel.toggleFavorite(record)
                    }.help(record.isFavorite ? "Remove from Favorites" : "Add to Favorites")
                }
                Button("Save", systemImage: "square.and.arrow.down") { viewModel.save() }
                    .disabled(viewModel.draft.originalIdea.isEmpty && viewModel.draft.professionalPrompt.isEmpty)
                    .help("Save prompt (⌘S)")
                Button(appearance == .dark ? "Switch to Light" : "Switch to Dark",
                       systemImage: appearance == .dark ? "sun.max" : "moon") {
                    appearance = appearance == .dark ? .light : .dark
                }.help(appearance == .dark ? "Switch to Light" : "Switch to Dark")
                Button(split ? "Document view" : "Split view", systemImage: split ? "rectangle" : "rectangle.split.2x1") {
                    split.toggle()
                }.help(split ? "Switch to document view" : "Show idea and prompt side by side")
                .keyboardShortcut("2", modifiers: [.command, .option])
                Menu {
                    Button("Search Library", systemImage: "magnifyingglass") {
                        historySidebarVisible = true
                        DispatchQueue.main.async { searching = true }
                    }
                    Toggle("Split View", isOn: $split)
                    Divider()
                    SettingsLink { Text("Settings…") }
                } label: { Label("View options", systemImage: "ellipsis.circle") }
            }
        }
        .onChange(of: viewModel.searchRequest) {
            historySidebarVisible = true
            DispatchQueue.main.async { searching = true }
        }
        .alert("Save changes before switching prompts?", isPresented: Binding(
            get: { viewModel.pendingNavigation != nil },
            set: { _ in }
        )) {
            Button("Save") { viewModel.resolveNavigation(save: true) }
            Button("Discard", role: .destructive) { viewModel.resolveNavigation(save: false) }
            Button("Cancel", role: .cancel) { viewModel.pendingNavigation = nil }
        } message: { Text("This prompt has unsaved changes.") }
        .overlay(alignment: .top) {
            if let feedback = viewModel.feedback {
                FeedbackBanner(message: feedback.message)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .padding(.top, 12)
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: viewModel.feedback)
        .sheet(isPresented: $viewModel.showCodexReview) { CodexReviewSheet(viewModel: viewModel) }
        .sheet(isPresented: $viewModel.showVersionBrowser) { VersionBrowserView(viewModel: viewModel) }
        .sheet(isPresented: Binding(get: { !onboardingCompleted }, set: { _ in })) {
            FirstLaunchSetupView(isCompleted: $onboardingCompleted)
        }
        .alert("PromptFoundry", isPresented: errorPresented) {
            if viewModel.rawFailedResponse != nil {
                Button("Copy Raw Response") { copyRawResponse() }
            }
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "An unknown error occurred.")
        }
        .task { await viewModel.refreshConnections() }
        .tint(FoundryStyle.accent)
    }

    @ViewBuilder private var connectionIndicator: some View {
        switch viewModel.codexStatus {
        case .connected: HStack(spacing: 7) { Circle().fill(FoundryStyle.accent).frame(width: 7, height: 7); Text("Codex connected").foregroundStyle(.secondary).font(.callout) }
        case .checking: ProgressView().controlSize(.small)
        case .unavailable: Button("Reconnect Codex") { Task { await viewModel.refreshConnections() } }.foregroundStyle(.orange)
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
    }

    private func copyRawResponse() {
        guard let raw = viewModel.rawFailedResponse else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(raw, forType: .string)
    }

}

private struct FeedbackBanner: View {
    let message: String
    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.callout.weight(.medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 12, y: 5)
            .accessibilityAddTraits(.isStaticText)
    }
}
