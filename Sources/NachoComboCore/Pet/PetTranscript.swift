import Foundation

/// What the chat bubble shows, as a list of items in order: the same pieces as the web mockup's `scenes.js`
/// (`mine`, `nacho`, `line`, `file`, `card`, `note`, `divider`, older button, first screen). The app draws each item
/// with one view (PetChatViews.swift); the rules about what shows where live here so Linux tests cover them.
public enum PetChatItem: Equatable {
    case older(loading: Bool)
    /// First screen: a centred question and a few example requests (tap = put it in the input field).
    case hello(title: String, examples: [String])
    case mine(text: String, attachments: [String], past: Bool)
    /// Group rooms: who spoke, right above the bubble that follows.
    case sender(String)
    /// The next bubble is a text message of mine the user may erase (`seq`, right-click menu). Draws nothing.
    case redactable(seq: Int)
    case nacho(text: String, past: Bool, streaming: Bool)
    case line(PetChatLine)
    case files([PetFileChip], mine: Bool)
    case card(PetCardItem)
    case note(String)
    case divider(String)
    /// Selection bar: the chip under a sent request ("Safari · 고른 글 129자 · 맥락 4개").
    case requestChip(String)
    /// Selection bar: 복사 · 다시 · 보낸 내용 보기 under the answer to a request.
    case answerActions(turnID: String, showingSent: Bool)
    /// Selection bar: what that request sent (read only), after 보낸 내용 보기.
    case sentContext([PetSelectionRow])
    /// Selection bar: the preview card before anything is sent.
    case selectionPreview(PetSelectionPreview)
    /// Selection bar: the first-use card (켜기 / 나중에).
    case selectionIntro
}

/// What the selection bar adds to the chat: its preview card, the first-use card, opened "보낸 내용 보기" lists.
public struct PetSelectionChatState: Equatable {
    public var preview: PetSelectionPreview?
    public var intro = false
    public var expanded: Set<String> = []
    public init(preview: PetSelectionPreview? = nil, intro: Bool = false, expanded: Set<String> = []) {
        self.preview = preview; self.intro = intro; self.expanded = expanded
    }
}

public struct PetChatLine: Equatable {
    public enum Kind: Equatable { case tool, progress, memory, notice, danger, usage, notification }
    public var kind: Kind
    /// SF Symbol name (the web mockup's stand-in icon names map 1:1, see the PR's port table).
    public var symbol: String?
    public var parts: [PetTextPart]
    public var alignTrailing = false

    public init(kind: Kind, symbol: String?, parts: [PetTextPart], alignTrailing: Bool = false) {
        self.kind = kind; self.symbol = symbol; self.parts = parts; self.alignTrailing = alignTrailing
    }

    public var plainText: String { parts.map { $0.text }.joined() }
}

public struct PetTextPart: Equatable {
    public enum Style: Equatable { case plain, secondary, ok, failed }
    public var text: String
    public var link: URL?
    public var tooltip: String?
    public var style: Style = .plain

    public init(_ text: String, link: URL? = nil, tooltip: String? = nil, style: Style = .plain) {
        self.text = text; self.link = link; self.tooltip = tooltip; self.style = style
    }
}

public struct PetFileChip: Equatable {
    public var name: String
    public var isImage: Bool
    public var url: URL?
    public var byNacho: Bool
    public var deleted: Bool
}

public struct PetCardItem: Equatable {
    public struct Option: Equatable {
        public var label: String
        /// The click (nil = not clickable: answered, sending, or a card for the phone).
        public var link: URL?
        /// The stored answer chose it.
        public var chosen: Bool
        /// 1…N (0 = unnumbered).
        public var number: Int = 0
        public var detail: String? = nil
        public var role: PetCardRow.Role = .option
        /// Ticked (several choices) or picked with a number key (Enter sends it).
        public var marked = false
        /// A check row of a multiple choice.
        public var tickable = false
    }
    public var id: String
    public var symbol: String
    public var title: String
    public var detail: String?
    public var options: [Option]
    /// A note under the options only where it adds something the question does not say ("휴대폰에서 승인해 주세요",
    /// "골랐어요", "보내는 중…"); never "골라 주세요" under a choice.
    public var status: String?
    public var statusWaits: Bool
    public var style: PetCardStyle = .elsewhere
    /// Approval: what, the result, whether it can be undone (one line each).
    public var summary: [String] = []
    /// Several choices: the 확정 button (nil link until something is ticked).
    public var confirm: Option? = nil
    /// The number keys and the expiry time (KST) while it waits.
    public var hint: String? = nil
    /// 다시 시도 after a failed answer.
    public var retry: URL? = nil
}

