import PromptFoundryCore
import SwiftUI

struct ProfessionalPromptView: View {
    @ObservedObject var viewModel: WorkspaceViewModel
    @FocusState private var promptFocused: Bool

    let split: Bool
    @State private var editing = false
    @State private var showQuestions = false
    @State private var showExecution = false
    @State private var manuallyComposing = false
    private var generating: Bool { viewModel.generationState == .generating }
    private var questions: [String] {
        var seen = Set<String>()
        return (viewModel.draft.questions + viewModel.draft.missingInformation).filter { seen.insert($0).inserted }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        if !split {
                            TextField("Prompt title", text: $viewModel.draft.title)
                                .textFieldStyle(.plain).font(.system(size: 34, weight: .bold))
                                .disabled(generating).accessibilityLabel("Prompt title")
                            RoughIdeaView(viewModel: viewModel, split: false)
                        }
                        if !viewModel.draft.professionalPrompt.isEmpty || generating || manuallyComposing || editing {
                            header.id("output")
                            if generating || editing || manuallyComposing {
                                TextEditor(text: generating ? .constant(viewModel.pendingPrompt) : $viewModel.draft.professionalPrompt)
                                    .scrollContentBackground(.hidden).font(.system(size: 16)).lineSpacing(5)
                                    .padding(12).background(FoundryStyle.inset.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                                    .frame(height: split ? 395 : 320).focused($promptFocused)
                                    .accessibilityLabel("Professional prompt editor").disabled(generating)
                            } else {
                                PromptDocument(text: viewModel.draft.professionalPrompt)
                            }
                            if !generating { metadataSections }
                        } else {
                            VStack(spacing: 12) {
                                FoundryWave().frame(maxWidth: 450).frame(height: split ? 173 : 90)
                                Text("Your prompt will appear here").font(.title3.weight(.medium))
                                Button("Write a prompt yourself") {
                                    manuallyComposing = true
                                    promptFocused = true
                                }.buttonStyle(.plain).foregroundStyle(FoundryStyle.accent)
                            }.frame(maxWidth: .infinity).padding(.top, split ? 80 : 6)
                        }
                    }
                    .frame(maxWidth: split ? 880 : 790, alignment: .leading)
                    .padding(.horizontal, split ? 30 : 44).padding(.vertical, 30)
                    .frame(maxWidth: .infinity)
                    .id("document")
                }
                .onChange(of: viewModel.documentID) {
                    if !generating {
                        editing = false
                        manuallyComposing = false
                        reader.scrollTo("document", anchor: .top)
                    }
                }
                .onChange(of: viewModel.generationState) { _, state in
                    if state == .generating {
                        editing = false
                        manuallyComposing = false
                        DispatchQueue.main.async { reader.scrollTo("output", anchor: .top) }
                    }
                }
            }
            if generating || viewModel.canUsePrompt || manuallyComposing || editing {
                Divider()
                footer
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showQuestions) {
            ClarificationAnswersView(viewModel: viewModel, questions: questions)
        }
    }

    private var header: some View {
        HStack(spacing: 15) {
            Text("Prompt").font(.system(size: 24, weight: .semibold))
            if generating {
                ProgressView().controlSize(.small)
                Text("Generating…").foregroundStyle(.secondary)
            } else {
                Spacer()
                Button(editing || manuallyComposing ? "Preview" : "Edit", systemImage: editing || manuallyComposing ? "eye" : "pencil") {
                    let wasEditing = editing || manuallyComposing
                    manuallyComposing = false
                    editing = !wasEditing
                    promptFocused = editing
                }.buttonStyle(.plain)
                Menu {
                    refinementButton("Regenerate", icon: "arrow.clockwise", mode: .regenerate)
                    refinementButton("Improve", icon: "sparkles", mode: .improve)
                    refinementButton("Shorter", icon: "text.badge.minus", mode: .shorter)
                    refinementButton("More Detail", icon: "text.badge.plus", mode: .detailed)
                    refinementButton("Keep My Voice", icon: "quote.bubble", mode: .preserveWording)
                    refinementButton("Apply Current Depth", icon: "slider.horizontal.3", mode: .resize)
                } label: { Label("Refine", systemImage: "sparkles") }
                .menuStyle(.borderlessButton).fixedSize().disabled(!viewModel.canUsePrompt)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            if generating {
                ProgressView().controlSize(.small)
                Text("Generating prompt…").foregroundStyle(.secondary)
                Spacer()
                Button("Stop", systemImage: "stop.fill") { viewModel.stopGeneration() }.buttonStyle(FoundryAction())
            } else {
                Button("Copy", systemImage: "doc.on.doc") { viewModel.copyPrompt() }
                    .buttonStyle(.plain).help("Copy full prompt (⇧⌘C)")
                Menu {
                    Button("Export Markdown…") { export(markdown: true) }
                    Button("Export Plain Text…") { export(markdown: false) }
                    Divider()
                    Button("Codex Execution Settings…") { showExecution = true }
                    Button("Create Codex Task…") { viewModel.prepareCodexReview(desktop: false) }
                } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel("Export and Codex task options").help("Export, execution settings and Create Codex Task")
                .popover(isPresented: $showExecution) { codexConfiguration.frame(width: 440).padding(24) }
                Spacer(minLength: 0)
                if !questions.isEmpty {
                    Button("Clarify (\(questions.count))", systemImage: "bubble.left.and.text.bubble.right") { showQuestions = true }
                        .buttonStyle(.plain).help("Answer questions and improve this prompt")
                }
                Button("Run in Codex", systemImage: "arrow.up.right") { viewModel.prepareCodexReview() }
                    .buttonStyle(FoundryAction()).help("Review prompt and folder before opening Codex (⇧⌘↩)")
            }
        }.disabled(!generating && !viewModel.canUsePrompt)
        .padding(.horizontal, split ? 22 : 34).padding(.vertical, 17)
        .background(.regularMaterial)
    }

    private var metadataSections: some View {
        VStack(spacing: 8) {
          LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
            MetadataDisclosure(title: "What Was Added", icon: "plus.circle", values: viewModel.draft.additions)
            MetadataDisclosure(title: "Assumptions Made", icon: "questionmark.diamond", values: viewModel.draft.assumptions)
            MetadataDisclosure(title: "Missing Information", icon: "ellipsis.bubble", values: viewModel.draft.missingInformation)
            MetadataDisclosure(title: "Questions Worth Answering", icon: "questionmark.bubble", values: viewModel.draft.questions)
          }
            MetadataDisclosure(title: "Potential Risks or Ambiguities", icon: "exclamationmark.triangle", values: viewModel.draft.riskFlags, isRisk: true)
        }
    }

    private var codexConfiguration: some View {
        VStack(alignment: .leading, spacing: 12) {
                Text("Codex execution").font(.title2.bold())
                Text("These settings apply to Create Codex Task. Run in Codex uses the model, reasoning and permissions selected inside Codex.")
                    .font(.callout).foregroundStyle(.secondary)
                ModelConfigurationView(
                    title: "Codex execution model",
                    model: $viewModel.draft.codexModel,
                    tier: $viewModel.draft.codexTier,
                    effort: $viewModel.draft.codexEffort,
                    models: viewModel.codexModels
                )
                Picker("File access", selection: $viewModel.draft.codexSandbox) {
                    ForEach(CodexSandbox.allCases) { sandbox in Text(sandbox.displayName).tag(sandbox) }
                }
                .pickerStyle(.segmented)
            }
    }

    private func refinementButton(_ title: String, icon: String, mode: RefinementMode) -> some View {
        Button { viewModel.generate(mode: mode) } label: { Label(title, systemImage: icon) }
            .disabled(!viewModel.canUsePrompt || viewModel.generationState == .generating)
            .controlSize(.small)
    }

    private func export(markdown: Bool) {
        let text = markdown ? PromptArchiveService.markdown(for: viewModel.draft) : viewModel.draft.professionalPrompt
        do {
            try DesktopPanels.export(data: Data(text.utf8), suggestedName: viewModel.draft.title, extension: markdown ? "md" : "txt")
            viewModel.showFeedback(.exported)
        } catch { viewModel.presentError(error.localizedDescription) }
    }
}

