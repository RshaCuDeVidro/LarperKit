//! Destaque de sintaxe leve por linguagem: bash/zsh, PowerShell, Python, C/C++,
//! PHP, JavaScript/TypeScript, Zig, Go, Rust, Lua, SQL, JSON, YAML, HTML/XML,
//! KDL e diff. Linha por linha, com estado de comentários/strings de várias
//! linhas passando de uma para a outra e garantia de nunca cortar UTF-8 no meio.
const std = @import("std");

pub const Kind = enum {
    text,
    keyword,
    builtin,
    string,
    number,
    comment,
    func,
    typ,
    variable,
    flag,
    operator,
    tag,
    attr,
    key,
    punct,
    template,
    add,
    del,
};

pub const Token = struct {
    start: u32,
    end: u32,
    kind: Kind,

    pub fn slice(t: Token, s: []const u8) []const u8 {
        return s[t.start..t.end];
    }
};

pub const Lang = enum {
    generic,
    shell,
    powershell,
    python,
    c,
    php,
    js,
    zig,
    go,
    rust,
    lua,
    sql,
    json,
    yaml,
    html,
    kdl,
    diff,
};

pub fn langOf(name_raw: []const u8) Lang {
    var buf: [24]u8 = undefined;
    const name = std.ascii.lowerString(buf[0..@min(name_raw.len, buf.len)], name_raw[0..@min(name_raw.len, buf.len)]);
    const Map = struct { n: []const u8, l: Lang };
    const table = [_]Map{
        .{ .n = "bash", .l = .shell },          .{ .n = "sh", .l = .shell },         .{ .n = "zsh", .l = .shell },        .{ .n = "shell", .l = .shell },
        .{ .n = "console", .l = .shell },       .{ .n = "terminal", .l = .shell },   .{ .n = "fish", .l = .shell },
        .{ .n = "powershell", .l = .powershell }, .{ .n = "ps1", .l = .powershell }, .{ .n = "ps", .l = .powershell },      .{ .n = "pwsh", .l = .powershell },
        .{ .n = "cmd", .l = .powershell },      .{ .n = "bat", .l = .powershell },
        .{ .n = "python", .l = .python },       .{ .n = "py", .l = .python },
        .{ .n = "c", .l = .c },                 .{ .n = "cpp", .l = .c },            .{ .n = "c++", .l = .c },              .{ .n = "h", .l = .c },
        .{ .n = "cs", .l = .c },                .{ .n = "csharp", .l = .c },         .{ .n = "java", .l = .c },             .{ .n = "kotlin", .l = .c },
        .{ .n = "php", .l = .php },
        .{ .n = "js", .l = .js },               .{ .n = "javascript", .l = .js },    .{ .n = "ts", .l = .js },              .{ .n = "typescript", .l = .js },
        .{ .n = "jsx", .l = .js },              .{ .n = "tsx", .l = .js },
        .{ .n = "zig", .l = .zig },             .{ .n = "go", .l = .go },            .{ .n = "golang", .l = .go },
        .{ .n = "rust", .l = .rust },           .{ .n = "rs", .l = .rust },          .{ .n = "lua", .l = .lua },
        .{ .n = "sql", .l = .sql },             .{ .n = "mysql", .l = .sql },        .{ .n = "postgres", .l = .sql },
        .{ .n = "json", .l = .json },           .{ .n = "yaml", .l = .yaml },        .{ .n = "yml", .l = .yaml },           .{ .n = "toml", .l = .yaml },
        .{ .n = "ini", .l = .yaml },            .{ .n = "html", .l = .html },        .{ .n = "xml", .l = .html },           .{ .n = "svg", .l = .html },
        .{ .n = "kdl", .l = .kdl },             .{ .n = "diff", .l = .diff },        .{ .n = "patch", .l = .diff },
    };
    for (table) |m| if (std.mem.eql(u8, name, m.n)) return m.l;
    return .generic;
}