public enum PetLinks {
    /// Links in the transcript: `nachopet://<action>?…` (older, forget, undo, memfb, card, task).
    public static func url(_ action: String, _ items: [String: String] = [:]) -> URL {
        var c = URLComponents()
        c.scheme = "nachopet"
        c.host = action
        if !items.isEmpty { c.queryItems = items.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
        return c.url!
    }
}

/// Korean text rules shared by the app and the mockup.
public enum PetText {
    /// Tool names as the user reads them; the raw name stays in the tooltip.
    public static func toolName(_ raw: String) -> String {
        switch raw {
        case "search_web": return "웹 검색"
        case "read_page": return "페이지 읽기"
        case "browse_web": return "웹 둘러보기"
        case "remember": return "기억 떠올리기"
        case "read_files": return "자료 읽기"
        case "write_files", "write_file": return "파일 만들기"
        case "run_command": return "명령 실행"
        case "look_camera": return "사진 보기"
        case "delegate": return "다른 나초에게 맡기기"
        case "guide": return "안내 준비"
        case "stop": return "멈추기"
        case PetCommands.arrangeWindow: return "창 배치"
        case PetCommands.setGadget: return "가젯 켜기·끄기"
        case PetCommands.listGadgets: return "가젯 목록 보기"
        // Desktop actions (B lane, PetCommands.swift @ feat/pet-desktop-actions 1eef601): the wire names, as literals so
        // this file does not wait for that branch.
        case "combo_list_apps": return "앱 목록 보기"
        case "combo_open_app": return "앱 열기"
        case "combo_focus_app": return "앱 전환"
        case "combo_hide_app": return "앱 숨기기"
        case "combo_quit_app": return "앱 종료"
        case "combo_list_windows": return "창 목록 보기"
        case "combo_layout_windows": return "여러 창 배치"
        case "combo_set_system": return "소리·밝기·방해금지"
        case "combo_set_dim_strength": return "디밍 강도"
        case "combo_clear_shelf": return "선반 비우기"
        case "combo_workspace_save": return "작업 공간 저장"
        case "combo_workspace_apply": return "작업 공간 적용"
        case "combo_workspace_list": return "작업 공간 목록"
        default: return "도구"
        }
    }

    /// Under a pending file's name: what it is and what Nacho can do with it ("그림 · 보여요").
    public static func pendingNote(_ f: PetOutgoingFile) -> String {
        let kind = f.mime.hasPrefix("image/") ? "그림" : (f.mime.hasPrefix("text/") ? "글" : (f.mime == "application/pdf" ? "PDF" : "파일"))
        switch f.readability {
        case .seen: return "\(kind) · 보여요"
        case .read: return "\(kind) · 읽어요"
        case .storedOnly: return "\(kind) · 전달만 돼요"
        }
    }

    /// 39000 → "39,000" (always comma groups, whatever the Mac's region).
    public static func number(_ n: Int) -> String {
        let digits = String(n.magnitude)
        var out = ""
        for (i, ch) in digits.enumerated() {
            if i > 0, (digits.count - i) % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return (n < 0 ? "-" : "") + out
    }

    /// 39000 원 → "39,000원"; other currencies keep their code: "12,000 USD".
    public static func amount(_ n: Int, currency: String?) -> String {
        guard let c = currency, !c.isEmpty, c.uppercased() != "KRW", c != "원" else { return number(n) + "원" }
        return number(n) + " " + c
    }
}

public enum PetTranscript {
    public static let queuedNote = "답이 끝나면 보낼게요"
    public static let examples = ["창 왼쪽으로 붙여 줘", "킵 어웨이크 켜 줘", "이 캡처 뭐야?"]

