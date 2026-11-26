import SwiftUI
import AVFoundation

struct CompositeQuestionView: View {
    @ObservedObject var vm: ExamTakingViewModel
    let number: Int
    let group: QuestionGroup
    let questions: [Question]

    private var material: String { group.material ?? "" }
    private var materialFormat: String { (group.materialFormat ?? "HTML").uppercased() }

    private var materialUrl: String {
        let trimmed = material.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.lowercased().hasPrefix("http") ? trimmed : ""
    }

    private var audioUrl: String {
        if let value = group.capabilities?["audioUrl"]?.stringValue, !value.isEmpty { return value }
        return materialFormat == "AUDIO" ? materialUrl : ""
    }

    private var imageUrl: String {
        if let value = group.capabilities?["imageUrl"]?.stringValue, !value.isEmpty { return value }
        return materialFormat == "IMAGE" ? materialUrl : ""
    }

    private var showMaterial: Bool {
        !material.isEmpty && (!audioUrl.isEmpty || !imageUrl.isEmpty || ["HTML", "TEXT", "MIXED"].contains(materialFormat))
    }

    private var kindText: String {
        let title = group.title ?? ""
        return title.isEmpty ? QuestionKit.kindText(group.kind) : title
    }

    private var inlineParts: [(text: String, blank: Int?)] {
        let cleaned = material
            .replacingOccurrences(of: "(?is)<!--[\\s\\S]*?-->", with: "", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var result: [(String, Int?)] = []
        guard let regex = try? NSRegularExpression(pattern: "\\{\\{\\s*(\\d+)\\s*\\}\\}") else {
            return [(cleaned, nil)]
        }
        let ns = cleaned as NSString
        var last = 0
        for match in regex.matches(in: cleaned, range: NSRange(location: 0, length: ns.length)) {
            if match.range.location > last {
                result.append((ns.substring(with: NSRange(location: last, length: match.range.location - last)), nil))
            }
            let numberText = ns.substring(with: match.range(at: 1))
            result.append(("", max((Int(numberText) ?? 1) - 1, 0)))
            last = match.range.location + match.range.length
        }
        if last < ns.length {
            result.append((ns.substring(from: last), nil))
        }
        return result
    }

    private var inlineMode: Bool {
        QuestionKit.inlineKinds.contains((group.kind ?? "").uppercased()) && inlineParts.contains { $0.blank != nil }
    }

    private var inlineHints: [(no: Int, stem: String)] {
        questions.enumerated().compactMap { index, question in
            let stem = question.stem ?? ""
            return stem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : (index + 1, stem)
        }
    }

    private var saveText: String {
        let statuses = questions.map { vm.saveStatus[$0.paperQuestionId ?? ""] ?? "pending" }
        if statuses.contains("saving") { return "保存中" }
        if statuses.contains("error") { return "保存失败" }
        if !statuses.isEmpty && statuses.allSatisfy({ $0 == "saved" }) { return "已保存" }
        return "待保存"
    }

    var body: some View {
        SectionCard(padding: 0) {
            HStack(spacing: 8) {
                Text("第 \(number) 题")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Tokens.textPrimary)
                TagPill(text: kindText, fg: Tokens.primary, bg: Tokens.primarySoft)
                Spacer(minLength: 0)
                Text(saveText)
                    .font(.system(size: 11))
                    .foregroundColor(saveText == "已保存" ? Tokens.success : (saveText == "保存失败" ? Tokens.danger : Tokens.textTertiary))
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            if showMaterial {
                VStack(alignment: .leading, spacing: 6) {
                    if let title = group.title, !title.isEmpty {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                    }
                    if !audioUrl.isEmpty, let url = URL(string: audioUrl) {
                        AudioMaterialView(url: url)
                    } else if !imageUrl.isEmpty, let url = URL(string: imageUrl) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFit()
                        } placeholder: {
                            Tokens.surfaceAlt.frame(height: 120)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    } else {
                        RichText(content: material, fontSize: 15)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tokens.surfaceAlt.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Tokens.border, lineWidth: 1))
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }

            if inlineMode {
                inlineContent
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(questions.enumerated()), id: \.offset) { index, question in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Text("\(index + 1)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Tokens.primary)
                                    .frame(width: 22, height: 22)
                                    .background(Tokens.primarySoft)
                                    .clipShape(Circle())
                                Text(QuestionKit.typeText(QuestionKit.resolvedType(question)))
                                    .font(.system(size: 12))
                                    .foregroundColor(Tokens.textSecondary)
                                Spacer(minLength: 0)
                                Text("\(Formatters.scoreText(question.score)) 分")
                                    .font(.system(size: 12))
                                    .foregroundColor(Tokens.textSecondary)
                            }
                            if let stem = question.stem, !stem.isEmpty {
                                RichText(content: stem, fontSize: 15)
                            }
                            QuestionAnswerArea(vm: vm, question: question)
                        }
                        .padding(.vertical, 14)
                        if index < questions.count - 1 { DividerLine() }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
        }
    }