fn kw(l: Lang) []const []const u8 {
    return switch (l) {
        .shell => &.{ "if", "then", "else", "elif", "fi", "for", "while", "until", "do", "done", "case", "esac", "in", "function", "return", "export", "local", "readonly", "declare", "source", "alias", "unset", "shift", "exit", "break", "continue", "select", "time" },
        .powershell => &.{ "function", "param", "begin", "process", "end", "if", "else", "elseif", "foreach", "for", "while", "do", "until", "switch", "return", "try", "catch", "finally", "throw", "trap", "break", "continue", "in", "class", "using", "filter", "set", "echo" },
        .python => &.{ "def", "class", "return", "if", "elif", "else", "for", "while", "in", "not", "and", "or", "is", "import", "from", "as", "with", "try", "except", "finally", "raise", "lambda", "yield", "async", "await", "pass", "break", "continue", "global", "nonlocal", "del", "assert", "None", "True", "False", "match", "case" },
        .c => &.{ "int", "char", "void", "long", "short", "unsigned", "signed", "float", "double", "struct", "union", "enum", "typedef", "static", "const", "extern", "return", "if", "else", "for", "while", "do", "switch", "case", "default", "break", "continue", "goto", "sizeof", "volatile", "inline", "class", "public", "private", "protected", "new", "delete", "namespace", "using", "template", "typename", "virtual", "override", "nullptr", "true", "false", "NULL", "bool", "auto", "this", "string", "var", "import", "package", "throws", "try", "catch", "finally", "throw", "final", "interface", "extends", "implements" },
        .php => &.{ "function", "echo", "print", "return", "if", "else", "elseif", "foreach", "for", "while", "as", "new", "class", "public", "private", "protected", "static", "array", "null", "true", "false", "isset", "unset", "include", "require", "require_once", "include_once", "eval", "die", "exit", "try", "catch", "throw", "namespace", "use", "extends", "fn", "match", "global" },
        .js => &.{ "function", "const", "let", "var", "return", "if", "else", "for", "while", "do", "switch", "case", "default", "break", "continue", "new", "class", "extends", "import", "from", "export", "async", "await", "try", "catch", "finally", "throw", "typeof", "instanceof", "in", "of", "null", "undefined", "true", "false", "this", "interface", "type", "enum", "implements", "yield", "delete", "void" },
        .zig => &.{ "const", "var", "fn", "pub", "return", "if", "else", "while", "for", "switch", "break", "continue", "struct", "enum", "union", "error", "try", "catch", "defer", "errdefer", "comptime", "inline", "orelse", "and", "or", "null", "undefined", "true", "false", "test", "unreachable", "extern", "export", "packed", "opaque", "anytype", "noreturn", "callconv" },
        .go => &.{ "func", "package", "import", "var", "const", "type", "struct", "interface", "map", "chan", "return", "if", "else", "for", "range", "switch", "case", "default", "break", "continue", "go", "defer", "select", "nil", "true", "false", "make", "new", "len", "append" },
        .rust => &.{ "fn", "let", "mut", "const", "static", "struct", "enum", "impl", "trait", "pub", "use", "mod", "crate", "self", "Self", "super", "return", "if", "else", "match", "for", "while", "loop", "in", "break", "continue", "as", "ref", "move", "unsafe", "async", "await", "dyn", "where", "true", "false", "type", "extern" },
        .lua => &.{ "local", "function", "end", "if", "then", "else", "elseif", "for", "while", "do", "repeat", "until", "return", "break", "in", "and", "or", "not", "nil", "true", "false" },
        .sql => &.{ "select", "from", "where", "insert", "into", "values", "update", "set", "delete", "create", "table", "drop", "alter", "join", "left", "right", "inner", "outer", "on", "and", "or", "not", "null", "as", "order", "by", "group", "having", "limit", "union", "all", "distinct", "like", "in", "is", "exists", "case", "when", "then", "else", "end", "primary", "key", "index", "database", "grant", "exec", "declare", "begin", "commit" },
        .yaml => &.{ "true", "false", "null", "yes", "no", "on", "off" },
        .json => &.{ "true", "false", "null" },
        .diff => &.{},
        else => &.{ "if", "else", "for", "while", "return", "function", "def", "class", "const", "let", "var", "true", "false", "null", "import", "from" },
    };
}

const zig_types = [_][]const u8{ "u8", "u16", "u32", "u64", "u128", "usize", "i8", "i16", "i32", "i64", "i128", "isize", "f16", "f32", "f64", "bool", "void", "type", "anyerror", "anyopaque" };