    /// The header's one status line: connection, activity or the task's state. Task and card states show here only,
    /// never again as a line in the transcript.
    public static func headerStatus(_ st: PetSessionState, selection: PetSelectionChatState = PetSelectionChatState()) -> (text: String, dot: HeaderDot) {
        switch st.auth {
        case .signedOut: return ("로그인 전", .off)
        case .signingIn: return ("로그인 중", .busy)
        case let .failed(m): return (m, .warn)
        case .signedIn: break
        }
        switch st.chat.phase {
        case .connecting: return ("연결 중", .busy)
        case .reconnecting(let n): return ("다시 연결 중 (\(n))", .busy)
        case .authFailed: return ("다시 로그인해 주세요", .warn)
        case .disconnected: return ("쉬는 중", .off)
        case .connected: break
        }
        if st.chat.isBusy, let last = st.chat.turns.last, let sel = st.selectionTurns[last.clientMsgID],
           [.idle, .typing, .thinking].contains(st.chat.activity) {
            return (sel.action.progressText, .busy)
        }
        if selection.preview != nil, !st.chat.isBusy { return ("보낼 내용을 확인해 주세요", .wait) }
        if st.chat.isBusy {
            return (ActivityText.label(st.chat.activity == .idle ? .typing : st.chat.activity, tool: st.chat.activeTool), .busy)
        }
        if let t = st.chat.task {
            let waits = t.state == "waiting" || t.needsStartConfirm
            if t.isOpen || st.chat.turns.last?.taskID == t.id { return ("\(t.title) · \(t.statusText)", waits ? .wait : (t.isOpen ? .busy : .ok)) }
        }
        if st.config?.serviceNotice != nil { return ("연결됨", .wait) }
        return ("연결됨", .ok)
    }

    /// The header's whole line as shown (status and credits). Also the tooltip, so a truncated line can be read in full.
    public static func headerLine(_ st: PetSessionState, selection: PetSelectionChatState = PetSelectionChatState()) -> String {
        headerStatus(st, selection: selection).text + (headerCredits(st, selection: selection).map { " · \($0)" } ?? "")
    }

    public enum HeaderDot: Equatable { case ok, busy, wait, warn, off }

    /// "크레딧 180" next to the status; hidden while a task's status takes the space.
    public static func headerCredits(_ st: PetSessionState, selection: PetSelectionChatState = PetSelectionChatState()) -> String? {
        guard st.auth == .signedIn, let u = st.chat.usage, selection.preview == nil else { return nil }
        if let t = st.chat.task, t.isOpen || st.chat.turns.last?.taskID == t.id { return nil }
        return "크레딧 \(PetText.number(u.remaining))"
    }

