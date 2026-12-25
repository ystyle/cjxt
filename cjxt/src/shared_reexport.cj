package cjxt

// 重导出共享模型层：保持 `import cjxt.*` 的既有写法不变。
// Cangjie 的 public import 会传递导出类型、泛型、枚举变体与顶层函数，
// 不再需要逐个写 type 别名 / 函数包装。
public import cjxt_shared.*
