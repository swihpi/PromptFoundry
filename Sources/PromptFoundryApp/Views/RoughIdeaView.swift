import PromptFoundryCore
import SwiftUI

struct RoughIdeaView: View {
    @ObservedObject var viewModel: WorkspaceViewModel
    @FocusState private var ideaFocused: Bool
    @State private var tagText = ""
    @AppStorage(SettingsKeys.refinementProvider) private var refinementProviderRaw = RefinementProvider.codex.rawValue

    let split: Bool
    @State private var showOptions = false
    @State private var showContext = false
    @State private var showDepth = false
    @State private var expanded = false

    private var empty: Bool { viewModel.draft.professionalPrompt.isEmpty && viewModel.generationState != .generating }

    var body: some View {
        VStack(alignment: .leading, spacing: split ? 22 : 12) {
            HStack(spacing: 14) {
                Text("Your idea").font(.system(size: split ? 24 : 16, weight: .semibold))
                Spacer()
                if !split {
                    Button { showDepth.toggle() } label: {
                        Text("\(viewModel.draft.target.rawValue)   ·   Depth \(viewModel.promptDepth)")
                    }.popover(isPresented: $showDepth) { depthControl.frame(width: 350).padding() }
                    .help("Adjust prompt depth")
                }
                Button { showOptions.toggle() } label: {
                    Label("Options", systemImage: "slider.horizontal.3")
                }.help("Target, task, files, context, tags and refinement model")
                .popover(isPresented: $showOptions) { options }
                Menu {
                    Button("Paste") { viewModel.pasteIdea() }
                    Button("Clear") { viewModel.clearIdea() }.disabled(viewModel.draft.originalIdea.isEmpty)
                    if !split { Button(expanded ? "Compact editor" : "Expand editor") { expanded.toggle() } }
                    Divider()
                    Text("\(viewModel.wordCount) words · \(viewModel.characterCount) characters")
                } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("Idea actions")
            }
            .buttonStyle(.plain).disabled(viewModel.generationState == .generating)
            if split {
                ideaEditor.frame(minHeight: 140, maxHeight: .infinity)
                if viewModel.characterCount < 150 && !empty {
                    FoundryWave().frame(minHeight: 50, idealHeight: 112, maxHeight: 140)
                }
                depthControl
                Divider()
            } else {
                ideaEditor.frame(height: expanded ? 300 : (empty ? 158 : 62))
            }
            if !viewModel.contextFileIDs.isEmpty {
                Label("Including file contents · \(viewModel.contextFileIDs.count) selected", systemImage: "doc.text")
                    .font(.callout).foregroundStyle(FoundryStyle.accent)
            }
            HStack(spacing: 14) {
                Button { showContext = true; showOptions = true } label: {
                    Label(viewModel.draft.attachments.isEmpty ? "Add context" : "\(viewModel.draft.attachments.count) files",
                          systemImage: "paperclip")
                }.buttonStyle(.plain).foregroundStyle(.secondary).disabled(viewModel.generationState == .generating)
                if !viewModel.draft.additionalContext.isEmpty {
                    Image(systemName: "text.append").help("Additional context included")
                }
                Spacer()
                if viewModel.generationState == .generating {
                    Button("Stop", systemImage: "stop.fill") { viewModel.stopGeneration() }.buttonStyle(FoundryAction())
                } else {
                    Button { viewModel.generate() } label: {
                        Label(empty ? "Generate prompt" : "Generate again", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(FoundryAction()).disabled(!viewModel.canGenerate)
                    .help("Generate a new prompt from this idea (⌘↩)")
                }
            }
        }
        .padding(split ? 25 : 20)
        .background(split ? Color.clear : FoundryStyle.inset, in: RoundedRectangle(cornerRadius: 18))
        .onAppear { if viewModel.draft.originalIdea.isEmpty { ideaFocused = true } }
        .onChange(of: viewModel.documentID) {
            expanded = false
            if viewModel.selectedID == nil { DispatchQueue.main.async { ideaFocused = true } }
        }
    }

    private var options: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Prompt options").font(.title2.bold())
                    Spacer()
                    Button("Done") { showOptions = false }
                }
                selectors.disabled(viewModel.generationState == .generating)
                if !split { depthControl }
                Divider()
                Group {
                    contextSection
                    attachmentsSection
                    tagsSection
                    refinerSection
                }.disabled(viewModel.generationState == .generating)
            }.padding(24)
        }.frame(width: 506, height: 490)
    }

    private var ideaEditor: some View {
        ZStack(alignment: .topLeading) {
            if viewModel.draft.originalIdea.isEmpty {
                Text("Describe what you want to accomplish…")
                    .foregroundStyle(.secondary).padding(.horizontal, 5).allowsHitTesting(false)
            }
            TextEditor(text: $viewModel.draft.originalIdea)
                .scrollContentBackground(.hidden).focused($ideaFocused)
                .disabled(viewModel.generationState == .generating)
                .accessibilityLabel("Rough idea")
        }.font(.system(size: split ? 19 : 17)).lineSpacing(5)
    }

    private var selectors: some View {
        HStack(spacing: 12) {
            LabeledContent("Target") {
                Picker("Target", selection: $viewModel.draft.target) {
                    ForEach(PromptTarget.allCases) { target in Label(target.rawValue, systemImage: target.systemImage).tag(target) }
                }
                .labelsHidden()
                .frame(maxWidth: 180)
            }
            LabeledContent("Task") {
                Picker("Task Type", selection: $viewModel.draft.taskType) {
                    ForEach(PromptTaskType.allCases) { type in Label(type.rawValue, systemImage: type.systemImage).tag(type) }
                }
                .labelsHidden()
                .frame(maxWidth: 180)
            }
        }
        .font(.callout)
    }

    private var depthControl: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prompt Depth").font(.subheadline.weight(.semibold))
                    Text("How much to cover")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                DepthBadge(depth: viewModel.promptDepth)
            }
            Slider(
                value: Binding(
                    get: { Double(viewModel.promptDepth) },
                    set: { viewModel.promptDepth = Int($0.rounded()) }
                ),
                in: 1...10,
                step: 1
            ) {
                Text("Prompt depth")
            } minimumValueLabel: {
                Text("1").font(.caption.monospacedDigit())
            } maximumValueLabel: {
                Text("10").font(.caption.monospacedDigit())
            }
            .labelsHidden()
            HStack(alignment: .firstTextBaseline) {
                Text("Essential").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                if viewModel.canUsePrompt {
                    Button("Apply to Prompt", systemImage: "arrow.triangle.2.circlepath") {
                        viewModel.generate(mode: .resize)
                    }
                    .controlSize(.small)
                    .disabled(viewModel.generationState == .generating)
                }
                Spacer()
                Text("Exhaustive").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .help(depthDescription)
        .disabled(viewModel.generationState == .generating)
    }

    private var contextSection: some View {
        DisclosureGroup(isExpanded: $showContext) {
            TextEditor(text: $viewModel.draft.additionalContext)
                .font(.callout)
                .frame(minHeight: 90)
                .padding(7)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(.separator.opacity(0.5)))
                .accessibilityLabel("Additional context")
        } label: {
            Label("Additional Context", systemImage: "text.append")
                .font(.subheadline.weight(.medium))
        }
    }

    private var attachmentsSection: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 7) {
                ForEach(viewModel.draft.attachments) { reference in
                    HStack {
                        Image(systemName: "doc")
                        VStack(alignment: .leading, spacing: 1) {
                            Text(reference.displayName).lineLimit(1)
                            Text(reference.path).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Toggle("Use contents", isOn: Binding(
                            get: { viewModel.contextFileIDs.contains(reference.id) },
                            set: { if $0 { viewModel.contextFileIDs.insert(reference.id) } else { viewModel.contextFileIDs.remove(reference.id) } }
                        )).toggleStyle(.checkbox).help("Include UTF-8 text contents in the next AI request; up to 64 KB per file.")
                        Button { viewModel.removeAttachment(reference) } label: { Image(systemName: "xmark") }
                            .buttonStyle(.borderless)
                            .help("Remove file reference")
                    }
                }
                Button("Reference Files…", systemImage: "paperclip") {
                    viewModel.addAttachments(DesktopPanels.chooseFiles())
                }
                Text("References send filenames only. Select Use contents to send supported text to your refinement provider. Selection resets when you switch prompts.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(.top, 6)
        } label: {
            Label("Files\(viewModel.draft.attachments.isEmpty ? "" : " (\(viewModel.draft.attachments.count))")", systemImage: "paperclip")
                .font(.subheadline.weight(.medium))
        }
    }

    private var tagsSection: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                ScrollView(.horizontal) { FlowTags(tags: viewModel.draft.tags, onRemove: viewModel.removeTag) }
                HStack {
                    TextField("Add a tag", text: $tagText)
                        .onSubmit { addTag() }
                    Button("Add") { addTag() }.disabled(tagText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .padding(.top, 6)
        } label: {
            Label("Tags", systemImage: "tag")
                .font(.subheadline.weight(.medium))
        }
    }

    private var refinerSection: some View {
        DisclosureGroup {
            ModelConfigurationView(
                title: "Refiner model",
                model: $viewModel.draft.refinerModel,
                tier: $viewModel.draft.refinerTier,
                effort: $viewModel.draft.refinerEffort,
                models: viewModel.refinerModels
            )
            Label(
                refinementProviderRaw == RefinementProvider.codex.rawValue
                    ? "Signed-in Codex account · no API key required"
                    : "OpenAI API key from Keychain",
                systemImage: refinementProviderRaw == RefinementProvider.codex.rawValue ? "checkmark.shield" : "key"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.top, 7)
        } label: {
            Label("Refinement Model", systemImage: "cpu")
                .font(.subheadline.weight(.medium))
        }
    }

    private func addTag() {
        viewModel.addTag(tagText)
        tagText = ""
    }

    private var depthDescription: String {
        switch viewModel.promptDepth {
        case 1...2: return "A compact prompt containing only the execution essentials."
        case 3...4: return "Focused structure, requirements, output, and relevant checks."
        case 5...6: return "Comprehensive by default: scope, constraints, deliverables, risks, and definition of done where relevant."
        case 7...8: return "Detailed execution guidance, edge cases, failure handling, and stronger verification."
        default: return "An exhaustive, non-repetitive specification for complex or high-stakes work."
        }
    }
}

