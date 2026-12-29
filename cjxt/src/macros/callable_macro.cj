macro package cjxt.macros

import std.ast.*
import std.collection.ArrayList

func callableParamTypeName(p: FuncParam): String {
    p.paramType.toTokens().toString().trimAscii()
}

func callableAccessor(typeName: String): String {
    match (typeName) {
        case "String" => "str"
        case "Int64" => "int"
        case "Float64" => "float"
        case "Bool" => "bool"
        case _ => ""
    }
}

/// 把顶层函数注册为客户端可调用方法。
/// 签名约定：第一个参数是 ActionContext，其余参数支持 String/Int64/Float64/Bool，
/// 返回值需实现 JsonSerializable（或为 Unit）。
public macro ClientCallable(attr: Tokens, input: Tokens): Tokens {
    var methodName = ""
    for (i in 0..attr.size) {
        if (isStringKind(attr[i].kind)) {
            methodName = attr[i].value.trimAscii()
            break
        }
    }
    if (methodName == "") {
        diagReport(DiagReportLevel.ERROR, attr, "@ClientCallable requires a method name string", "example: @ClientCallable(\"orders.search\")")
        return input
    }
    let funcDecl = FuncDecl(input)
    let funcName = funcDecl.identifier.value
    let params = funcDecl.funcParams
    if (params.size == 0) {
        diagReport(DiagReportLevel.ERROR, input, "@ClientCallable function must take ActionContext as first parameter", "")
        return input
    }
    let firstType = callableParamTypeName(params[0])
    if (firstType != "ActionContext") {
        diagReport(DiagReportLevel.ERROR, input, "@ClientCallable first parameter must be ActionContext, got " + firstType, "")
        return input
    }
    let argTypes = ArrayList<String>()
    for (i in 1..params.size) {
        let t = callableParamTypeName(params[i])
        if (callableAccessor(t) == "") {
            diagReport(DiagReportLevel.ERROR, input, "@ClientCallable unsupported parameter type: " + t, "supported: String, Int64, Float64, Bool")
            return input
        }
        argTypes.add(t)
    }
    var retType = "Unit"
    try {
        retType = funcDecl.declType.toTokens().toString().trimAscii()
    } catch (e: Exception) {
        retType = "Unit"
    }

    var body = Tokens()
    for (i in 0..argTypes.size) {
        let acc = callableAccessor(argTypes[i])
        body = body + Token(TokenKind.LET) + Token(TokenKind.IDENTIFIER, "__a${i}") + Token(TokenKind.ASSIGN)
        body = body + Token(TokenKind.IDENTIFIER, "args") + Token(TokenKind.DOT)
        body = body + Token(TokenKind.IDENTIFIER, acc) + Token(TokenKind.LPAREN)
        body = body + Token(TokenKind.INTEGER_LITERAL, i.toString()) + Token(TokenKind.RPAREN)
        body = body + Token(TokenKind.NL)
    }
    if (retType == "Unit") {
        body = body + Token(TokenKind.STRING_LITERAL, "null")
    } else {
        body = body + Token(TokenKind.IDENTIFIER, "callEncodeJson") + Token(TokenKind.LPAREN)
        body = body + Token(TokenKind.IDENTIFIER, funcName) + Token(TokenKind.LPAREN)
        body = body + Token(TokenKind.IDENTIFIER, "ctx")
        for (i in 0..argTypes.size) {
            body = body + Token(TokenKind.COMMA) + Token(TokenKind.IDENTIFIER, "__a${i}")
        }
        body = body + Token(TokenKind.RPAREN) + Token(TokenKind.RPAREN)
    }
    body = body + Token(TokenKind.NL)

    var reg = Tokens()
    reg = reg + Token(TokenKind.LET) + Token(TokenKind.IDENTIFIER, "__reg_call_${funcName}") + Token(TokenKind.ASSIGN)
    reg = reg + Token(TokenKind.IDENTIFIER, "CallRegistry") + Token(TokenKind.DOT)
    reg = reg + Token(TokenKind.IDENTIFIER, "global") + Token(TokenKind.LPAREN) + Token(TokenKind.RPAREN) + Token(TokenKind.DOT)
    reg = reg + Token(TokenKind.IDENTIFIER, "register") + Token(TokenKind.LPAREN)
    reg = reg + Token(TokenKind.STRING_LITERAL, methodName) + Token(TokenKind.COMMA)
    reg = reg + Token(TokenKind.LCURL)
    reg = reg + Token(TokenKind.IDENTIFIER, "ctx") + Token(TokenKind.COLON) + Token(TokenKind.IDENTIFIER, "ActionContext") + Token(TokenKind.COMMA)
    reg = reg + Token(TokenKind.IDENTIFIER, "args") + Token(TokenKind.COLON) + Token(TokenKind.IDENTIFIER, "CallArgs")
    reg = reg + Token(TokenKind.DOUBLE_ARROW) + Token(TokenKind.NL)
    reg = reg + body
    reg = reg + Token(TokenKind.RCURL) + Token(TokenKind.RPAREN) + Token(TokenKind.NL)
    input + Token(TokenKind.NL) + reg
}