const shell_builtins = [_][]const u8{
    "sudo", "echo", "cd", "ls", "cat", "grep", "awk", "sed", "find", "curl", "wget", "chmod", "chown", "mkdir",
    "rm", "cp", "mv", "tar", "ssh", "scp", "nc", "python", "python3", "pip", "git", "docker", "kubectl",
    "base64", "xxd", "head", "tail", "sort", "uniq", "cut", "tr", "wc", "ps", "kill", "ip", "ping", "dig",
    "openssl", "printf", "export", "env", "which", "whoami", "id", "uname", "systemctl", "apt", "pacman", "make", "zig",
};

const ps_builtins = [_][]const u8{
    "Get-Item", "Get-ChildItem", "Set-Item", "Invoke-Expression", "Invoke-WebRequest", "Invoke-Command",
    "New-Object", "Write-Host", "Write-Output", "Get-Process", "Start-Process", "Import-Module",
    "Get-Content", "Set-Content", "Out-File", "Select-Object", "Where-Object", "ForEach-Object",
};

fn isIdent(ch: u8) bool {
    return std.ascii.isAlphanumeric(ch) or ch == '_';
}

fn inList(word: []const u8, list: []const []const u8, ci: bool) bool {
    for (list) |k| {
        if (ci) {
            if (std.ascii.eqlIgnoreCase(k, word)) return true;
        } else if (std.mem.eql(u8, k, word)) return true;
    }
    return false;
}

/// Estado que atravessa linhas (comentário de bloco, Lua `--[[`, docstring do Python).
pub const State = struct {
    block_comment: bool = false,
    lua_comment: bool = false,
    py_doc: u8 = 0,
};