    /// - Parameter undoSecondsLeft: seconds left to undo a forget this session asked for (nil = no longer possible).
    /// - Parameter cards: what the app keeps per card while the user answers it (ticks, number-key mark, sending, failure).
    public static func items(_ st: PetSessionState, undoSecondsLeft: (String) -> Int?,
                             selection: PetSelectionChatState = PetSelectionChatState(),
                             cards local: [String: PetCardLocal] = [:], now: Date = Date(), redactable: Bool = false) -> [PetChatItem] {
        let card: (PetCard) -> PetCardItem = { c in PetTranscript.card(c, local: local[c.id] ?? PetCardLocal(), now: now) }
        var out: [PetChatItem] = []
        let chat = st.chat
        if st.loadingHistory { out.append(.older(loading: true)) } else if chat.hasMoreHistory { out.append(.older(loading: false)) }

        // Plan cards (tasks held until the user starts them) show under the turn that asked, else where their note is.
        let turnTaskIDs = Set(chat.turns.compactMap { $0.taskID })
        var planShown: Set<String> = []

        // The room record: earlier talk, other devices, finished tasks.
        for m in chat.history {
            if let c = m.card { out.append(.card(card(chat.cards.first { $0.id == c.id } ?? c))); continue }
            if m.noteKind == "plan", let t = m.taskID {
                if turnTaskIDs.contains(t) { continue }
                if let p = planCard(taskID: t, chat: chat) { out.append(.card(p)); planShown.insert(t); continue }
            }
            if m.contentType == "system_note" { out.append(.note(m.text)); continue }
            let mine = chat.isMine(m)
            if !m.text.isEmpty {
                if !mine, chat.isGroupRoom { out.append(.sender(senderLabel(m, chat))) }
                if mine, redactable, let seq = m.seq, m.contentType == "text", m.text != ChatState.redactedText { out.append(.redactable(seq: seq)) }
                out.append(mine ? .mine(text: m.text, attachments: [], past: true) : .nacho(text: m.text, past: true, streaming: false))
            }
            if !m.files.isEmpty { out.append(.files(m.files.map(chip), mine: mine)) }
        }
        if !chat.history.isEmpty, !chat.turns.isEmpty { out.append(.divider("이번 대화")) }
        if chat.turns.isEmpty, chat.history.isEmpty, selection.preview == nil, !selection.intro { out.append(.hello(title: "무엇을 도와드릴까요?", examples: examples)) }

        let turnIDs = Set(chat.turns.map { $0.clientMsgID })
        for turn in chat.turns {
            let request = st.selectionTurns[turn.clientMsgID]
            // A selection request shows its chip instead of the context file's name.
            if redactable, let seq = turn.userSeq, !turn.userText.isEmpty, turn.userText != ChatState.redactedText { out.append(.redactable(seq: seq)) }
            out.append(.mine(text: turn.userText, attachments: request == nil ? turn.attachmentNames : [], past: false))
            if let r = request { out.append(.requestChip(r.chip)) }
            // What Nacho is doing on the way: tools and "still working on it" lines.
            if !turn.tools.isEmpty {
                var parts: [PetTextPart] = []
                for (i, t) in turn.tools.enumerated() {
                    if i > 0 { parts.append(PetTextPart(" · ", style: .secondary)) }
                    parts.append(PetTextPart(PetText.toolName(t.name), tooltip: t.name))
                    if t.finished { parts.append(t.isError ? PetTextPart(" ✕", style: .failed) : PetTextPart(" ✓", style: .ok)) }
                    else { parts.append(PetTextPart(" …", style: .secondary)) }
                }
                out.append(.line(PetChatLine(kind: .tool, symbol: "wrench.adjustable", parts: parts)))
            }
            for p in turn.progress { out.append(.line(PetChatLine(kind: .progress, symbol: "sparkles", parts: [PetTextPart(p)]))) }
            var answer = turn.assistantText
            var failure: String?
            switch turn.status {
            case .sending: break
            case .streaming: break
            case .done:
                if answer.isEmpty, let t = turn.taskID {
                    answer = chat.tasks[t]?.needsStartConfirm == true ? "일로 맡았어요. 확인해 주시면 시작할게요."
                        : "일로 맡았어요. 진행 상황은 여기에 보여 드릴게요."
                }
            case .stopped: answer += answer.isEmpty ? "(멈췄어요)" : " (멈춤)"
            case let .failed(m): failure = m
            case .interrupted: failure = "연결이 끊겨 답이 끝나지 않았어요. 다시 연결되면 이어서 보여 드려요."
            }
            let streaming = turn.status == .streaming || turn.status == .sending
            if !answer.isEmpty || streaming {
                if chat.isGroupRoom { out.append(.sender(turn.answerSender ?? chat.agentName)) }
                out.append(.nacho(text: answer, past: false, streaming: streaming))
            }
            if let f = failure { out.append(.line(PetChatLine(kind: .danger, symbol: "exclamationmark.triangle", parts: [PetTextPart(f)]))) }
            if !turn.files.isEmpty { out.append(.files(turn.files.map(chip), mine: false)) }
            if let r = request, turn.status == .done, !answer.isEmpty {
                let open = selection.expanded.contains(turn.clientMsgID)
                out.append(.answerActions(turnID: turn.clientMsgID, showingSent: open))
                if open { out.append(.sentContext(r.rows)) }
            }
            for id in turn.cardIDs { if let c = chat.cards.first(where: { $0.id == id }) { out.append(.card(card(c))) } }
            if let t = turn.taskID, !planShown.contains(t), let p = planCard(taskID: t, chat: chat) {
                out.append(.card(p))
                planShown.insert(t)
            }
            // Memory: first what this answer used, then what it changed (one line per change, updated in place).
            if !turn.usedMemoryIDs.isEmpty, turn.status == .done {
                out.append(.line(PetChatLine(kind: .memory, symbol: "brain", parts: [
                    PetTextPart("이 답에 기억 \(turn.usedMemoryIDs.count)개를 썼어요"), PetTextPart(" · ", style: .secondary),
                    PetTextPart("기억이 틀렸어요", link: PetLinks.url("memfb", ["turn": turn.clientMsgID]))])))
            }
            for n in chat.memoryNotes where n.turnClientID == turn.clientMsgID { out.append(.line(memoryLine(n, undoSecondsLeft))) }
        }
        // Memory lines and cards that came from elsewhere (hub, another device, a task).
        for n in chat.memoryNotes where n.turnClientID.map({ !turnIDs.contains($0) }) ?? true { out.append(.line(memoryLine(n, undoSecondsLeft))) }
        let inTurns = Set(chat.turns.flatMap { $0.cardIDs })
        let inHistory = Set(chat.history.compactMap { $0.card?.id })
        for c in chat.cards where c.isPending && !inTurns.contains(c.id) && !inHistory.contains(c.id) { out.append(.card(card(c))) }
        // A task waiting to be started whose plan note is not on screen (e.g. it came from the phone): its card at the end.
        if let t = chat.task, t.needsStartConfirm, !planShown.contains(t.id), let p = planCard(taskID: t.id, chat: chat) {
            out.append(.card(p))
        }
        if let n = chat.lastNotification { out.append(.line(PetChatLine(kind: .notification, symbol: "bell", parts: [PetTextPart(n)]))) }
        if let at = st.rechargedAt, now.timeIntervalSince(at) < CreditsPurchase.rechargedNoticeSeconds,
           let u = chat.usage, !CreditsPurchase.isShort(u) {
            out.append(.line(PetChatLine(kind: .usage, symbol: "checkmark.circle", parts: [PetTextPart(CreditsPurchase.rechargedText, style: .ok)])))
        } else if let u = chat.usage, u.exhausted || u.lowBalance || u.blockReason != nil {
            var parts = [PetTextPart(u.summary)]
            if st.creditsURL != nil, CreditsPurchase.showsButton(usage: u, config: st.config) {
                parts += [PetTextPart(" · ", style: .secondary), PetTextPart(CreditsPurchase.buttonTitle, link: PetLinks.url("credits"))]
            }
            out.append(.line(PetChatLine(kind: .usage, symbol: "creditcard", parts: parts)))
        }
        if let q = st.queuedText {
            let shown = q.isEmpty ? "첨부 파일 \(st.pending.count)개" : q
            out.append(.mine(text: shown, attachments: [], past: true))
            out.append(.line(PetChatLine(kind: .notice, symbol: "clock", parts: [
                PetTextPart(queuedNote), PetTextPart(" · ", style: .secondary),
                PetTextPart("취소", link: PetLinks.url("cancelqueued", [:]))], alignTrailing: true)))
        }
        if selection.intro { out.append(.selectionIntro) }
        if let p = selection.preview { out.append(.selectionPreview(p)) }
        return out
    }

