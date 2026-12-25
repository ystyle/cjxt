package cjxt
import std.collection.HashMap

// cjxt_shared 的公共模型层在本包重新导出：类型用 type 别名，函数用薄包装。
// 这样 `import cjxt.*` 的既有组件/示例/测试不需要改 import；后续 2.0 可移除这些别名。
import cjxt_shared.{Signal as SharedSignal, Computed as SharedComputed, Effect as SharedEffect, ReactiveNode as SharedReactiveNode, Readable as SharedReadable, SignalTracker as SharedSignalTracker, SubEntry as SharedSubEntry, DepEntry as SharedDepEntry, DirtyNode as SharedDirtyNode, batch as sharedBatch, untracked as sharedUntracked}
import cjxt_shared.{Attributes as SharedAttributes, ActionMap as SharedActionMap, VNode as SharedVNode, TextNode as SharedTextNode, FragmentNode as SharedFragmentNode, EmptyNode as SharedEmptyNode, ClientComponentNode as SharedClientComponentNode}
import cjxt_shared.{ActionHandler as SharedActionHandler, IComponent as SharedIComponent, Component as SharedComponent, RouteContext as SharedRouteContext, LifecycleContext as SharedLifecycleContext, ErrorContext as SharedErrorContext}
import cjxt_shared.{AppState as SharedAppState, KeyEvent as SharedKeyEvent, PatchResult as SharedPatchResult, PatchEntry as SharedPatchEntry, TreePatchEntry as SharedTreePatchEntry, DummyPatchEntry as SharedDummyPatchEntry, CombinedPatchMsg as SharedCombinedPatchMsg, ActionContext as SharedActionContext, Router as SharedRouter, ConnectedMsg as SharedConnectedMsg, ErrorMsg as SharedErrorMsg, PatchEntryMsg as SharedPatchEntryMsg, PatchMsg as SharedPatchMsg, FullTreeMsg as SharedFullTreeMsg, PushMsg as SharedPushMsg, TitleMsg as SharedTitleMsg, DenyMsg as SharedDenyMsg, AuthMsg as SharedAuthMsg}
import cjxt_shared.{SessionContext as SharedSessionContext, SessionContextState as SharedSessionContextState, notifySessionContext as sharedNotifySessionContext}
import cjxt_shared.{DomCommand as SharedDomCommand, DomCommandMsg as SharedDomCommandMsg, DomApi as SharedDomApi, DomSeq as SharedDomSeq, nextDomTxId as sharedNextDomTxId, domFocus as sharedDomFocus, domScrollIntoView as sharedDomScrollIntoView, domSetProperty as sharedDomSetProperty, domGetProperty as sharedDomGetProperty}
import cjxt_shared.{RenderBridge as SharedRenderBridge}
import cjxt_shared.{parseKeyEvent as sharedParseKeyEvent}
import cjxt_shared.{doGetState as sharedDoGetState, nextHid as sharedNextHid, nextBid as sharedNextBid, div as sharedDiv, span as sharedSpan, button as sharedButton, text as sharedText, input as sharedInput, h1 as sharedH1, h2 as sharedH2, h3 as sharedH3, p as sharedP, form as sharedForm, image as sharedImage, a as sharedA, ul as sharedUl, li as sharedLi, Fragment as sharedFragment, EmptyVNode as sharedEmptyVNode, i as sharedI, cssStyle as sharedCssStyle}

public type Signal<T> = SharedSignal<T>
public type Computed<T> = SharedComputed<T>
public type Effect = SharedEffect
public type ReactiveNode = SharedReactiveNode
public type Readable<T> = SharedReadable<T>
public type SignalTracker = SharedSignalTracker
public type SubEntry = SharedSubEntry
public type DepEntry = SharedDepEntry
public type DirtyNode = SharedDirtyNode

