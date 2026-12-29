# Signal 属性与修改 API 设计（待实施）

> 状态：**仅记录设计结论，暂不实施**（2026-12-27 讨论）。
> 目标：评估是否能用仓颉属性/运算符重载替代 `Signal.get/set/update`，以及类类型原地修改的通知机制。

## 1. 背景与当前 API

`cjxt_shared` 当前提供：

```cangjie
public interface Readable<T> {
    func get(): T
}

public class Signal<T> <: ReactiveNode & Readable<T> {
    var value: T
    public func get(): T
    public func set(v: T): Unit
    public func update(fn: (T) -> T): Unit
}
```

`Computed<T>` 也实现 `Readable<T>`；组件 `bind` 多数直接接受 `Signal<T>`，`Markdown.bind` 接受 `Readable<String>`。

## 2. 仓颉语言约束（已查文档 + 探针）

### 2.1 `=` 不能重载

仓颉《操作符重载》的可重载列表只有 `()`、`[]`、`!`、`-`、`**`、`*`、`/`、`%`、`+`、`-`、`<<`、`>>`、`<`、`<=`、`>`、`>=`、`==`、`!=`、`&`、`^`、`|`，没有 `=`。

探针：

```cangjie
operator func =(x: Int64): Unit {}
```

编译报错：`cannot overload operator '='`。所以 `s = v` 无法通过重载实现。

### 2.2 `+=` 不可作为通用 setter

二元操作符（如 `+`）返回左操作数类型或其子类型时，会自动支持 `+=`。但：

- 复合赋值要求左侧是可变变量；`let s = Signal(...)` 时报 `variable 't' is immutable`
- `s += v` 语义是“加/合并”，不是“设值”；如果为了 set 而定义 `operator +`，对数值类型会产生反直觉行为

### 2.3 `[]` / `()` 可以重载，但只适合作为替代调用语法

- `operator func [](index..., value!: T): Unit` 支持 `s[0] = v`，但必须带至少一个索引参数，不能写 `s[] = v`
- `operator func ()(v: T)` 支持 `s(v)`，可用于 `let` 信号；但读起来像函数调用，且 `T` 本身为函数类型时会和 update 重载混淆
- 两者都不能让 `s = v` 可用，也不改变“`s.value.method()` 绕过通知”的问题

### 2.4 属性是仓颉原生的赋值接口

《属性》文档确认 `public mut prop value: T { get() {...} set(v) {...} }` 可用；getter 在读取时触发，setter 在 `obj.value = ...` 时触发。

探针验证：

```cangjie
class S<T> {
    public mut prop value: T {
        get() { ... }
        set(v) { ... }
    }
}

let s = S<Int64>(0)
s.value = 3
s.value += 4      // getter → + → setter
```

另外验证：**接口的只读 `prop` 不能被实现类覆写成 `mut prop`**，会报 `property 'value' should be immutable`。因此不要把 `prop value` 加进 `Readable<T>`。

### 2.5 无法拦截类对象的成员方法调用

`s.value.add(x)` 的实际过程是：属性 getter 返回类引用 → 在类对象上调用 `.add(x)`。setter 永远不触发。

仓颉没有 `__getattr__`、动态代理或通用方法拦截机制；`operator` 也不能拦截 `.add()` 这种具名方法。

这意味着：

- 标准库集合包装（`ReactiveList`）只能解决被包装的类型
- 要求用户类继承 `Observable` 或手动 `changed` 也只是把通知责任转移，不能自动拦截任意用户类
- 宏生成代理只能覆盖已知类和方法，且要求用户改用代理类型，不是通用方案

## 3. 结论：属性 + 保留显式 API

最终建议采用 **属性 + `set` / `update` / `modify` 并存**，不在核心层引入 Reactive 包装或 Observable 基类。

### 3.1 Signal<T>