    static func senderLabel(_ m: ChatMessage, _ chat: ChatState) -> String {
        if let n = m.senderName?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty { return n }
        return m.role == "user" ? "참가자" : chat.agentName
    }

    /// The chat header while a room other than the Nacho's own is open: its name, a line under it, and the way back.
    public struct RoomHeader: Equatable {
        public var title: String
        public var subtitle: String
        public var backLabel: String
    }

    public static func roomHeader(_ chat: ChatState) -> RoomHeader? {
        guard chat.viewingOtherRoom else { return nil }
        let t = chat.roomTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let sub: String
        switch chat.roomKind ?? "" {
        case "group": sub = "그룹 대화"
        case "character_pair": sub = "나초끼리 대화"
        case "character": sub = "나초와의 대화"
        default: sub = "대화"
        }
        return RoomHeader(title: t.isEmpty ? "이름 없는 대화" : t, subtitle: sub, backLabel: "\(chat.agentName)와 대화")
    }

    /// The two questions before a message is erased for good. Step 1 asks; step 2 says what cannot be undone.
    public static func redactConfirm(step: Int) -> PetChatLine {
        if step <= 1 {
            return PetChatLine(kind: .danger, symbol: "trash", parts: [
                PetTextPart("이 메시지를 지울까요?"), PetTextPart(" · ", style: .secondary),
                PetTextPart("지우기", link: PetLinks.url("redactnext")), PetTextPart(" · ", style: .secondary),
                PetTextPart("취소", link: PetLinks.url("redactcancel"))])
        }
        return PetChatLine(kind: .danger, symbol: "trash", parts: [
            PetTextPart("정말 지울까요? 되돌릴 수 없고, 나초의 기억과 검색에서도 빠져요."), PetTextPart(" · ", style: .secondary),
            PetTextPart("정말 지우기", link: PetLinks.url("redactgo")), PetTextPart(" · ", style: .secondary),
            PetTextPart("취소", link: PetLinks.url("redactcancel"))])
    }