public type Attributes = SharedAttributes
public type ActionMap = SharedActionMap
public type VNode = SharedVNode
public type TextNode = SharedTextNode
public type FragmentNode = SharedFragmentNode
public type EmptyNode = SharedEmptyNode
public type ClientComponentNode = SharedClientComponentNode
public type ActionHandler = SharedActionHandler
public type IComponent = SharedIComponent
public type Component = SharedComponent
public type RouteContext = SharedRouteContext
public type LifecycleContext = SharedLifecycleContext
public type ErrorContext = SharedErrorContext
public type AppState = SharedAppState
public type KeyEvent = SharedKeyEvent
public type PatchResult = SharedPatchResult
public type PatchEntry = SharedPatchEntry
public type TreePatchEntry = SharedTreePatchEntry
public type DummyPatchEntry = SharedDummyPatchEntry
public type CombinedPatchMsg = SharedCombinedPatchMsg
public type ActionContext = SharedActionContext
public type Router = SharedRouter
public type ConnectedMsg = SharedConnectedMsg
public type ErrorMsg = SharedErrorMsg
public type PatchEntryMsg = SharedPatchEntryMsg
public type PatchMsg = SharedPatchMsg
public type FullTreeMsg = SharedFullTreeMsg
public type PushMsg = SharedPushMsg
public type TitleMsg = SharedTitleMsg
public type DenyMsg = SharedDenyMsg
public type AuthMsg = SharedAuthMsg
public type SessionContext = SharedSessionContext
public type SessionContextState = SharedSessionContextState
public type DomCommand = SharedDomCommand
public type DomCommandMsg = SharedDomCommandMsg
public type DomApi = SharedDomApi
public type DomSeq = SharedDomSeq
public type RenderBridge = SharedRenderBridge

func doGetState<T>(s: AppState): T where T <: AppState { sharedDoGetState<T>(s) }
func nextHid(): String { sharedNextHid() }
func nextBid(): String { sharedNextBid() }

public func batch<T>(fn: () -> T): T { sharedBatch(fn) }
public func untracked<T>(fn: () -> T): T { sharedUntracked(fn) }
public func parseKeyEvent(params: HashMap<String, String>): Option<KeyEvent> { sharedParseKeyEvent(params) }
public func notifySessionContext(sc: Option<SessionContext>): Unit { sharedNotifySessionContext(sc) }
func nextDomTxId(): String { sharedNextDomTxId() }

public func div(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedDiv(children, attrs: attrs, key: key, actions: actions) }
public func span(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedSpan(children, attrs: attrs, key: key, actions: actions) }
public func button(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedButton(children, attrs: attrs, key: key, actions: actions) }
public func text(content: String): TextNode { sharedText(content) }
public func input(attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedInput(attrs: attrs, key: key, actions: actions) }
public func h1(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedH1(children, attrs: attrs, key: key, actions: actions) }
public func h2(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedH2(children, attrs: attrs, key: key, actions: actions) }
public func h3(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedH3(children, attrs: attrs, key: key, actions: actions) }
public func p(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedP(children, attrs: attrs, key: key, actions: actions) }
public func form(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedForm(children, attrs: attrs, key: key, actions: actions) }
public func image(attrs!: Option<Attributes> = None, key!: Option<String> = None): VNode { sharedImage(attrs: attrs, key: key) }
public func a(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedA(children, attrs: attrs, key: key, actions: actions) }
public func ul(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedUl(children, attrs: attrs, key: key, actions: actions) }
public func li(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedLi(children, attrs: attrs, key: key, actions: actions) }
public func Fragment(children: Array<IComponent>): FragmentNode { sharedFragment(children) }
public func EmptyVNode(): EmptyNode { sharedEmptyVNode() }
public func i(children: Array<IComponent>, attrs!: Option<Attributes> = None, key!: Option<String> = None, actions!: Option<ActionMap> = None): VNode { sharedI(children, attrs: attrs, key: key, actions: actions) }
public func cssStyle(content: String): VNode { sharedCssStyle(content) }

public func domFocus(refName: String): DomCommand { sharedDomFocus(refName) }
public func domScrollIntoView(refName: String, behavior: String): DomCommand { sharedDomScrollIntoView(refName, behavior) }
public func domSetProperty(refName: String, property: String, value: String): DomCommand { sharedDomSetProperty(refName, property, value) }
public func domGetProperty(refName: String, property: String, resultKey: String): DomCommand { sharedDomGetProperty(refName, property, resultKey) }
