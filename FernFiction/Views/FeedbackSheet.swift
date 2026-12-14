import SwiftUI

private struct FeedbackSenderKey: EnvironmentKey {
    static let defaultValue: (any FeedbackSending)? = nil
}

extension EnvironmentValues {
    /// Where feedback goes; `nil` in builds with no server, where the form offers to share the note instead.
    var feedbackSender: (any FeedbackSending)? {
        get { self[FeedbackSenderKey.self] }
        set { self[FeedbackSenderKey.self] = newValue }
    }
}

/// The reader-test feedback form (READER-TEST.md section 6): a topic, a note, an optional tester code, and a plain
/// list of everything that goes with it. Opened from Profile, and from a book page with that book attached.
struct FeedbackSheet: View {
    let screen: String
    var book: Book? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.feedbackSender) private var sender
    @AppStorage("testerCode") private var testerCode = ""
    @State private var topic: FeedbackTopic
    @State private var message = ""
    @State private var state = SendState.editing

    enum SendState: Equatable { case editing, sending, sent, failed(String) }

    init(screen: String, book: Book? = nil, topic: FeedbackTopic = .choosing, message: String = "") {
        self.screen = screen
        self.book = book
        _topic = State(initialValue: topic)
        _message = State(initialValue: message)
    }

    private var note: FeedbackNote {
        FeedbackNote(topic: topic, message: message, testerCode: testerCode, screen: screen,
                     bookID: book?.id, bookTitle: book?.title, appVersion: FeedbackNote.appVersion())
    }

    var body: some View {
        NavigationStack {
            Group {
                if state == .sent { thanks } else { form }
            }
            .background(Theme.ground)
            .navigationTitle("Send feedback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if state != .sent { Button("Cancel") { dismiss() } }
                }
                ToolbarItem(placement: .confirmationAction) { confirm }
            }
            .tint(Theme.accent)
        }
        .interactiveDismissDisabled(!note.trimmedMessage.isEmpty && state != .sent)
    }

    private var form: some View {
        Form {
            Section {
                Picker(selection: $topic) {
                    ForEach(FeedbackTopic.allCases) { Text($0.label).font(.reading(.body)).tag($0) }
                } label: {
                    Text("Topic").font(.reading(.body))
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: { heading("What about") }
            .listRowBackground(Theme.plate)

            Section {
                TextField(topic.prompt, text: $message, axis: .vertical)
                    .font(.reading(.body))
                    .lineLimit(5...12)
            } header: { heading("Your note") } footer: {
                if !message.isEmpty, let problem = note.problem { caption(problem) }
            }
            .listRowBackground(Theme.plate)

            Section {
                TextField("Like R3", text: $testerCode)
                    .font(.reading(.body))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
            } header: { heading("Tester code (optional)") } footer: {
                caption("From whoever invited you to the test. Remembered on this phone.")
            }
            .listRowBackground(Theme.plate)

            Section {
                ForEach(note.attachments, id: \.self) { Text($0).font(.reading(.body)).foregroundStyle(Theme.ink) }
            } header: { heading("Sent with your note") } footer: {
                caption("Nothing else: no name, email, location or device ID.")
            }
            .listRowBackground(Theme.plate)

            if case .failed(let why) = state {
                Section {
                    Text(why).font(.reading(.body)).foregroundStyle(Theme.ink)
                    share("Share it instead")
                }
                .listRowBackground(Theme.oat)
            } else if sender == nil {
                Section {
                    Text("This build can't send feedback. Share your note by message or email instead.")
                        .font(.reading(.body)).foregroundStyle(Theme.ink)
                }
                .listRowBackground(Theme.oat)
            }
        }
        .scrollContentBackground(.hidden)
        .disabled(state == .sending)
    }

    private var thanks: some View {
        ContentUnavailableView {
            Label("Thank you", systemImage: "checkmark.circle")
        } description: {
            Text("Your note is in. Send another whenever something helps or gets in the way.")
        } actions: {
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder private var confirm: some View {
        switch state {
        case .sent: Button("Done") { dismiss() }
        case .sending: ProgressView()
        default:
            if sender == nil {
                share("Share").disabled(!note.canSend)
            } else {
                Button("Send") { Task { await send() } }.disabled(!note.canSend)
            }
        }
    }

    private func share(_ title: String) -> some View {
        ShareLink(item: note.shareText) { Label(title, systemImage: "square.and.arrow.up") }
    }

    private func send() async {
        guard let sender, note.canSend else { return }
        state = .sending
        do {
            try await sender.send(note)
            message = ""
            state = .sent
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.reading(.footnote, weight: 600)).foregroundStyle(Theme.inkSoft)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.reading(.footnote)).foregroundStyle(Theme.inkSoft)
    }
}
