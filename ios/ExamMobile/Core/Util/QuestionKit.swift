import Foundation
import CoreGraphics

enum JSONValue: Codable, Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            self = .null
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var stringValue: String? {
        switch self {
        case .string(let value): return value
        case .number(let value):
            return value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(value)
        case .bool(let value): return value ? "true" : "false"
        default: return nil
        }
    }

    var doubleValue: Double? {
        switch self {
        case .number(let value): return value
        case .string(let value): return Double(value)
        default: return nil
        }
    }

    var objectValue: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    var arrayValue: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    subscript(key: String) -> JSONValue? { objectValue?[key] }

    static func parse(_ raw: String?) -> JSONValue? {
        guard let raw = raw, let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(JSONValue.self, from: data)
    }
}

struct InteractionItem: Equatable {
    let key: String
    let content: String
}

enum QuestionKit {
    static let typeTexts: [String: String] = [
        "SINGLE": "单选题", "MULTIPLE": "多选题", "JUDGE": "判断题", "FILL": "填空题",
        "ESSAY": "问答题", "TRANSLATION": "翻译题", "ORDER": "排序题", "MATCH": "匹配题",
        "ASSOCIATE": "关联题", "GAP_MATCH": "拖拽填空题", "INLINE_CHOICE": "文内选择题",
        "HOT_TEXT": "文中选词", "HOT_SPOT": "图片热区题", "GRAPHIC_ORDER": "图片排序题",
        "GRAPHIC_ASSOCIATE": "图片关联题", "GRAPHIC_GAP_MATCH": "图片拖拽填空题",
        "SELECT_POINT": "图片选点题", "POSITION_OBJECT": "对象定位题", "SLIDER": "滑块数值题",
        "UPLOAD": "文件上传题", "DRAWING": "绘图题", "MEDIA": "音视频题",
        "CUSTOM": "自定义交互题", "PCI": "可移植自定义题"
    ]

    static let kindTexts: [String: String] = [
        "CLOZE": "完形填空", "READING": "阅读理解", "SEVEN_OUT_OF_FIVE": "七选五",
        "WORD_BANK": "选词填空", "GRAMMAR_FILL": "语法填空", "PROOFREAD": "短文改错",
        "INFO_MATCH": "信息匹配", "LISTENING": "听力套题", "CHART": "图表/数据题",
        "MATERIAL_ANALYSIS": "材料分析", "CASE_ANALYSIS": "案例分析", "EXPERIMENT": "实验探究",
        "CALCULATION": "计算/综合计算", "TASK_READING": "任务型阅读",
        "PROJECT": "项目式/情境综合", "MULTI_BLANK": "多空填空", "MATCH_GROUP": "连线/匹配题组",
        "CUSTOM_GROUP": "自定义题组"
    ]

    static let inlineKinds: Set<String> = ["CLOZE", "SEVEN_OUT_OF_FIVE", "WORD_BANK", "GRAMMAR_FILL", "MULTI_BLANK"]
    static let basicTypes: Set<String> = ["SINGLE", "MULTIPLE", "JUDGE", "FILL", "ESSAY", "TRANSLATION"]

    static func typeText(_ code: String?) -> String {
        let value = (code ?? "").uppercased()
        return typeTexts[value] ?? (code?.isEmpty == false ? code! : "题目")
    }

    static func kindText(_ kind: String?) -> String {
        let value = (kind ?? "").uppercased()
        return kindTexts[value] ?? (kind ?? "")
    }

    static func isChoice(_ code: String?) -> Bool {
        ["SINGLE", "MULTIPLE", "JUDGE"].contains((code ?? "").uppercased())
    }

    static func isEssay(_ code: String?) -> Bool {
        ["ESSAY", "TRANSLATION"].contains((code ?? "").uppercased())
    }

    static func isAdvanced(_ code: String?) -> Bool {
        guard let code = code, !code.isEmpty else { return false }
        return !basicTypes.contains(code.uppercased())
    }

    static func resolvedType(_ question: Question) -> String {
        if let interactionType = question.interactionType, !interactionType.isEmpty { return interactionType }
        if let type = question.type, !type.isEmpty { return type }
        return question.typeCode ?? ""
    }

