import SwiftUI

// AI Wellness Assistant — Feature 9 · OWNER: Ali Hussain
// Design: Figma "AI Wellness Assistant" (19:3089) · design document page 61.
//
// A chat-style screen with general, non-medical guidance. It is wired to `AssistantService`
// (RecommendationModels.swift); the prototype uses `MockAssistantService`, so NO live AI
// service, key or cost is involved. Any real implementation later must stay free.

/// The chat with the AI assistant.
struct AIAssistantView: View {
    let contextID: String?

    @Environment(RecommendationStore.self) private var recommendations
    @Environment(WorkoutStore.self) private var workouts
    @Environment(Router.self) private var router
    @State private var composer = AssistantComposerViewModel()
    @FocusState private var fieldFocused: Bool

    private var context: Recommendation? {
        contextID.flatMap { recommendations.recommendation(id: $0, exercises: workouts.exercises) }
    }

    var body: some View {
        @Bindable var composer = composer

        ZStack {
            WTBackground()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: WTSpace.m) {
                        Text("Wellness Assistant").wtTitle().fixedSize(horizontal: false, vertical: true)

                        InlineMessage(
                            text: "General information only, not medical advice. For health concerns, speak to a qualified professional or emergency services.",
                            kind: .info)

                        Text("Chats aren't saved: they are deleted when you close the app or log out. Messages go to a free AI service that may keep them, so don't type personal details.")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        ForEach(recommendations.messages) { message in
                            ChatBubble(message: message).id(message.id)
                        }

                        if recommendations.isAssistantTyping {
                            HStack(spacing: 6) {
                                ProgressView().tint(WTColor.violet)
                                Text("Thinking…").wtSecondaryText()
                            }
                            .id("typing")
                            .accessibilityLabel("The assistant is typing")
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .frame(maxWidth: 720, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, WTSpace.l)
                    .padding(.top, WTSpace.s)
                    .padding(.bottom, WTSpace.m)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: recommendations.messages.count) { _, _ in
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
                .onChange(of: recommendations.isAssistantTyping) { _, _ in
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(RecommendationStore.suggestedPrompts, id: \.self) { prompt in
                            Button {
                                composer.fill(with: prompt)
                                fieldFocused = true
                            } label: {
                                Text(prompt)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(WTColor.violet)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 34)
                                    .background(WTColor.violet.opacity(0.12), in: Capsule())
                                    .overlay(Capsule().strokeBorder(WTColor.violet.opacity(0.6), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)

                HStack(spacing: 10) {
                    TextField("", text: $composer.text,
                              prompt: Text("Ask a general question (no health details)").foregroundStyle(WTColor.textMuted),
                              axis: .vertical)
                        .lineLimit(1...3)
                        .focused($fieldFocused)
                        .foregroundStyle(WTColor.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .wtGlass(radius: WTRadius.control)
                        .submitLabel(.send)
                        .onSubmit(send)

                    Button(action: send) {
                        Image(systemName: "paperplane.fill")
                            .font(.headline)
                            .foregroundStyle(WTColor.onAccent)
                            .frame(width: 48, height: 48)
                            .background(WTColor.violet.opacity(composer.canSend ? 1 : 0.4), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!composer.canSend || recommendations.isAssistantTyping)
                    .accessibilityLabel("Send message")
                }

                HStack(spacing: 0) {
                    LinkButton(title: "Clear Chat") {
                        recommendations.clearConversation()
                        recommendations.beginConversation(context: context)
                    }
                    .disabled(recommendations.isAssistantTyping)
                    LinkButton(title: "Back to Recommendations") { router.pop() }
                }
            }
            .frame(maxWidth: 720)
            .padding(.horizontal, WTSpace.l)
            .padding(.top, 10)
            .padding(.bottom, 4)
            .background(.ultraThinMaterial)
        }
        .wtBackPill("Recommendations Dashboard")
        .task { recommendations.beginConversation(context: context) }
    }

    /// Sends the typed question.
    private func send() {
        let current = context
        Task { await composer.send(using: recommendations, context: current) }
    }
}

// MARK: - Bubble

/// One message in the chat.
private struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        let isUser = message.sender == .user
        HStack {
            if isUser { Spacer(minLength: 48) }
            Text(message.text)
                .font(.body)
                .foregroundStyle(WTColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .wtGlass(radius: 18, tint: isUser ? nil : WTColor.violet)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(isUser ? Color.clear : WTColor.violet.opacity(0.6), lineWidth: 1)
                )
            if !isUser { Spacer(minLength: 48) }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(isUser ? "You" : "Assistant"): \(message.text)")
    }
}