struct FlowTags: View {
    let tags: [String]
    let onRemove: (String) -> Void
    var body: some View {
        HStack(spacing: 6) {
            ForEach(tags, id: \.self) { tag in
                HStack(spacing: 4) {
                    Text(tag).lineLimit(1)
                    Button { onRemove(tag) } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove \(tag) tag")
                }
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.quaternary, in: Capsule())
            }
        }
    }
}

struct ModelConfigurationView: View {
    let title: String
    @Binding var model: String
    @Binding var tier: ModelTier
    @Binding var effort: ReasoningEffort
    let models: [ModelDescriptor]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Quality", selection: tierBinding) {
                ForEach(ModelTier.allCases) { tier in Label(tier.rawValue, systemImage: tier.systemImage).tag(tier) }
            }
            .pickerStyle(.segmented)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.caption).foregroundStyle(.secondary)
                    TextField("Model identifier", text: $model)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityHint("The underlying model name")
                }
                Picker("Reasoning", selection: $effort) {
                    ForEach(supportedEfforts) { effort in Text(effort.displayName).tag(effort) }
                }
                .frame(width: 130)
            }
            if let descriptor = models.first(where: { $0.id == model }) {
                Text(descriptor.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var tierBinding: Binding<ModelTier> {
        Binding(get: { tier }, set: { newTier in
            tier = newTier
            if newTier != .custom, let candidate = models.first(where: { $0.tier == newTier }) {
                model = candidate.id
                if !candidate.supportedEfforts.contains(effort) { effort = candidate.supportedEfforts.first ?? .medium }
            }
        })
    }

    private var supportedEfforts: [ReasoningEffort] {
        models.first(where: { $0.id == model })?.supportedEfforts ?? ReasoningEffort.allCases
    }
}