    private static func toItems(_ list: [JSONValue]?) -> [InteractionItem] {
        (list ?? []).compactMap { item in
            guard let key = item["key"]?.stringValue, !key.isEmpty else { return nil }
            return InteractionItem(key: key, content: item["content"]?.stringValue ?? "")
        }
    }

    static func interactionItems(_ question: Question) -> [InteractionItem] {
        let interaction = question.interaction
        if let sets = interaction?["sets"]?.arrayValue, sets.count >= 2 {
            return toItems(sets[0]["choices"]?.arrayValue) + toItems(sets[1]["choices"]?.arrayValue)
        }
        return toItems(interaction?["items"]?.arrayValue)
            + toItems(interaction?["choices"]?.arrayValue)
            + toItems(interaction?["gaps"]?.arrayValue)
            + toItems(interaction?["gapChoices"]?.arrayValue)
            + toItems(interaction?["inlineChoices"]?.arrayValue)
            + toItems(interaction?["hotspots"]?.arrayValue)
            + toItems(interaction?["hottexts"]?.arrayValue)
    }

    static func contentOf(_ question: Question, key: String) -> String {
        interactionItems(question).first { $0.key == key }?.content ?? ""
    }

    static func labelOf(_ question: Question, key: String) -> String {
        let content = contentOf(question, key: key)
        return content.isEmpty ? key : content
    }

    static func formatInteractionAnswer(_ question: Question, raw: String?) -> String {
        guard let raw = raw, !raw.isEmpty else { return "" }
        guard let parsed = JSONValue.parse(raw) else { return raw }
        func content(_ value: JSONValue) -> String {
            let key = value.stringValue ?? ""
            let found = contentOf(question, key: key)
            return found.isEmpty ? key : found
        }
        switch parsed {
        case .array(let items):
            return items.map { item -> String in
                if case .array(let pair) = item {
                    return pair.map(content).joined(separator: " → ")
                }
                if case .object(let object) = item {
                    let left = object["left"] ?? object["source"] ?? object["from"] ?? object["l"]
                    let right = object["right"] ?? object["target"] ?? object["to"] ?? object["r"]
                    return [left, right].compactMap { $0 }.map(content).joined(separator: " → ")
                }
                return content(item)
            }.joined(separator: "；")
        case .object(let object):
            return object.map { key, value in
                let left = contentOf(question, key: key)
                return "\(left.isEmpty ? key : left) → \(content(value))"
            }.joined(separator: "；")
        default:
            return content(parsed)
        }
    }

    static func parseStringArray(_ raw: String?) -> [String] {
        guard let value = JSONValue.parse(raw) else { return [] }
        if case .array(let items) = value { return items.map { $0.stringValue ?? "" }.filter { !$0.isEmpty } }
        if let single = value.stringValue, !single.isEmpty, single != "null" { return [single] }
        return []
    }

