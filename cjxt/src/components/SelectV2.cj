package cjxt.components

import cjxt.*
import std.collection.{HashMap, ArrayList}

// ============ SelectV2 虚拟下拉选择器（对照 Element Plus select-v2） ============
//
// 数据驱动 + island 虚拟滚动：服务端只下发过滤后的可见选项，
// 下拉列表的滚动/窗口/点击在 wasm 内本地完成；选中经 action 回写服务端 Signal。
// 使用前应用需调用 `App.UseComponent().UseIslands()`。

public class SelectV2Option {
    public let value: String
    public let label: String
    public let disabled: Bool

    public init(value: String, label: String, disabled!: Bool = false) {
        this.value = value
        this.label = label
        this.disabled = disabled
    }
}

public class SelectV2 <: Component {
    var _options: ArrayList<SelectV2Option>
    var _signal: Option<Signal<String>> = None
    var _multiSignal: Option<Signal<ArrayList<String>>> = None
    var _open: Signal<Bool>
    var _filterText: Signal<String>
    var _placeholder: String = ""
    var _disabled: Bool = false
    var _multiple: Bool = false
    var _clearable: Bool = false
    var _filterable: Bool = false
    var _height: Int64 = 274
    var _itemHeight: Int64 = 34
    var _onChange: Option<ActionHandler> = None

    public init(options: ArrayList<SelectV2Option>) {
        this._options = options
        this._open = Signal<Bool>(false)
        this._filterText = Signal<String>("")
    }

    public func bind(signal: Signal<String>): SelectV2 { this._signal = Some(signal); this }
    /// 展开态外置：组件每次 render 都会重建，不绑的话展开态会跟着实例重置。
    public func bindOpen(signal: Signal<Bool>): SelectV2 { this._open = signal; this }
    public func bindMulti(signal: Signal<ArrayList<String>>): SelectV2 { this._multiSignal = Some(signal); this }
    /// 过滤文本外置（filterable 时建议绑定，避免重建实例后输入丢失）。
    public func bindFilter(signal: Signal<String>): SelectV2 { this._filterText = signal; this }
    public func placeholder(v: String): SelectV2 { this._placeholder = v; this }
    public func disabled(): SelectV2 { this._disabled = true; this }
    public func multiple(): SelectV2 { this._multiple = true; this }
    public func clearable(): SelectV2 { this._clearable = true; this }
    public func filterable(): SelectV2 { this._filterable = true; this }
    public func height(v: Int64): SelectV2 { this._height = v; this }
    public func itemHeight(v: Int64): SelectV2 { this._itemHeight = v; this }
    public func onChange(h: ActionHandler): SelectV2 { this._onChange = Some(h); this }

    public func render(): IComponent {
        let isOpen = this._open.get() && !this._disabled
        var rootCls = "el-select el-select-v2"
        if (this._disabled) { rootCls = "${rootCls} is-disabled" }
        let rootAttrs = HashMap<String, String>([("class", rootCls), ("style", "position:relative"), ("data-select", "1")])
        let closeBid = nextBid()
        rootAttrs["data-select-close"] = closeBid

        let children = ArrayList<IComponent>()
        children.add(this.buildWrapper(isOpen))
        if (isOpen) { children.add(this.buildDropdown()) }

        let hmap = HashMap<String, ActionHandler>()
        hmap[closeBid] = { ctx =>
            this._open.set(false)
            this._filterText.set("")
            PatchResult.ReRender
        }
        VNode("div", children.toArray(), attrs: Some(rootAttrs), handlers: Some(hmap))
    }