    /// The input field's hint: the Nacho while its own room is open, else neutral (the room may be people).
    public static func inputPlaceholder(_ chat: ChatState) -> String {
        chat.viewingOtherRoom ? "메시지 쓰기…" : "나초에게 말하기…"
    }

    static func memoryLine(_ n: PetMemoryNote, _ undoSecondsLeft: (String) -> Int?) -> PetChatLine {
        var parts = [PetTextPart(n.forgottenAt != nil ? n.textAfterForget : n.text)]
        if n.forgottenAt != nil {
            if let s = undoSecondsLeft(n.updateID), s > 0 {
                parts.append(PetTextPart(" · ", style: .secondary))
                parts.append(PetTextPart("\(s)초 안에 되돌리기", link: PetLinks.url("undo", ["u": n.updateID])))
            }
        } else if n.action != "forgotten" {
            parts.append(PetTextPart(" · ", style: .secondary))
            parts.append(PetTextPart("잊어 줘", link: PetLinks.url("forget", ["u": n.updateID])))
        }
        return PetChatLine(kind: .memory, symbol: "brain", parts: parts)
    }

    static func chip(_ f: PetFileLink) -> PetFileChip {
        let url = f.deleted ? nil : f.url.flatMap { URL(string: $0) }.flatMap { ["https", "http"].contains($0.scheme ?? "") ? $0 : nil }
        return PetFileChip(name: f.name, isImage: f.kind == "image", url: url, byNacho: f.byNacho, deleted: f.deleted)
    }

    /// Id prefix of plan cards (not server cards: number keys and card answers never go to them).
    public static let planCardPrefix = "plan-"

    /// The card for a task the server holds until the user starts it (plan note `… · 약 N~M크레딧 · 확인 후 시작해 주세요`).
    /// [시작]·[취소] only while the task is known to be planned and no press is out; afterwards the task's state.
    /// Nil when there is neither a plan note nor a planned task.
    public static func planCard(taskID: String, chat: ChatState) -> PetCardItem? {
        let note = chat.planNote(taskID: taskID)
        let task = chat.tasks[taskID] ?? (chat.task?.id == taskID ? chat.task : nil)
        let action = chat.taskActions[taskID]
        let notice = chat.taskNotices[taskID]
        guard note != nil || task?.needsStartConfirm == true || action != nil || notice != nil else { return nil }
        let parts = (note?.text ?? "").components(separatedBy: " · ")
        let title = task?.title ?? (parts.first.flatMap { $0.isEmpty ? nil : $0 } ?? "작업")
        let detail = task?.estimateText ?? parts.first { $0.contains("크레딧") }
        var options: [PetCardItem.Option] = []
        var status = notice
        var waits = false
        if let t = task, t.needsStartConfirm || action != nil {
            let live = action == nil
            options = [
                PetCardItem.Option(label: action == "start" ? "시작하는 중…" : "시작",
                                   link: live ? PetLinks.url("task", ["id": taskID, "action": "start"]) : nil, chosen: action == "start",
                                   role: .primary),
                PetCardItem.Option(label: action == "cancel" ? "취소하는 중…" : "취소",
                                   link: live ? PetLinks.url("task", ["id": taskID, "action": "cancel"]) : nil, chosen: action == "cancel",
                                   role: .quiet),
            ]
            if status == nil, live { status = "확인 후 시작해 주세요" }
            waits = true
        } else if let t = task {
            status = status ?? t.statusText
            waits = t.state == "waiting"
        }
        // Drawn like an approval (실행-style row above a quiet one); not a server card, so number keys never go to it.
        return PetCardItem(id: planCardPrefix + taskID, symbol: "play.circle", title: title, detail: detail, options: options,
                           status: status, statusWaits: waits, style: .approval)
    }