    static func encode(_ value: Any) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]),
           let text = String(data: data, encoding: .utf8) {
            return text
        }
        return "null"
    }

    static func encodeStrings(_ values: [String]) -> String { encode(values) }

    static func isMeaningful(_ json: String?, text: String) -> Bool {
        let trimmed = (json ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let ignored: Set<String> = ["", "null", "[]", "{}", "true", "false"]
        if !ignored.contains(trimmed) { return true }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func presetKeys(_ question: Question) -> [String] {
        let list = interactionItems(question)
        if !list.isEmpty { return list.map { $0.key } }
        return (question.options ?? []).compactMap { $0.key }
    }

    static func leftItems(_ question: Question) -> [InteractionItem] {
        if let sets = question.interaction?["sets"]?.arrayValue, sets.count >= 2 {
            return toItems(sets[0]["choices"]?.arrayValue)
        }
        let items = interactionItems(question)
        return Array(items.prefix((items.count + 1) / 2))
    }

    static func rightItems(_ question: Question) -> [InteractionItem] {
        if let sets = question.interaction?["sets"]?.arrayValue, sets.count >= 2 {
            return toItems(sets[1]["choices"]?.arrayValue)
        }
        let items = interactionItems(question)
        return Array(items.suffix(items.count / 2))
    }

    static func gapItems(_ question: Question, type: String) -> [InteractionItem] {
        if type == "INLINE_CHOICE" { return [InteractionItem(key: "RESPONSE", content: "请选择")] }
        return toItems(question.interaction?["gaps"]?.arrayValue)
    }

    static func gapChoices(_ question: Question) -> [InteractionItem] {
        let interaction = question.interaction
        let list = interaction?["gapChoices"]?.arrayValue
            ?? interaction?["inlineChoices"]?.arrayValue
            ?? interaction?["choices"]?.arrayValue
        return toItems(list)
    }

    static func hotspotItems(_ question: Question) -> [InteractionItem] {
        let interaction = question.interaction
        let list = interaction?["hotspots"]?.arrayValue
            ?? interaction?["hottexts"]?.arrayValue
            ?? interaction?["choices"]?.arrayValue
        let items = toItems(list)
        return items.isEmpty ? interactionItems(question) : items
    }
}

struct Hotspot {
    let key: String
    let shape: String
    let nums: [Double]
    let content: String

    static func list(_ question: Question) -> [Hotspot] {
        guard let raw = question.interaction?["hotspots"]?.arrayValue else { return [] }
        return raw.compactMap { item in
            guard let key = item["key"]?.stringValue, !key.isEmpty else { return nil }
            let shape = (item["shape"]?.stringValue ?? "rect").lowercased()
            let coords = (item["coords"]?.stringValue ?? "")
                .split(whereSeparator: { $0 == " " || $0 == "," })
                .compactMap { Double(String($0)) }
            return Hotspot(key: key, shape: shape == "default" ? "rect" : shape, nums: coords, content: item["content"]?.stringValue ?? "")
        }
    }

    func hitTest(_ point: CGPoint) -> Bool {
        switch shape {
        case "circle":
            guard nums.count >= 3 else { return false }
            let dx = point.x - nums[0]
            let dy = point.y - nums[1]
            return sqrt(dx * dx + dy * dy) <= max(nums[2], 1)
        case "ellipse":
            guard nums.count >= 4 else { return false }
            let rx = max(nums[2], 1)
            let ry = max(nums[3], 1)
            let dx = (point.x - nums[0]) / rx
            let dy = (point.y - nums[1]) / ry
            return dx * dx + dy * dy <= 1
        case "poly":
            guard nums.count >= 6 else { return false }
            var inside = false
            var j = nums.count - 2
            var i = 0
            while i < nums.count - 1 {
                let xi = nums[i], yi = nums[i + 1]
                let xj = nums[j], yj = nums[j + 1]
                if ((yi > point.y) != (yj > point.y))
                    && (point.x < (xj - xi) * (point.y - yi) / ((yj - yi) == 0 ? 0.0001 : (yj - yi)) + xi) {
                    inside.toggle()
                }
                j = i
                i += 2
            }
            return inside
        default:
            guard nums.count >= 4 else { return false }
            let minX = min(nums[0], nums[2])
            let maxX = max(nums[0], nums[2])
            let minY = min(nums[1], nums[3])
            let maxY = max(nums[1], nums[3])
            return point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
        }
    }
}

enum InteractionType {
    static let graphic: Set<String> = ["HOT_SPOT", "GRAPHIC_ORDER", "GRAPHIC_ASSOCIATE", "GRAPHIC_GAP_MATCH", "SELECT_POINT", "POSITION_OBJECT"]
    static let tokenHotspot: Set<String> = ["HOT_TEXT", "HOT_SPOT", "GRAPHIC_ORDER", "GRAPHIC_ASSOCIATE", "GRAPHIC_GAP_MATCH"]
}

extension WrongQuestion {
    var asQuestion: Question {
        Question(
            paperQuestionId: id,
            questionId: questionId,
            type: typeCode ?? questionType,
            typeCode: typeCode ?? questionType,
            stem: stem,
            score: nil,
            sortNo: nil,
            options: options?.map { ExamOption(key: $0.key, text: $0.text, content: $0.content) },
            blanks: nil,
            interactionType: interactionType,
            interaction: interaction,
            group: group
        )
    }

    var interactionItems: [InteractionItem] { QuestionKit.interactionItems(asQuestion) }
    var resolvedDisplayAnswer: String {
        if let displayAnswer = displayAnswer, !displayAnswer.isEmpty { return displayAnswer }
        let formatted = QuestionKit.formatInteractionAnswer(asQuestion, raw: expectedText)
        if !formatted.isEmpty { return formatted }
        return answerText ?? expectedText ?? "-"
    }
}
