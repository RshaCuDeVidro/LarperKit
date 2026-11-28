//! Os temas pela linha de comando, sem janela e sem SDL_Init:
//!   --theme-schema                 o esquema em JSON (theme/schema.zig)
//!   --theme-check [--strict] ARQ…  carrega cada arquivo nos dois modos e mostra
//!                                  `arquivo:linha:coluna: error|warning: mensagem`
//!   --theme-lsp                    servidor de linguagem dos .kdl na entrada e saída padrão
const std = @import("std");
const c = @import("c");
const app = @import("../core/app.zig");
const lsp_tema = @import("lsp_tema.zig");
const theme = @import("theme.zig");
const schema = @import("schema.zig");
const bases = @import("bases.zig");
const manager = @import("manager.zig");

const gpa = std.heap.c_allocator;

fn writeStdout(data: []const u8) bool {
    if (data.len == 0) return true;
    const out = c.stdout orelse return false;
    const written = c.fwrite(data.ptr, 1, data.len, out);
    _ = c.fflush(out);
    return written == data.len;
}

fn readIn(_: *anyopaque, buf: []u8) usize {
    const inp = c.stdin orelse return 0;
    return c.fread(buf.ptr, 1, buf.len, inp);
}

fn writeOut(_: *anyopaque, bytes: []const u8) bool {
    return writeStdout(bytes);
}

/// Escreve o esquema JSON do kit + extensões registradas na saída padrão.
pub fn printSchema() u8 {
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(gpa);
    schema.writeJson(gpa, &out) catch return 1;
    return if (writeStdout(out.items)) 0 else 1;
}

/// Confere os arquivos KDL de tema em `paths`. Sai com 0 se limpo, 1 se houver erro
/// (ou aviso com `strict = true`), e 2 se nenhum caminho foi passado.
pub fn check(paths: []const [:0]const u8, strict: bool) u8 {
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(gpa);
    var errors: usize = 0;
    var warnings: usize = 0;
    for (paths) |path| {
        var report: schema.Report = .{ .gpa = gpa };
        defer report.deinit();
        checkFile(path, &report) catch report.add(.{ .severity = .@"error", .line = 0, .col = 0, .message = "out of memory" }) catch {};
        std.mem.sort(schema.Issue, report.items.items, {}, before);
        for (report.items.items) |it| {
            if (it.severity == .@"error") errors += 1 else warnings += 1;
            out.print(gpa, "{s}:{d}:{d}: {s}: {s}\n", .{
                if (it.file.len > 0) it.file else path,
                it.line,
                it.col,
                if (it.severity == .@"error") "error" else "warning",
                it.message,
            }) catch {};
        }
    }
    if (paths.len == 0) {
        out.print(gpa, "{s} --theme-check [--strict] ARQUIVO.kdl…\n", .{app.folder}) catch {};
    }
    _ = writeStdout(out.items);
    if (paths.len == 0) return 2;
    return if (errors > 0 or (strict and warnings > 0)) 1 else 0;
}

/// Roda o servidor de linguagem (LSP) dos temas KDL em stdin/stdout.
pub fn serveLsp() u8 {
    const config = manager.configDir(gpa);
    defer if (config) |cfg| gpa.free(cfg);
    var extra: [1][]const u8 = undefined;
    var n: usize = 0;
    if (config) |cfg| {
        extra[0] = cfg;
        n = 1;
    }
    var server: lsp_tema.Server = .{ .gpa = gpa, .read = manager.readFile, .dirs = extra[0..n] };
    defer server.deinit();
    var none: u8 = 0;
    return lsp_tema.serve(&server, .{ .ctx = &none, .read = readIn, .write = writeOut });
}

fn before(_: void, a: schema.Issue, b: schema.Issue) bool {
    const f = std.mem.order(u8, a.file, b.file);
    if (f != .eq) return f == .lt;
    if (a.line != b.line) return a.line < b.line;
    return a.col < b.col;
}

fn baseDirs(path: []const u8, config: ?[]const u8, order: *[3][]const u8) bases.Dirs {
    order.* = .{ std.fs.path.dirname(path) orelse ".", config orelse "", "themes" };
    return .{ .dirs = order, .read = manager.readFile };
}

fn checkFile(path: [:0]const u8, report: *schema.Report) !void {
    const src = manager.readFile(gpa, path) orelse {
        try report.add(.{ .severity = .@"error", .file = path, .line = 1, .col = 1, .message = "can't read the file" });
        return;
    };
    defer gpa.free(src);
    const config = manager.configDir(gpa);
    defer if (config) |cfg| gpa.free(cfg);
    var order: [3][]const u8 = undefined;
    const dirs = baseDirs(path, config, &order);
    var names: std.ArrayList([]const u8) = .empty;
    defer {
        for (names.items) |n| gpa.free(n);
        names.deinit(gpa);
    }
    for ([_]theme.Mode{ .dark, .light }) |mode| for (0..3) |round| {
        var ov: std.StringHashMapUnmanaged(bool) = .empty;
        defer ov.deinit(gpa);
        if (round > 0) for (names.items) |n| try ov.put(gpa, n, round == 1);
        var diag: theme.Diagnostic = .{};
        var t = theme.loadWith(gpa, src, .{ .mode = mode, .overrides = &ov, .report = report, .bases = dirs.bases(), .self = path }, &diag) catch |err| {
            if (err == error.OutOfMemory) return err;
            try report.add(.{ .severity = .@"error", .file = diag.file, .line = diag.line, .col = diag.column, .message = diag.message });
            if (names.items.len == 0) break;
            continue;
        };
        defer t.deinit();
        if (names.items.len == 0) for (t.options) |o| try names.append(gpa, try gpa.dupe(u8, o.name));
        if (names.items.len == 0) break;
    };
}