```cangjie
public class Signal<T> <: ReactiveNode & Readable<T> {
    var raw: T   // 原 var value 改名，避免与属性同名

    public init(value: T, compare!: Option<(T, T) -> Bool> = None) {
        this.raw = value
        this.compare = compare
    }

    public func get(): T {
        // 原订阅/依赖收集逻辑不变，返回 this.raw
        ...
    }

    public func set(v: T): Unit {
        // 原 compare / batch / notify 逻辑不变，写 this.raw
        ...
    }

    public func update(fn: (T) -> T): Unit {
        this.set(fn(this.raw))
    }

    // 明确表示“原地修改类对象”，绕过 compare 强制通知；遵守 batch
    public func modify(fn: (T) -> Unit): Unit {
        fn(this.raw)
        this.notifyForced()
    }

    public mut prop value: T {
        get() { this.get() }
        set(v) { this.set(v) }
    }
}
```

### 3.2 Computed<T> / HostSignal<T>

- `Computed<T>` 增加只读 `public prop value: T { get() { this.get() } }`，不改变 `get()`
- `HostSignal<T>` 可以增加 `mut prop value`，委托现有 `get()`/`set()`
- `Readable<T>` 保持只有 `get()`；如需泛型访问可写属性，以后再单独讨论 `Writable<T>`，不要修改 `Readable` 的只读属性

### 3.3 各入口的语义

| 入口 | 适用场景 | 通知行为 |
|---|---|---|
| `s.value` / `s.get()` | 读取，参与依赖追踪 | 订阅 |
| `s.value = v` / `s.set(v)` | 替换整个值 | 走 `compare`；相同值不通知；遵守 `batch` |
| `s.value += 1` | 支持 `+` 的类型 | getter → + → setter，走 `set` |
| `s.update(fn)` | 纯函数算出新值 | 走 `set` |
| `s.modify(fn)` | **类类型原地修改** |  callback 成功后强制通知，绕过 `compare`，遵守 `batch` |

`modify` 不能直接调用普通 `set(this.raw)`：类对象引用通常没变，`compare` 会认为相等而吞掉通知。实现上需要新增 `notifyForced()`（或在 `set` 上加 `force` 参数），按 batch 规则入队/通知。

### 3.4 使用示例

```cangjie
let count = Signal<Int64>(0)
count.value += 1
count.value = 10

let todo = Signal<Todo>(Todo())
todo.modify({ t => t.title = "新标题" })

let items = Signal<ArrayList<String>>(ArrayList<String>())
items.modify({ xs => xs.add("a") })
items.value = newList
```

## 4. 兼容性与迁移

- **现有 `get` / `set` / `update` 调用全部保留**，cjxt 内部、examples、tests、cjreg、cjxt-gui、yggdrasil 不需要改
- 下游实现 `Readable<T>` 不需要改（接口未变）
- 新代码可选改用 `.value` / `modify`
- 版本：纯新增，若实施按 minor 版本（如 1.7.0），不是 2.0；本次只存文档，不改代码

## 5. 实施清单（后续排期）

1. `cjxt_shared/src/signal.cj`：`value` 字段改名 `raw`，加 `mut prop value`、`modify`、强制通知逻辑
2. `Computed<T>` 加只读 `value` 属性；`HostSignal<T>` 可选加属性
3. `signal_test.cj` 补测试：
   - 属性读写与订阅追踪
   - 属性 set 的 compare/batch 行为
   - `s.value += 1`
   - `modify` 同引用也通知、batch 合并、回调抛异常不通知
   - 自定义 class 原地修改
4. 全量 `cjpm test`、examples 构建、下游 cjreg / cjxt-gui / yggdrasil 构建

## 6. 待定

- `modify` 命名是否改为 `mutate`（当前按讨论记 `modify`）
- `modify` 回调抛异常时的通知语义（建议不通知，异常继续传播）
- 是否增加 `Writable<T>` 接口（仅为泛型约束需要时再加）
- 是否允许 `HostSignal` 也暴露 `.value`（建议加，保持一致）