pub fn line(lang: Lang, s: []const u8, st: *State, out: *std.ArrayList(Token), gpa: std.mem.Allocator) void {
    out.clearRetainingCapacity();
    if (s.len == 0) return;
    if (lang == .diff) {
        const k: Kind = if (s[0] == '+') .add else if (s[0] == '-') .del else if (std.mem.startsWith(u8, s, "@@")) .keyword else .text;
        out.append(gpa, .{ .start = 0, .end = @intCast(s.len), .kind = k }) catch {};
        return;
    }

    var i: usize = 0;
    const push = struct {
        fn f(o: *std.ArrayList(Token), g: std.mem.Allocator, a: usize, b: usize, k: Kind) void {
            if (b > a) o.append(g, .{ .start = @intCast(a), .end = @intCast(b), .kind = k }) catch {};
        }
    }.f;
    defer {
        splitTemplates(s, out, gpa);
        joinUtf8(s, out);
    }

    const c_like = lang == .c or lang == .js or lang == .zig or lang == .go or lang == .rust or lang == .php or lang == .generic or lang == .kdl;
    if (st.block_comment) {
        const close_tok = if (lang == .html) "-->" else "*/";
        if (std.mem.indexOf(u8, s, close_tok)) |cl| {
            const e = cl + close_tok.len;
            push(out, gpa, 0, e, .comment);
            i = e;
            st.block_comment = false;
        } else {
            push(out, gpa, 0, s.len, .comment);
            return;
        }
    }
    if (st.lua_comment) {
        if (std.mem.indexOf(u8, s, "]]")) |cl| {
            push(out, gpa, 0, cl + 2, .comment);
            i = cl + 2;
            st.lua_comment = false;
        } else {
            push(out, gpa, 0, s.len, .comment);
            return;
        }
    }
    if (st.py_doc != 0) {
        const q = [3]u8{ st.py_doc, st.py_doc, st.py_doc };
        if (std.mem.indexOf(u8, s, &q)) |cl| {
            push(out, gpa, 0, cl + 3, .string);
            i = cl + 3;
            st.py_doc = 0;
        } else {
            push(out, gpa, 0, s.len, .string);
            return;
        }
    }

    const words = kw(lang);
    const ci = lang == .sql or lang == .powershell;
    var line_start = true;
    while (i < s.len) {
        const ch = s[i];
        if (ch == '{' and i + 1 < s.len and s[i + 1] == '{') {
            if (std.mem.indexOfPos(u8, s, i + 2, "}}")) |close| {
                const name = std.mem.trim(u8, s[i + 2 .. close], " ");
                if (name.len > 0 and name.len < 48 and std.mem.indexOfAny(u8, name, " \t{}") == null) {
                    push(out, gpa, i, close + 2, .template);
                    i = close + 2;
                    continue;
                }
            }
        }
        if (ch == ' ' or ch == '\t') {
            var j = i;
            while (j < s.len and (s[j] == ' ' or s[j] == '\t')) j += 1;
            push(out, gpa, i, j, .text);
            i = j;
            continue;
        }
        if (lang == .lua and std.mem.startsWith(u8, s[i..], "--[[")) {
            if (std.mem.indexOfPos(u8, s, i + 4, "]]")) |cl| {
                push(out, gpa, i, cl + 2, .comment);
                i = cl + 2;
                continue;
            }
            st.lua_comment = true;
            push(out, gpa, i, s.len, .comment);
            return;
        }
        const line_comment = switch (lang) {
            .shell, .python, .yaml, .powershell => ch == '#' and (i == 0 or s[i - 1] == ' ' or s[i - 1] == '\t'),
            .sql, .lua => ch == '-' and i + 1 < s.len and s[i + 1] == '-',
            .html, .json => false,
            else => ch == '/' and i + 1 < s.len and s[i + 1] == '/',
        } or (lang == .php and ch == '#');
        if (line_comment) {
            push(out, gpa, i, s.len, .comment);
            return;
        }
        if (c_like and ch == '/' and i + 1 < s.len and s[i + 1] == '*') {
            if (std.mem.indexOfPos(u8, s, i + 2, "*/")) |cl| {
                push(out, gpa, i, cl + 2, .comment);
                i = cl + 2;
                continue;
            }
            st.block_comment = true;
            push(out, gpa, i, s.len, .comment);
            return;
        }
        if (lang == .html and std.mem.startsWith(u8, s[i..], "<!--")) {
            if (std.mem.indexOfPos(u8, s, i + 4, "-->")) |cl| {
                push(out, gpa, i, cl + 3, .comment);
                i = cl + 3;
                continue;
            }
            st.block_comment = true;
            push(out, gpa, i, s.len, .comment);
            return;
        }
        if (lang == .zig and std.mem.startsWith(u8, s[i..], "\\\\")) {
            push(out, gpa, i, s.len, .string);
            return;
        }
        if (lang == .python and (ch == '"' or ch == '\'') and i + 2 < s.len and s[i + 1] == ch and s[i + 2] == ch) {
            const q = [3]u8{ ch, ch, ch };
            if (std.mem.indexOfPos(u8, s, i + 3, &q)) |cl| {
                push(out, gpa, i, cl + 3, .string);
                i = cl + 3;
                continue;
            }
            st.py_doc = ch;
            push(out, gpa, i, s.len, .string);
            return;
        }
        // Em Rust/Zig, `'` só é caractere quando fecha logo ('a', '\n'); senão é lifetime.
        const is_char = ch != '\'' or !(lang == .rust or lang == .zig) or
            (i + 2 < s.len and (s[i + 2] == '\'' or (s[i + 1] == '\\' and i + 3 < s.len)));
        if ((ch == '"' or ch == '\'' or ch == '`') and is_char) {
            var j = i + 1;
            while (j < s.len and s[j] != ch) : (j += 1) {
                if (s[j] == '\\' and ch != '`') j += 1;
            }
            j = @min(j + 1, s.len);
            var k = j;
            while (k < s.len and s[k] == ' ') k += 1;
            const is_key = (lang == .json or lang == .yaml) and k < s.len and s[k] == ':';
            push(out, gpa, i, j, if (is_key) .key else .string);
            i = j;
            line_start = false;
            continue;
        }
        if (lang == .html and ch == '<') {
            var j = i + 1;
            if (j < s.len and (s[j] == '/' or s[j] == '!' or s[j] == '?')) j += 1;
            while (j < s.len and (isIdent(s[j]) or s[j] == '-' or s[j] == ':')) j += 1;
            push(out, gpa, i, j, .tag);
            i = j;
            continue;
        }
        if ((ch == '$' and (lang == .shell or lang == .php or lang == .powershell or lang == .generic)) or (ch == '@' and (lang == .python or lang == .zig))) {
            var j = i + 1;
            if (j < s.len and s[j] == '{') {
                while (j < s.len and s[j] != '}') j += 1;
                j = @min(j + 1, s.len);
            } else while (j < s.len and (isIdent(s[j]) or (lang == .powershell and s[j] == ':'))) j += 1;
            push(out, gpa, i, j, if (ch == '@') (if (lang == .zig) .builtin else .func) else .variable);
            i = j;
            continue;
        }
        if ((lang == .shell or lang == .powershell or lang == .generic) and ch == '-' and (i == 0 or s[i - 1] == ' ') and i + 1 < s.len and (std.ascii.isAlphabetic(s[i + 1]) or s[i + 1] == '-')) {
            var j = i + 1;
            while (j < s.len and s[j] != ' ' and s[j] != '=' and s[j] != '"' and s[j] != '\'') j += 1;
            push(out, gpa, i, j, .flag);
            i = j;
            continue;
        }
        if (std.ascii.isDigit(ch)) {
            var j = i;
            while (j < s.len and (std.ascii.isAlphanumeric(s[j]) or s[j] == '.' or s[j] == '_' or s[j] == ':')) j += 1;
            push(out, gpa, i, j, .number);
            i = j;
            line_start = false;
            continue;
        }
        if (std.ascii.isAlphabetic(ch) or ch == '_' or ch >= 0x80) {
            var j = i;
            while (j < s.len and (isIdent(s[j]) or s[j] >= 0x80 or (s[j] == '-' and (lang == .shell or lang == .powershell or lang == .html or lang == .kdl or lang == .yaml)))) j += 1;
            const word = s[i..j];
            var k = j;
            while (k < s.len and s[k] == ' ') k += 1;
            const next = if (k < s.len) s[k] else 0;
            var kind: Kind = .text;
            if (inList(word, words, ci)) {
                kind = .keyword;
            } else if (lang == .zig and inList(word, &zig_types, false)) {
                kind = .typ;
            } else if (lang == .shell and line_start and inList(word, &shell_builtins, false)) {
                kind = .builtin;
            } else if (lang == .powershell and (std.mem.indexOfScalar(u8, word, '-') != null or inList(word, &ps_builtins, true))) {
                kind = .builtin;
            } else if ((lang == .yaml or lang == .kdl) and line_start and (next == ':' or lang == .kdl)) {
                kind = .key;
            } else if (lang == .html and next == '=') {
                kind = .attr;
            } else if (next == '(') {
                kind = .func;
            } else if (std.ascii.isUpper(word[0]) and lang != .shell and lang != .yaml) {
                kind = .typ;
            }
            push(out, gpa, i, j, kind);
            i = j;
            line_start = false;
            continue;
        }
        var j = i + 1;
        while (j < s.len and std.mem.indexOfScalar(u8, "|&;<>=!+*/%^~?:,.()[]{}", s[j]) != null and s[j] != '"' and s[j] != '\'') j += 1;
        const piece = s[i..j];
        const op = std.mem.indexOfAny(u8, piece, "|&;=<>!") != null;
        push(out, gpa, i, j, if (op) .operator else .punct);
        if (std.mem.indexOfAny(u8, piece, "|;&") != null) line_start = true;
        if (lang == .html and std.mem.indexOfScalar(u8, piece, '>') != null) out.items[out.items.len - 1].kind = .tag;
        i = j;
    }
}