    func buildWrapper(isOpen: Bool): IComponent {
        var wrapperCls = "el-select__wrapper"
        if (isOpen) { wrapperCls = "${wrapperCls} is-focused" }
        if (this._filterable) { wrapperCls = "${wrapperCls} is-filterable" }
        if (this._disabled) { wrapperCls = "${wrapperCls} is-disabled" }

        let selectionChildren = ArrayList<IComponent>()
        if (this._multiple) {
            let selected = this.selectedValues()
            for (v in selected) {
                let label = this.findLabel(v)
                let tagText = VNode("span", [text(label)], attrs: Some(HashMap<String, String>([("class", "el-select__tags-text")])))
                let closeBtn = this.buildTagClose(v)
                let tag = VNode("span", [tagText, closeBtn], attrs: Some(HashMap<String, String>([("class", "el-tag el-tag--info")])))
                selectionChildren.add(VNode("div", [tag], attrs: Some(HashMap<String, String>([("class", "el-select__selected-item")]))))
            }
            if (selected.size == 0) {
                selectionChildren.add(VNode("span", [text(this._placeholder)], attrs: Some(HashMap<String, String>([("class", "el-select__placeholder is-transparent")]))))
            }
            if (this._filterable) { selectionChildren.add(this.buildFilterInput()) }
        } else if (this._filterable) {
            selectionChildren.add(this.buildFilterInput())
        } else {
            let currentValue = this.singleValue()
            let label = this.findLabel(currentValue)
            let displayValue = if (label != "") { label } else { this._placeholder }
            let placeholderCls = if (label == "") { "el-select__selected-item el-select__placeholder is-transparent" } else { "el-select__selected-item" }
            selectionChildren.add(VNode("span", [text(displayValue)], attrs: Some(HashMap<String, String>([("class", placeholderCls), ("title", displayValue)]))))
        }

        let selection = VNode("div", selectionChildren.toArray(), attrs: Some(HashMap<String, String>([("class", "el-select__selection")])))
        let suffixChildren = ArrayList<IComponent>()
        suffixChildren.add(this.buildSuffixIcon(isOpen))
        let suffix = VNode("div", suffixChildren.toArray(), attrs: Some(HashMap<String, String>([("class", "el-select__suffix")])))
        let wrapper = VNode("div", [selection, suffix], attrs: Some(HashMap<String, String>([("class", wrapperCls)])))
        if (!this._disabled) {
            return wrapper.onClick({ ctx =>
                if (this._filterable) {
                    if (!this._open.get()) { this._open.set(true) }
                } else {
                    let next = !this._open.get()
                    this._open.set(next)
                    if (!next) { this._filterText.set("") }
                }
                PatchResult.ReRender
            })
        }
        wrapper
    }

    func buildFilterInput(): IComponent {
        let pa = HashMap<String, String>()
        pa["class"] = "el-select__input"
        pa["type"] = "text"
        pa["role"] = "combobox"
        pa["aria-expanded"] = if (this._open.get()) { "true" } else { "false" }
        pa["aria-autocomplete"] = "none"
        pa["aria-haspopup"] = "listbox"
        pa["spellcheck"] = "false"
        pa["autocomplete"] = "off"
        let ph = if (this._multiple) { this._placeholder } else {
            let label = this.findLabel(this.singleValue())
            if (label != "") { label } else { this._placeholder }
        }
        pa["placeholder"] = ph
        pa["value"] = this._filterText.get()
        let bid = nextBid()
        pa["data-bind-id"] = bid
        let hmap = HashMap<String, ActionHandler>()
        hmap[bid] = { ctx =>
            let raw = match (ctx.params.get("value")) { case Some(x) => x case None => "" }
            this._filterText.set(raw)
            PatchResult.ReRender
        }
        let keyHandler: ActionHandler = { ctx =>
            if (this.handleFilterKey(ctx)) { PatchResult.ReRender } else { PatchResult.Patch([]) }
        }
        let input = VNode("input", [], attrs: Some(pa), handlers: Some(hmap)).onKeydown(keyHandler)
        let calculator = VNode("span", [], attrs: Some(HashMap<String, String>([("class", "el-select__input-calculator"), ("aria-hidden", "true")])))
        VNode("div", [input, calculator], attrs: Some(HashMap<String, String>([("class", "el-select__selected-item el-select__input-wrapper")])))
    }

    func handleFilterKey(ctx: ActionContext): Bool {
        match (ctx.keyEvent) {
            case None => false
            case Some(ev) =>
                if (ev.isEscape()) {
                    this._open.set(false)
                    this._filterText.set("")
                    return true
                }
                if (ev.key == "ArrowDown") {
                    this._open.set(true)
                    return true
                }
                if (ev.isEnter()) {
                    if (!this._open.get()) {
                        this._open.set(true)
                        return true
                    }
                    for (o in this.visibleOptions()) {
                        if (!o.disabled) {
                            this.selectValue(o.value, ctx)
                            return true
                        }
                    }
                }
                false
        }
    }

