pragma Singleton

import QtQuick
import Quickshell

// Small calculator for the launcher. A recursive descent parser, never
// `eval`, so arbitrary input cannot run code.
//
// Grammar:
//   expr    := term (("+" | "-") term)*
//   term    := unary (("*" | "/" | "mod") unary)*   (implicit "*" before "(" or a name: 2pi, 3(4+1))
//   unary   := ("+" | "-") unary | power
//   power   := postfix ("^" unary)?                (right associative)
//   postfix := primary "%"?                         (percent: 50% = 0.5)
//   primary := number | constant | func "(" expr ")" | "(" expr ")"
//
// Accepts "," as decimal separator, "x" and "×" for "*", "÷" for "/".
Singleton {
    id: root

    readonly property var constants: ({
            pi: Math.PI,
            e: Math.E
        })
    readonly property var functions: ({
            sqrt: Math.sqrt,
            abs: Math.abs,
            round: Math.round,
            floor: Math.floor,
            ceil: Math.ceil,
            sin: Math.sin,
            cos: Math.cos,
            tan: Math.tan,
            ln: Math.log,
            log: Math.log10
        })

    // Results of this session, newest first: [{ expr, result }].
    property var history: []

    function remember(expr, result) {
        const h = history.filter(x => x.expr !== expr);
        h.unshift({
            expr,
            result
        });
        history = h.slice(0, 20);
    }

    function forget(index) {
        history = history.filter((_, i) => i !== index);
    }
    function clearHistory() {
        history = [];
    }

    function tokenize(src) {
        const s = src.replace(/×|x/g, "*").replace(/÷/g, "/").replace(/,/g, ".");
        const tokens = [];
        let i = 0;
        while (i < s.length) {
            const c = s[i];
            if (/\s/.test(c)) {
                i++;
            } else if (/[0-9.]/.test(c)) {
                const m = s.slice(i).match(/^(\d+\.?\d*|\.\d+)(e[+-]?\d+)?/i);
                if (!m)
                    throw "number";
                tokens.push({
                    t: "num",
                    v: parseFloat(m[0])
                });
                i += m[0].length;
            } else if (/[a-z]/i.test(c)) {
                const m = s.slice(i).match(/^[a-z]+/i);
                tokens.push({
                    t: "name",
                    v: m[0].toLowerCase()
                });
                i += m[0].length;
            } else if ("+-*/^%()".includes(c)) {
                tokens.push({
                    t: c
                });
                i++;
            } else {
                throw "char";
            }
        }
        return tokens;
    }

    // Returns { ok: true, value } or { ok: false }.
    function evaluate(src) {
        try {
            const tokens = tokenize(src);
            if (tokens.length === 0)
                return {
                    ok: false
                };
            let pos = 0;
            const peek = () => tokens[pos];
            const take = t => {
                if (!peek() || peek().t !== t)
                    throw "expected " + t;
                return tokens[pos++];
            };

            function expr() {
                let v = term();
                while (peek() && (peek().t === "+" || peek().t === "-"))
                    v = tokens[pos++].t === "+" ? v + term() : v - term();
                return v;
            }
            function term() {
                let v = unary();
                for (;;) {
                    const p = peek();
                    if (!p)
                        break;
                    if (p.t === "*") {
                        pos++;
                        v *= unary();
                    } else if (p.t === "/") {
                        pos++;
                        v /= unary();
                    } else if (p.t === "name" && p.v === "mod") {
                        pos++;
                        v %= unary();
                    } else if (p.t === "(" || p.t === "name") {
                        v *= unary();
                    } else {
                        break;
                    }
                }
                return v;
            }
            function unary() {
                const p = peek();
                if (p && p.t === "-") {
                    pos++;
                    return -unary();
                }
                if (p && p.t === "+") {
                    pos++;
                    return unary();
                }
                return power();
            }
            function power() {
                const base = postfix();
                if (peek() && peek().t === "^") {
                    pos++;
                    return Math.pow(base, unary());
                }
                return base;
            }
            function postfix() {
                let v = primary();
                while (peek() && peek().t === "%") {
                    pos++;
                    v /= 100;
                }
                return v;
            }
            function primary() {
                const p = tokens[pos++];
                if (!p)
                    throw "end";
                if (p.t === "num")
                    return p.v;
                if (p.t === "(") {
                    const v = expr();
                    take(")");
                    return v;
                }
                if (p.t === "name") {
                    if (p.v in root.constants)
                        return root.constants[p.v];
                    if (p.v in root.functions) {
                        take("(");
                        const v = expr();
                        take(")");
                        return root.functions[p.v](v);
                    }
                }
                throw "unexpected";
            }

            const value = expr();
            if (pos !== tokens.length || !isFinite(value))
                return {
                    ok: false
                };
            return {
                ok: true,
                value
            };
        } catch (e) {
            return {
                ok: false
            };
        }
    }

    // Up to 10 significant digits, no float noise (0.1 + 0.2 = 0.3).
    function format(value) {
        if (Number.isInteger(value) && Math.abs(value) < 1e15)
            return String(value);
        return String(parseFloat(value.toPrecision(10)));
    }
}