fn joinUtf8(s: []const u8, out: *std.ArrayList(Token)) void {
    var i: usize = 0;
    while (i < out.items.len) : (i += 1) {
        var a = out.items[i].start;
        while (a > 0 and a < s.len and (s[a] & 0xC0) == 0x80) a -= 1;
        if (a == out.items[i].start) continue;
        out.items[i].start = a;
        while (i > 0 and out.items[i - 1].start >= a) {
            _ = out.orderedRemove(i - 1);
            i -= 1;
        }
        if (i > 0) out.items[i - 1].end = @min(out.items[i - 1].end, a);
    }
}

fn splitTemplates(s: []const u8, out: *std.ArrayList(Token), gpa: std.mem.Allocator) void {
    var pos: usize = 0;
    while (std.mem.indexOfPos(u8, s, pos, "{{")) |a| {
        const z = std.mem.indexOfPos(u8, s, a + 2, "}}") orelse return;
        pos = z + 2;
        const name = std.mem.trim(u8, s[a + 2 .. z], " ");
        if (name.len == 0 or name.len > 48 or std.mem.indexOfAny(u8, name, " \t{}") != null) {
            pos = a + 2;
            continue;
        }
        const ta: u32 = @intCast(a);
        const tz: u32 = @intCast(z + 2);
        var i: usize = 0;
        var insert_at: ?usize = null;
        while (i < out.items.len) {
            const t = out.items[i];
            if (t.end <= ta) {
                i += 1;
                continue;
            }
            if (t.start >= tz) {
                if (insert_at == null) insert_at = i;
                break;
            }
            if (t.kind == .template) return;
            if (t.start < ta and t.end > tz) {
                out.items[i].end = ta;
                out.insert(gpa, i + 1, .{ .start = tz, .end = t.end, .kind = t.kind }) catch return;
                insert_at = i + 1;
                break;
            } else if (t.start < ta) {
                out.items[i].end = ta;
                i += 1;
            } else if (t.end > tz) {
                out.items[i].start = tz;
                if (insert_at == null) insert_at = i;
                break;
            } else {
                _ = out.orderedRemove(i);
            }
        }
        out.insert(gpa, insert_at orelse out.items.len, .{ .start = ta, .end = tz, .kind = .template }) catch return;
    }
}