    func buildSuffixIcon(isOpen: Bool): IComponent {
        if (this._clearable && this.hasValue()) {
            let clearIcon = Icon("circle-close").render()
            let clearEl = VNode("span", [clearIcon], attrs: Some(HashMap<String, String>([("class", "el-select__caret el-select__icon el-select__clear")])))
            return clearEl.onClick({ ctx =>
                match (this._signal) { case Some(sig) => sig.set(""); case None => () }
                match (this._multiSignal) { case Some(sig) => sig.set(ArrayList<String>()); case None => () }
                this._filterText.set("")
                PatchResult.ReRender
            })
        } else {
            var caretCls = "el-select__caret el-select__icon"
            if (isOpen && !this._multiple) { caretCls = "${caretCls} is-reverse" }
            let arrowIcon = Icon("arrow-down").size("14px").render()
            VNode("span", [arrowIcon], attrs: Some(HashMap<String, String>([("class", caretCls)])))
        }
    }

    func buildTagClose(value: String): IComponent {
        let closeBtn = VNode("button", [Icon("close").render()], attrs: Some(HashMap<String, String>([("class", "el-tag__close"), ("type", "button"), ("aria-label", "close")])))
        let v = value
        return closeBtn.onClick({ ctx =>
            this.toggleMultiOption(v)
            PatchResult.ReRender
        })
    }

    func buildDropdown(): IComponent {
        var popperCls = "el-select__popper el-select-dropdown el-popper"
        if (this._multiple) { popperCls = "${popperCls} is-multiple" }
        let visible = this.visibleOptions()
        if (visible.size == 0) {
            let emptyText = if (this._filterText.get() != "") { "无匹配数据" } else { "无数据" }
            let empty = VNode("div", [text(emptyText)], attrs: Some(HashMap<String, String>([("class", "el-select-dropdown__empty")])))
            return VNode("div", [empty], attrs: Some(HashMap<String, String>([("class", popperCls), ("style", "position:absolute;top:100%;left:0;right:0;z-index:100")])))
        }
        let selected = this.selectedValues()
        let rows = ArrayList<VirtualRow>()
        for (o in visible) {
            rows.add(VirtualRow(o.value, o.label,
                disabled: this._disabled || o.disabled,
                selected: isSelected(selected, o.value),
                indentPx: 10))
        }
        let rowSignal = Signal<ArrayList<VirtualRow>>(rows)
        let list = VirtualListIsland(rowSignal)
            .itemHeight(this._itemHeight)
            .height(this._height)
            .buffer(3)
            .onSelect({ ctx =>
                let key = match (ctx.params.get("key")) { case Some(v) => v case None => "" }
                if (key != "") { this.selectValue(key, ctx) }
                PatchResult.ReRender
            })
        let wrap = VNode("div", [list], attrs: Some(HashMap<String, String>([("class", "el-select-dropdown__wrap")])))
        VNode("div", [wrap], attrs: Some(HashMap<String, String>([("class", popperCls), ("style", "position:absolute;top:100%;left:0;right:0;z-index:100")])))
    }

    func selectValue(value: String, ctx: ActionContext): Unit {
        if (this._multiple) {
            this.toggleMultiOption(value)
        } else {
            match (this._signal) { case Some(s) => s.set(value); case None => () }
            this._open.set(false)
            let r = match (this._onChange) {
                case Some(fn) => fn(ctx)
                case None => ()
            }
            let _ = r
        }
        this._filterText.set("")
    }

    func toggleMultiOption(value: String): Unit {
        match (this._multiSignal) {
            case Some(ms) =>
                let list = ms.get()
                if (isSelected(list, value)) {
                    let idx = findIndex(list, value)
                    if (idx >= 0) { list.remove(idx..idx + 1) }
                } else {
                    list.add(value)
                }
                ms.set(list)
            case None => ()
        }
    }

    func singleValue(): String {
        match (this._signal) {
            case Some(s) => s.get()
            case None => ""
        }
    }

    func selectedValues(): ArrayList<String> {
        if (this._multiple) {
            match (this._multiSignal) {
                case Some(s) => s.get()
                case None => ArrayList<String>()
            }
        } else {
            let out = ArrayList<String>()
            let v = this.singleValue()
            if (v != "") { out.add(v) }
            out
        }
    }

    func hasValue(): Bool {
        this.selectedValues().size > 0
    }

    func findLabel(value: String): String {
        for (o in this._options) {
            if (o.value == value) { return o.label }
        }
        ""
    }

    func visibleOptions(): ArrayList<SelectV2Option> {
        let filterStr = if (this._filterable) { this._filterText.get().toAsciiLower() } else { "" }
        let out = ArrayList<SelectV2Option>()
        for (o in this._options) {
            if (filterStr == "" || o.label.toAsciiLower().contains(filterStr)) {
                out.add(o)
            }
        }
        out
    }
}