private struct MetadataDisclosure: View {
    let title: String
    let icon: String
    let values: [String]
    var isRisk = false

    var body: some View {
        if !values.isEmpty {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(values, id: \.self) { value in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: isRisk ? "exclamationmark.circle" : "circle.fill")
                                .font(isRisk ? .caption : .system(size: 5))
                                .foregroundStyle(isRisk ? Color.orange : Color.secondary)
                                .frame(width: 13, height: 18)
                            Text(value).font(.callout).textSelection(.enabled)
                        }
                    }
                }
                .padding(.vertical, 7)
        } label: {
            HStack {
                Label(title, systemImage: icon)
                Spacer()
                if !values.isEmpty {
                    Text("\(values.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 13, weight: .medium))
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Divider() }
        }
    }
}

// Preserve the source in the draft. Only the reading view interprets heading markers.
private struct PromptDocument: View {
    let text: String
    var body: some View {
        Text(formatted)
            .font(.system(size: 16)).lineSpacing(5).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var formatted: AttributedString {
        var result = AttributedString()
        var inCode = false
        for (index, line) in text.components(separatedBy: "\n").enumerated() {
            if index > 0 { result += AttributedString("\n") }
            let fence = line.trimmingCharacters(in: .whitespaces).hasPrefix("```")
            let hashes = line.prefix { $0 == "#" }.count
            var fragment = AttributedString(line)
            if inCode || fence {
                fragment.font = .system(size: 14, design: .monospaced)
            } else if (1...6).contains(hashes), line.dropFirst(hashes).first == " " {
                fragment = AttributedString(String(line.dropFirst(hashes + 1)))
                fragment.font = .system(size: hashes == 1 ? 21 : 18, weight: .semibold)
            }
            if fence { inCode.toggle() }
            result += fragment
        }
        return result
    }
}
