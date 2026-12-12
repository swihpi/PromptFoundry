import SwiftUI

struct ClarificationAnswersView: View {
    @ObservedObject var viewModel: WorkspaceViewModel
    @Environment(\.dismiss) private var dismiss
    let questions: [String]

    private var answered: Int {
        questions.filter { !(viewModel.clarificationAnswers[$0] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(viewModel.draft.title).font(.headline).foregroundStyle(FoundryStyle.accent).lineLimit(1)
                    Text("A few details").font(.system(size: 32, weight: .medium, design: .serif))
                }
                Spacer()
                Image(systemName: "square.3.layers.3d").font(.system(size: 40)).foregroundStyle(FoundryStyle.accent)
            }.padding(.bottom, 12)
            Text("Answer any questions you like. Applying your answers adds them to the saved context and generates a revised prompt.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ProgressView(value: Double(answered), total: Double(max(1, questions.count))).padding(.vertical, 18)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(questions.indices, id: \.self) { index in
                        let question = questions[index]
                        VStack(alignment: .leading, spacing: 10) {
                            Text("\(index + 1).  \(question)").font(.system(size: 15, weight: .medium)).textSelection(.enabled)
                            TextField("Your answer (optional)", text: Binding(
                                get: { viewModel.clarificationAnswers[question] ?? "" },
                                set: { viewModel.clarificationAnswers[question] = $0 }
                            ), axis: .vertical)
                            .textFieldStyle(.plain).font(.system(size: 15)).lineLimit(2...8)
                            .padding(12).background(FoundryStyle.inset, in: RoundedRectangle(cornerRadius: 10))
                            .accessibilityLabel(question)
                        }
                    }
                }.padding(4)
            }
            Divider().padding(.vertical, 18)
            HStack {
                Text("\(answered) of \(questions.count) answered").foregroundStyle(.secondary)
                Spacer()
                Button("Later") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply & improve", systemImage: "sparkles") {
                    dismiss()
                    viewModel.applyClarificationAnswers()
                }.buttonStyle(FoundryAction()).disabled(answered == 0 || !viewModel.canUsePrompt)
            }
        }.padding(32).frame(width: 660, height: 554).background(FoundryStyle.canvas)
    }
}
