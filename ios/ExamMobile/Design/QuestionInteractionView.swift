import SwiftUI
import UIKit
import PhotosUI

struct QuestionInteractionView: View {
    @EnvironmentObject var env: AppEnvironment
    let question: Question
    @Binding var answerJson: String?
    @Binding var answerText: String
    var onChange: () -> Void

    @State private var orderKeys: [String] = []
    @State private var pairMap: [String: String] = [:]
    @State private var gapValues: [String: String] = [:]
    @State private var selectedKeys: [String] = []
    @State private var assocPairs: [[String]] = []
    @State private var assocPending = ""
    @State private var graphicGaps: [String: String] = [:]
    @State private var gapToken = ""
    @State private var pointX: Double?
    @State private var pointY: Double?
    @State private var pointXText = ""
    @State private var pointYText = ""
    @State private var sliderValue: Double = 0
    @State private var manualText = ""
    @State private var stageFailed = false
    @State private var uploadItem: PhotosPickerItem?
    @State private var uploadName = ""
    @State private var uploading = false
    @State private var loaded = false

    private var type: String { QuestionKit.resolvedType(question) }
    private var interaction: JSONValue? { question.interaction }
    private var imageUrl: String { interaction?["imageUrl"]?.stringValue ?? "" }
    private var hotspots: [Hotspot] { Hotspot.list(question) }
    private var hasImageStage: Bool {
        !imageUrl.isEmpty && !stageFailed && (showsPoint || !hotspots.isEmpty)
    }
    private var showsPoint: Bool { type == "SELECT_POINT" || type == "POSITION_OBJECT" }
    private var isGraphicType: Bool { InteractionType.graphic.contains(type) }
    private var isTokenHotspot: Bool { InteractionType.tokenHotspot.contains(type) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch type {
            case "ORDER": orderView
            case "MATCH", "ASSOCIATE": matchView
            case "GAP_MATCH", "INLINE_CHOICE": gapView
            case _ where isGraphicType && hasImageStage: graphicView
            case _ where isTokenHotspot: tokenHotspotView
            case "SELECT_POINT", "POSITION_OBJECT": pointView
            case "SLIDER": sliderView
            case "UPLOAD", "MEDIA": uploadView
            case "DRAWING", "CUSTOM", "PCI": manualView(placeholder: "请输入作答内容或说明")
            default: manualView(placeholder: "请输入作答内容")
            }
        }
        .onAppear { if !loaded { reset(); loaded = true } }
        .onChange(of: uploadItem) { _ in uploadSelected() }
    }

    // MARK: - ORDER

    private var orderView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("请按正确顺序排列：").font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
            ForEach(Array(orderKeys.enumerated()), id: \.offset) { index, key in
                HStack(spacing: 8) {
                    Text("\(index + 1)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 22, height: 22)
                        .background(Tokens.primary)
                        .clipShape(Circle())
                    HtmlText(content: QuestionKit.labelOf(question, key: key), fontSize: 14)
                    Spacer(minLength: 0)
                    Button("上移") { moveOrder(index, -1) }
                        .font(.system(size: 12))
                        .disabled(index == 0)
                        .foregroundColor(index == 0 ? Tokens.textTertiary : Tokens.textPrimary)
                    Button("下移") { moveOrder(index, 1) }
                        .font(.system(size: 12))
                        .disabled(index >= orderKeys.count - 1)
                        .foregroundColor(index >= orderKeys.count - 1 ? Tokens.textTertiary : Tokens.textPrimary)
                }
                .padding(10)
                .background(Tokens.surface)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Tokens.border, lineWidth: 1))
            }
        }
    }

    private func moveOrder(_ index: Int, _ delta: Int) {
        let target = index + delta
        guard orderKeys.indices.contains(index), orderKeys.indices.contains(target) else { return }
        orderKeys.swapAt(index, target)
        emitJSON(orderKeys)
    }

    // MARK: - MATCH

    private var matchView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(type == "MATCH" ? "请将左侧与右侧正确匹配：" : "请选择相互关联的项：")
                .font(.system(size: 13))
                .foregroundColor(Tokens.textSecondary)
            ForEach(QuestionKit.leftItems(question), id: \.key) { left in
                HStack(spacing: 8) {
                    HtmlText(content: left.content, fontSize: 14)
                    Spacer(minLength: 0)
                    Picker("请选择", selection: Binding(
                        get: { pairMap[left.key] ?? "" },
                        set: { value in
                            pairMap[left.key] = value
                            let pairs = QuestionKit.leftItems(question).compactMap { item -> [String]? in
                                guard let right = pairMap[item.key], !right.isEmpty else { return nil }
                                return [item.key, right]
                            }
                            emitJSON(pairs)
                        }
                    )) {
                        Text("请选择").tag("")
                        ForEach(QuestionKit.rightItems(question), id: \.key) { right in
                            Text(right.content).tag(right.key)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
                .padding(10)
                .background(Tokens.surface)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Tokens.border, lineWidth: 1))
            }
        }
    }

    // MARK: - GAP

    private var gapView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("请为每个空选择答案：").font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
            ForEach(QuestionKit.gapItems(question, type: type), id: \.key) { gap in
                HStack(spacing: 8) {
                    Text(gap.content.isEmpty ? gap.key : gap.content)
                        .font(.system(size: 14))
                        .foregroundColor(Tokens.textPrimary)
                    Spacer(minLength: 0)
                    Picker("请选择", selection: Binding(
                        get: { gapValues[gap.key] ?? "" },
                        set: { value in
                            gapValues[gap.key] = value
                            emitJSON(gapValues.filter { !$0.value.isEmpty })
                        }
                    )) {
                        Text("请选择").tag("")
                        ForEach(QuestionKit.gapChoices(question), id: \.key) { choice in
                            Text(choice.content.isEmpty ? choice.key : choice.content).tag(choice.key)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
                .padding(10)
                .background(Tokens.surface)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Tokens.border, lineWidth: 1))
            }
        }
    }

    // MARK: - Graphic stage

    private var graphicView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(stageHint).font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
            GraphicStage(
                question: question,
                hotspots: hotspots,
                showsPoint: showsPoint,
                point: showsPoint ? pointX.flatMap { x in pointY.map { CGPoint(x: x, y: $0) } } : nil,
                isActive: isActiveKey,
                failed: $stageFailed,
                onHotspot: handleHotspot,
                onPoint: handleStagePoint
            )
            if stageFailed {
                Text("图片加载失败，请使用下方备选作答方式。")
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.warning)
                tokenHotspotView
            }
            if type == "GRAPHIC_GAP_MATCH" && !stageFailed {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(QuestionKit.gapChoices(question), id: \.key) { choice in
                            Button(choice.content.isEmpty ? choice.key : choice.content) {
                                gapToken = gapToken == choice.key ? "" : choice.key
                            }
                            .font(.system(size: 13))
                            .foregroundColor(gapToken == choice.key ? Tokens.primary : Tokens.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(gapToken == choice.key ? Tokens.primarySoft : Tokens.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(gapToken == choice.key ? Tokens.primary : Tokens.border, lineWidth: 1))
                        }
                    }
                }
                Text("先选择下方选项，再点击图片区域完成匹配。")
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
            }
            if type == "GRAPHIC_ASSOCIATE" && !stageFailed {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(assocPairs.enumerated()), id: \.offset) { index, pair in
                            HStack(spacing: 4) {
                                Text("\(QuestionKit.labelOf(question, key: pair[0])) ↔ \(QuestionKit.labelOf(question, key: pair[1]))")
                                    .font(.system(size: 12))
                                Button("移除") { removePair(index) }
                                    .font(.system(size: 11))
                                    .foregroundColor(Tokens.danger)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Tokens.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Tokens.border, lineWidth: 1))
                        }
                        if assocPairs.isEmpty {
                            Text("依次点击两个区域建立关联。")
                                .font(.system(size: 12))
                                .foregroundColor(Tokens.textSecondary)
                        }
                    }
                }
            }
            if showsPoint {
                HStack(spacing: 10) {
                    Text("已选坐标：X \(pointText(pointX)) / Y \(pointText(pointY))")
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.textSecondary)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 8) {
                    TextField("X", text: $pointXText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    TextField("Y", text: $pointYText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    Button("确认位置") { confirmPoint() }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Tokens.primary)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 36)
                        .background(Tokens.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
        }
    }

    private var stageHint: String {
        switch type {
        case "HOT_SPOT": return "请点击图片中的正确区域："
        case "GRAPHIC_ORDER": return "请按正确顺序依次点击图片区域："
        case "GRAPHIC_ASSOCIATE": return "请依次点击两个区域建立关联："
        case "GRAPHIC_GAP_MATCH": return "请将下方选项匹配到图片区域："
        case "SELECT_POINT", "POSITION_OBJECT": return "请在图片上点击正确位置："
        default: return "请完成图形作答："
        }
    }

    private func isActiveKey(_ key: String) -> Bool {
        if type == "GRAPHIC_ASSOCIATE" {
            return assocPending == key || assocPairs.contains { $0.contains(key) }
        }
        if type == "GRAPHIC_GAP_MATCH" { return graphicGaps[key] != nil }
        return selectedKeys.contains(key)
    }

    private func handleHotspot(_ key: String) {
        if type == "GRAPHIC_ASSOCIATE" {
            if assocPending.isEmpty {
                assocPending = key
                return
            }
            if assocPending == key {
                assocPending = ""
                return
            }
            let pair = [assocPending, key]
            let exists = assocPairs.contains { ($0.count >= 2) && (($0[0] == pair[0] && $0[1] == pair[1]) || ($0[0] == pair[1] && $0[1] == pair[0])) }
            if !exists { assocPairs.append(pair) }
            assocPending = ""
            emitJSON(assocPairs)
            return
        }
        if type == "GRAPHIC_GAP_MATCH" {
            if !gapToken.isEmpty {
                graphicGaps[key] = gapToken
                gapToken = ""
                emitJSON(graphicGaps)
            }
            return
        }
        toggleKey(key)
    }

    private func handleStagePoint(_ point: CGPoint) {
        pointX = (point.x * 100).rounded() / 100
        pointY = (point.y * 100).rounded() / 100
        pointXText = pointText(pointX)
        pointYText = pointText(pointY)
        emitJSON(["x": pointX ?? 0, "y": pointY ?? 0])
    }

    private func removePair(_ index: Int) {
        guard assocPairs.indices.contains(index) else { return }
        assocPairs.remove(at: index)
        emitJSON(assocPairs)
    }

    // MARK: - Token hotspot

    private var tokenHotspotView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("请选择正确区域/选项：").font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(QuestionKit.hotspotItems(question), id: \.key) { item in
                    Button {
                        toggleKey(item.key)
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.key)
                            if !item.content.isEmpty {
                                HtmlText(content: item.content, fontSize: 12)
                            }
                        }
                        .font(.system(size: 13))
                        .foregroundColor(selectedKeys.contains(item.key) ? Tokens.primary : Tokens.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .background(selectedKeys.contains(item.key) ? Tokens.primarySoft : Tokens.surface)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(selectedKeys.contains(item.key) ? Tokens.primary : Tokens.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func toggleKey(_ key: String) {
        if let index = selectedKeys.firstIndex(of: key) {
            selectedKeys.remove(at: index)
        } else {
            selectedKeys.append(key)
        }
        emitJSON(selectedKeys)
    }

    // MARK: - Point

    private var pointView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("请在图片上选择位置（无图片时可输入坐标）：")
                .font(.system(size: 13))
                .foregroundColor(Tokens.textSecondary)
            HStack(spacing: 8) {
                TextField("X", text: $pointXText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                TextField("Y", text: $pointYText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                Button("确认位置") { confirmPoint() }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Tokens.primary)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 36)
                    .background(Tokens.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }

    private func confirmPoint() {
        pointX = Double(pointXText)
        pointY = Double(pointYText)
        emitJSON(["x": pointX ?? 0, "y": pointY ?? 0])
    }

    // MARK: - SLIDER

    private var sliderView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("请拖动滑块选择答案：\(sliderText)").font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
            Slider(
                value: Binding(
                    get: { sliderValue },
                    set: { value in
                        sliderValue = value
                        emitJSON(value)
                    }
                ),
                in: sliderMin...max(sliderMax, sliderMin + 0.0001),
                step: max(sliderStep, 0.0001)
            )
            .tint(Tokens.primary)
        }
    }

    private var sliderMin: Double { interaction?["min"]?.doubleValue ?? 0 }
    private var sliderMax: Double { interaction?["max"]?.doubleValue ?? 100 }
    private var sliderStep: Double { interaction?["step"]?.doubleValue ?? 1 }
    private var sliderText: String {
        sliderValue.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(sliderValue)) : String(format: "%.2f", sliderValue)
    }

    // MARK: - Upload / manual

    private var uploadView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(uploadHint).font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
            HStack(spacing: 10) {
                PhotosPicker(selection: $uploadItem, matching: .images) {
                    Text(uploading ? "上传中…" : "选择文件")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Tokens.primary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(Tokens.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .disabled(uploading)
                if !uploadName.isEmpty {
                    Text(uploadName)
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.textSecondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var uploadHint: String {
        if type == "UPLOAD" { return "请上传作答文件；具体文件由监考端接收并人工评阅。" }
        if type == "MEDIA" { return "请上传音频/视频作答文件。" }
        if type == "DRAWING" { return "请在纸上绘图后拍照上传，或填写作答说明。" }
        if type == "PCI" { return "该题为可移植自定义交互，请在支持的客户端中作答。" }
        return "该题型需要人工评阅，请填写作答说明。"
    }

    private func uploadSelected() {
        guard let item = uploadItem else { return }
        uploading = true
        Task { @MainActor in
            defer { uploading = false }
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { return }
                let resp = try await env.repository.faceUpload(data: data, filename: "answer.jpg")
                let name = resp.url ?? "已选择图片"
                uploadName = name
                emitText(name)
            } catch {
                uploadName = "已选择图片（上传失败）"
                emitText(uploadName)
            }
        }
    }

    private func manualView(placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("该题型需要人工评阅，请填写作答内容或说明。")
                .font(.system(size: 13))
                .foregroundColor(Tokens.textSecondary)
            TextEditor(text: Binding(
                get: { manualText },
                set: { value in
                    manualText = value
                    emitText(value)
                }
            ))
            .frame(minHeight: 120)
            .padding(6)
            .background(Tokens.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(alignment: .topLeading) {
                if manualText.isEmpty {
                    Text(placeholder)
                        .font(.system(size: 14))
                        .foregroundColor(Tokens.textTertiary)
                        .padding(.top, 14)
                        .padding(.leading, 12)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    // MARK: - Reset / emit

    private func reset() {
        let parsed = JSONValue.parse(answerJson)
        orderKeys = parsed?.arrayValue?.compactMap { $0.stringValue }.filter { !$0.isEmpty } ?? []
        if orderKeys.isEmpty { orderKeys = QuestionKit.presetKeys(question) }

        pairMap = [:]
        if let pairs = parsed?.arrayValue {
            for pair in pairs {
                if let values = pair.arrayValue, values.count >= 2,
                   let left = values[0].stringValue, let right = values[1].stringValue {
                    pairMap[left] = right
                }
            }
        }

        gapValues = [:]
        if let object = parsed?.objectValue, type != "GRAPHIC_GAP_MATCH" {
            for (key, value) in object {
                if let text = value.stringValue { gapValues[key] = text }
            }
        }

        selectedKeys = []
        if let values = parsed?.arrayValue, type != "GRAPHIC_ASSOCIATE" {
            selectedKeys = values.compactMap { $0.stringValue }.filter { !$0.isEmpty }
        }

        assocPairs = []
        if let pairs = parsed?.arrayValue, type == "GRAPHIC_ASSOCIATE" {
            assocPairs = pairs.compactMap { pair in
                guard let values = pair.arrayValue, values.count >= 2,
                      let left = values[0].stringValue, let right = values[1].stringValue else { return nil }
                return [left, right]
            }
        }
        assocPending = ""

        graphicGaps = [:]
        if let object = parsed?.objectValue, type == "GRAPHIC_GAP_MATCH" {
            for (key, value) in object {
                if let text = value.stringValue { graphicGaps[key] = text }
            }
        }
        gapToken = ""

        pointX = parsed?["x"]?.doubleValue
        pointY = parsed?["y"]?.doubleValue
        pointXText = pointText(pointX)
        pointYText = pointText(pointY)

        if let number = parsed?.doubleValue {
            sliderValue = number
        } else if let number = parsed?["value"]?.doubleValue {
            sliderValue = number
        } else {
            sliderValue = 0
        }

        manualText = answerText
        uploadName = answerText
    }

    private func pointText(_ value: Double?) -> String {
        guard let value = value else { return "-" }
        return value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.2f", value)
    }

    private func emitJSON(_ value: Any) {
        answerJson = QuestionKit.encode(value)
        answerText = ""
        onChange()
    }

    private func emitText(_ value: String) {
        answerJson = nil
        answerText = value
        onChange()
    }
}

private struct GraphicStage: View {
    let question: Question
    let hotspots: [Hotspot]
    let showsPoint: Bool
    let point: CGPoint?
    let isActive: (String) -> Bool
    @Binding var failed: Bool
    let onHotspot: (String) -> Void
    let onPoint: (CGPoint) -> Void

    @State private var image: UIImage?
    @State private var imageSize: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            let fitted = fitRect(imageSize, in: geo.size)
            ZStack(alignment: .topLeading) {
                if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: fitted.width, height: fitted.height)
                        .position(x: fitted.midX, y: fitted.midY)
                } else if failed {
                    Text("图片加载失败")
                        .font(.system(size: 13))
                        .foregroundColor(Tokens.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ProgressView().tint(Tokens.primary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                Canvas { context, _ in
                    for hotspot in hotspots {
                        guard let path = pathFor(hotspot, fitted: fitted) else { continue }
                        let active = isActive(hotspot.key)
                        context.fill(path, with: .color(Tokens.primary.opacity(active ? 0.35 : 0.08)))
                        context.stroke(path, with: .color(active ? Tokens.primaryDeep : Tokens.primary), lineWidth: active ? 2.5 : 1.5)
                    }
                    if showsPoint, let point = point, imageSize.width > 0 {
                        let mapped = CGPoint(
                            x: fitted.origin.x + point.x / imageSize.width * fitted.width,
                            y: fitted.origin.y + point.y / imageSize.height * fitted.height
                        )
                        let radius = max(fitted.width / 80, 8)
                        let rect = CGRect(x: mapped.x - radius, y: mapped.y - radius, width: radius * 2, height: radius * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(Tokens.danger.opacity(0.75)))
                        context.stroke(Path(ellipseIn: rect), with: .color(.white), lineWidth: 2)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            guard imageSize.width > 0, imageSize.height > 0, fitted.width > 0, fitted.height > 0 else { return }
                            let local = value.location
                            let x = (local.x - fitted.origin.x) / fitted.width * imageSize.width
                            let y = (local.y - fitted.origin.y) / fitted.height * imageSize.height
                            guard x >= 0, y >= 0, x <= imageSize.width, y <= imageSize.height else { return }
                            if showsPoint {
                                onPoint(CGPoint(x: x, y: y))
                                return
                            }
                            if let hotspot = hotspots.first(where: { $0.hitTest(CGPoint(x: x, y: y)) }) {
                                onHotspot(hotspot.key)
                            }
                        }
                )
            }
        }
        .aspectRatio(imageSize.width > 0 && imageSize.height > 0 ? imageSize.width / imageSize.height : 4.0 / 3.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .task(id: question.interaction?["imageUrl"]?.stringValue ?? "") {
            await load()
        }
    }

    @MainActor
    private func load() async {
        failed = false
        let raw = question.interaction?["imageUrl"]?.stringValue ?? ""
        guard let url = URL(string: raw), !raw.isEmpty else {
            failed = true
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let loaded = UIImage(data: data) else {
                failed = true
                return
            }
            image = loaded
            imageSize = loaded.size
        } catch {
            failed = true
        }
    }

    private func fitRect(_ size: CGSize, in container: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0, container.width > 0, container.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }
        let scale = min(container.width / size.width, container.height / size.height)
        let width = size.width * scale
        let height = size.height * scale
        return CGRect(x: (container.width - width) / 2, y: (container.height - height) / 2, width: width, height: height)
    }

    private func pathFor(_ hotspot: Hotspot, fitted: CGRect) -> Path? {
        guard imageSize.width > 0, imageSize.height > 0 else { return nil }
        func x(_ value: Double) -> CGFloat { fitted.origin.x + CGFloat(value) / imageSize.width * fitted.width }
        func y(_ value: Double) -> CGFloat { fitted.origin.y + CGFloat(value) / imageSize.height * fitted.height }
        let nums = hotspot.nums
        var path = Path()
        switch hotspot.shape {
        case "circle":
            guard nums.count >= 3 else { return nil }
            let radius = CGFloat(max(nums[2], 1)) / imageSize.width * fitted.width
            path.addEllipse(in: CGRect(x: x(nums[0]) - radius, y: y(nums[1]) - radius, width: radius * 2, height: radius * 2))
        case "ellipse":
            guard nums.count >= 4 else { return nil }
            let rx = CGFloat(max(nums[2], 1)) / imageSize.width * fitted.width
            let ry = CGFloat(max(nums[3], 1)) / imageSize.height * fitted.height
            path.addEllipse(in: CGRect(x: x(nums[0]) - rx, y: y(nums[1]) - ry, width: rx * 2, height: ry * 2))
        case "poly":
            guard nums.count >= 6 else { return nil }
            var index = 0
            while index + 1 < nums.count {
                let point = CGPoint(x: x(nums[index]), y: y(nums[index + 1]))
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                index += 2
            }
            path.closeSubpath()
        default:
            guard nums.count >= 4 else { return nil }
            path.addRect(CGRect(
                x: x(min(nums[0], nums[2])),
                y: y(min(nums[1], nums[3])),
                width: abs(x(nums[0]) - x(nums[2])),
                height: abs(y(nums[1]) - y(nums[3]))
            ))
        }
        return path
    }
}