    /// One card as the chat shows it (also used by the dev CLI).
    public static func card(_ c: PetCard, local: PetCardLocal = PetCardLocal(), now: Date = Date()) -> PetCardItem {
        let style = PetCardStyle.of(c)
        let state = PetCardRules.stateLine(c, local: local, now: now)
        guard style != .elsewhere else {
            // Login, codes, payment cards, browser, connections: the phone app, as before.
            return PetCardItem(id: c.id, symbol: "iphone", title: c.title, detail: c.detail, options: [], status: state.status,
                               statusWaits: c.isPending, style: style)
        }
        let open = c.isPending && local.sending == nil
        let chosen = PetCardRules.chosenNumbers(c)
        let options = PetCardRules.rows(c).map { r in
            PetCardItem.Option(label: r.label, link: open ? PetLinks.url("cardrow", ["id": c.id, "n": String(r.number)]) : nil,
                               chosen: chosen.contains(r.number), number: r.number, detail: r.detail, role: r.role,
                               marked: c.isPending && (local.highlighted == r.number || (r.optionID.map { local.ticked.contains($0) } ?? false)),
                               tickable: style == .multiple)
        }
        var confirm: PetCardItem.Option?
        if style == .multiple, c.isPending {
            let ready = PetCardRules.confirm(c, ticked: local.ticked) != nil
            confirm = PetCardItem.Option(label: local.ticked.isEmpty ? "확정" : "확정 (\(local.ticked.count)개)",
                                         link: open && ready ? PetLinks.url("cardconfirm", ["id": c.id]) : nil, chosen: false, role: .primary)
        }
        var detail = c.detail
        var summary: [String] = style == .approval ? PetCardRules.approvalSummary(c) : []
        if style == .ruleProposal {
            // One rule: its sentence (as text) above 적용 / 아니요; several: numbered rows, then 아니요.
            let one = c.options.count == 1
            if one, let o = c.options.first { summary = [o.label] }
            let then = one ? "적용하면 이 범위는 다시 묻지 않아요." : "하나를 고르면 그 범위는 다시 묻지 않아요."
            detail = c.saidText.map { "“\($0)”라고 하셨어요. " + then } ?? then
        }
        return PetCardItem(id: c.id, symbol: style == .approval ? "checkmark.shield" : "questionmark.circle", title: c.title,
                           detail: style == .approval ? nil : detail, options: options, status: state.status,
                           statusWaits: state.waits, style: style, summary: summary,
                           confirm: confirm, hint: c.isPending ? state.hint : nil,
                           retry: state.retry ? PetLinks.url("cardretry", ["id": c.id]) : nil)
    }

    /// The newest card in the log that waits for an answer here: the number keys go to it.
    public static func activeCardID(_ items: [PetChatItem]) -> String? {
        for item in items.reversed() {
            if case let .card(c) = item, c.style != .elsewhere, !c.id.hasPrefix(planCardPrefix), c.statusWaits || c.options.contains(where: { $0.link != nil }) { return c.id }
        }
        return nil
    }
}

extension PetMemoryNote {
    /// The same line after "잊어 줘": "잊었어요: …".
    var textAfterForget: String {
        let previews = items.map { $0.preview }.filter { !$0.isEmpty }.joined(separator: ", ")
        return "잊었어요" + (previews.isEmpty ? "" : ": \(previews)")
    }
}
