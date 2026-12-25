package cjxt

// 共享模型层在 cjxt_shared 包；这里用类型别名保留 cjxt.* 的既有 API，
// 同时避免 components/examples 立即全量改 import（后续 2.0 可去掉别名）。
import cjxt_shared.{Signal as SharedSignal, Computed as SharedComputed, Effect as SharedEffect, ReactiveNode as SharedReactiveNode, Readable as SharedReadable, SignalTracker as SharedSignalTracker, SubEntry as SharedSubEntry, DepEntry as SharedDepEntry, DirtyNode as SharedDirtyNode, batch as sharedBatch, untracked as sharedUntracked}

public type Signal<T> = SharedSignal<T>
public type Computed<T> = SharedComputed<T>
public type Effect = SharedEffect
public type ReactiveNode = SharedReactiveNode
public type Readable<T> = SharedReadable<T>
public type SignalTracker = SharedSignalTracker
public type SubEntry = SharedSubEntry
public type DepEntry = SharedDepEntry
public type DirtyNode = SharedDirtyNode

public func batch<T>(fn: () -> T): T { sharedBatch(fn) }

public func untracked<T>(fn: () -> T): T { sharedUntracked(fn) }