    private var inlineContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(inlineParts.enumerated()), id: \.offset) { _, part in
                if let blank = part.blank {
                    HStack(spacing: 8) {
                        Text("第 \(blank + 1) 空")
                            .font(.system(size: 12))
                            .foregroundColor(Tokens.primary)
                            .frame(minWidth: 58, alignment: .leading)
                        if let question = blankQuestion(blank) {
                            if QuestionKit.resolvedType(question) == "FILL" {
                                TextField("填写答案", text: Binding(
                                    get: { vm.fillValues[question.paperQuestionId ?? ""]?.first ?? "" },
                                    set: { vm.updateFill(question, index: 0, value: $0) }
                                ))
                                .textFieldStyle(.roundedBorder)
                            } else {
                                Picker("请选择", selection: Binding(
                                    get: { vm.selectedKeys(question).first ?? "" },
                                    set: { value in
                                        guard !value.isEmpty else { return }
                                        vm.setAnswerJson(question, QuestionKit.encodeStrings([value]))
                                    }
                                )) {
                                    Text("请选择").tag("")
                                    ForEach(question.options ?? [], id: \.key) { option in
                                        Text("\(option.key ?? ""). \(option.text ?? option.content ?? "")").tag(option.key ?? "")
                                    }
                                }
                                .pickerStyle(.menu)
                                .labelsHidden()
                            }
                        }
                        Spacer(minLength: 0)
                    }
                } else if !part.text.isEmpty {
                    Text(part.text)
                        .font(.system(size: 16))
                        .foregroundColor(Tokens.textPrimary)
                        .lineSpacing(6)
                }
            }
            if !inlineHints.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(inlineHints.enumerated()), id: \.offset) { _, hint in
                        HStack(alignment: .top, spacing: 8) {
                            Text("第 \(hint.no) 空")
                                .font(.system(size: 12))
                                .foregroundColor(Tokens.primary)
                                .frame(minWidth: 58, alignment: .leading)
                            RichText(content: hint.stem, fontSize: 13)
                        }
                    }
                }
                .padding(.top, 10)
                .overlay(alignment: .top) { DividerLine() }
            }
        }
        .padding(16)
    }

    private func blankQuestion(_ index: Int) -> Question? {
        questions.indices.contains(index) ? questions[index] : nil
    }
}

struct QuestionAnswerArea: View {
    @ObservedObject var vm: ExamTakingViewModel
    let question: Question

    private var type: String { QuestionKit.resolvedType(question) }

    var body: some View {
        Group {
            if QuestionKit.isAdvanced(type) {
                QuestionInteractionView(
                    question: question,
                    answerJson: jsonBinding,
                    answerText: textBinding,
                    onChange: { vm.flagDirty(question) }
                )
                .id(question.paperQuestionId ?? UUID().uuidString)
            } else if QuestionKit.isChoice(type) {
                VStack(spacing: 10) {
                    ForEach(question.options ?? [], id: \.key) { option in
                        let key = option.key ?? ""
                        let selected = vm.isSelected(question, key)
                        Button { vm.choose(question, key) } label: {
                            HStack(spacing: 10) {
                                Text(key)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(selected ? .white : Tokens.textPrimary)
                                    .frame(width: 24, height: 24)
                                    .background(selected ? Tokens.primary : Tokens.surfaceAlt)
                                    .clipShape(Circle())
                                HtmlText(content: option.text ?? option.content, fontSize: 15)
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(selected ? Tokens.primarySoft : Tokens.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(selected ? Tokens.primary : Tokens.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else if type == "FILL" {
                let count = max(question.blanks ?? 1, 1)
                VStack(spacing: 10) {
                    ForEach(0..<count, id: \.self) { index in
                        HStack(spacing: 10) {
                            Text("第\(index + 1)空")
                                .font(.system(size: 13))
                                .foregroundColor(Tokens.textSecondary)
                                .frame(width: 58, alignment: .leading)
                            TextField("请输入答案", text: Binding(
                                get: {
                                    let values = vm.fillValues[question.paperQuestionId ?? ""] ?? []
                                    return values.indices.contains(index) ? values[index] : ""
                                },
                                set: { vm.updateFill(question, index: index, value: $0) }
                            ))
                            .textFieldStyle(.roundedBorder)
                        }
                    }
                }
            } else {
                TextEditor(text: textBinding)
                    .frame(minHeight: 140)
                    .padding(6)
                    .background(Tokens.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }

    private var jsonBinding: Binding<String?> {
        Binding(
            get: { vm.answer(of: question).answerJson },
            set: { vm.setAnswerJson(question, $0) }
        )
    }

    private var textBinding: Binding<String> {
        Binding(
            get: { vm.answer(of: question).answerText },
            set: { vm.setAnswerText(question, $0) }
        )
    }
}

private struct AudioMaterialView: View {
    let url: URL
    @State private var player: AVPlayer?
    @State private var playing = false

    var body: some View {
        HStack(spacing: 10) {
            Button {
                if player == nil { player = AVPlayer(url: url) }
                if playing {
                    player?.pause()
                } else {
                    player?.play()
                }
                playing.toggle()
            } label: {
                Image(systemName: playing ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(Tokens.primary)
            }
            .buttonStyle(.plain)
            Text("题组音频材料")
                .font(.system(size: 13))
                .foregroundColor(Tokens.textSecondary)
            Spacer(minLength: 0)
        }
        .onDisappear { player?.pause() }
    }
}