test "zig, rust lifetime, diff e comentário de bloco" {
    const gpa = std.testing.allocator;
    var toks: std.ArrayList(Token) = .empty;
    defer toks.deinit(gpa);
    var st: State = .{};
    const zs = "const x: u8 = @intCast(42); // oi";
    line(.zig, zs, &st, &toks, gpa);
    var seen_kw = false;
    var seen_ty = false;
    var seen_bi = false;
    var seen_num = false;
    var seen_cmt = false;
    for (toks.items) |t| {
        if (t.kind == .keyword and std.mem.eql(u8, t.slice(zs), "const")) seen_kw = true;
        if (t.kind == .typ and std.mem.eql(u8, t.slice(zs), "u8")) seen_ty = true;
        if (t.kind == .builtin and std.mem.eql(u8, t.slice(zs), "@intCast")) seen_bi = true;
        if (t.kind == .number and std.mem.eql(u8, t.slice(zs), "42")) seen_num = true;
        if (t.kind == .comment) seen_cmt = true;
    }
    try std.testing.expect(seen_kw and seen_ty and seen_bi and seen_num and seen_cmt);

    st = .{};
    const rs = "fn f<'a>(c: char) { let x = 'z'; }";
    line(.rust, rs, &st, &toks, gpa);
    var strings: usize = 0;
    for (toks.items) |t| if (t.kind == .string) {
        strings += 1;
        try std.testing.expectEqualStrings("'z'", t.slice(rs));
    };
    try std.testing.expectEqual(@as(usize, 1), strings);

    st = .{};
    line(.diff, "+nova", &st, &toks, gpa);
    try std.testing.expectEqual(Kind.add, toks.items[0].kind);
    line(.diff, "-velha", &st, &toks, gpa);
    try std.testing.expectEqual(Kind.del, toks.items[0].kind);

    st = .{};
    line(.c, "int x; /* começa", &st, &toks, gpa);
    try std.testing.expect(st.block_comment);
    line(.c, "ainda */ return 1;", &st, &toks, gpa);
    try std.testing.expect(!st.block_comment);
    try std.testing.expectEqual(Kind.comment, toks.items[0].kind);
}

test "shell, templates e UTF-8 intacto" {
    const gpa = std.testing.allocator;
    var toks: std.ArrayList(Token) = .empty;
    defer toks.deinit(gpa);
    var st: State = .{};
    const s = "curl -s http://{{alvo}}/x | grep $PORT # comentário";
    line(.shell, s, &st, &toks, gpa);
    var has_tpl = false;
    for (toks.items) |t| {
        try std.testing.expect(std.unicode.utf8ValidateSlice(t.slice(s)));
        if (t.kind == .template and std.mem.eql(u8, t.slice(s), "{{alvo}}")) has_tpl = true;
    }
    try std.testing.expect(has_tpl);
}
