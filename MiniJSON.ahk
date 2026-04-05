#Requires AutoHotkey v2.0
; ==============================================================================
; MiniJSON - Lightweight JSON parser/serializer for AutoHotkey v2
; ==============================================================================
; Supports: strings, numbers, booleans, null, arrays, objects
; Arrays  -> AHK Array []
; Objects -> AHK Map()
; ==============================================================================

class MiniJSON {

    ; Parse a JSON string into AHK objects
    static Load(src) {
        src := Trim(src)
        if (src = "")
            throw ValueError("MiniJSON.Load: empty input")
        pos := 1
        result := this._ParseValue(src, &pos)
        return result
    }

    ; Serialize an AHK object to JSON string
    static Dump(obj, indent := "") {
        return this._Serialize(obj, indent, 0)
    }

    ; ── internal parser ──────────────────────────────────────────────────

    static _ParseValue(src, &pos) {
        this._SkipWS(src, &pos)
        if (pos > StrLen(src))
            throw ValueError("MiniJSON: unexpected end of input")

        ch := SubStr(src, pos, 1)

        if (ch = '"')
            return this._ParseString(src, &pos)
        if (ch = "{")
            return this._ParseObject(src, &pos)
        if (ch = "[")
            return this._ParseArray(src, &pos)
        if (ch = "t" || ch = "f")
            return this._ParseBool(src, &pos)
        if (ch = "n")
            return this._ParseNull(src, &pos)
        if (ch = "-" || IsDigit(ch))
            return this._ParseNumber(src, &pos)

        throw ValueError("MiniJSON: unexpected char '" ch "' at pos " pos)
    }

    static _SkipWS(src, &pos) {
        while (pos <= StrLen(src) && RegExMatch(SubStr(src, pos, 1), "[\s\r\n\t]"))
            pos++
    }

    static _ParseString(src, &pos) {
        if (SubStr(src, pos, 1) != '"')
            throw ValueError("MiniJSON: expected '""' at pos " pos)
        pos++  ; skip opening quote
        result := ""
        while (pos <= StrLen(src)) {
            ch := SubStr(src, pos, 1)
            if (ch = '"') {
                pos++  ; skip closing quote
                return result
            }
            if (ch = "\") {
                pos++
                esc := SubStr(src, pos, 1)
                switch esc {
                    case '"':  result .= '"'
                    case "\\":  result .= "\"
                    case "/":  result .= "/"
                    case "b":  result .= "`b"
                    case "f":  result .= "`f"
                    case "n":  result .= "`n"
                    case "r":  result .= "`r"
                    case "t":  result .= "`t"
                    case "u":
                        hex := SubStr(src, pos + 1, 4)
                        result .= Chr("0x" hex)
                        pos += 4
                    default:
                        result .= esc
                }
                pos++
            } else {
                result .= ch
                pos++
            }
        }
        throw ValueError("MiniJSON: unterminated string")
    }

    static _ParseNumber(src, &pos) {
        start := pos
        if (SubStr(src, pos, 1) = "-")
            pos++
        while (pos <= StrLen(src) && IsDigit(SubStr(src, pos, 1)))
            pos++
        if (pos <= StrLen(src) && SubStr(src, pos, 1) = ".") {
            pos++
            while (pos <= StrLen(src) && IsDigit(SubStr(src, pos, 1)))
                pos++
        }
        if (pos <= StrLen(src) && (SubStr(src, pos, 1) = "e" || SubStr(src, pos, 1) = "E")) {
            pos++
            if (pos <= StrLen(src) && (SubStr(src, pos, 1) = "+" || SubStr(src, pos, 1) = "-"))
                pos++
            while (pos <= StrLen(src) && IsDigit(SubStr(src, pos, 1)))
                pos++
        }
        return Number(SubStr(src, start, pos - start))
    }

    static _ParseBool(src, &pos) {
        if (SubStr(src, pos, 4) = "true") {
            pos += 4
            return true
        }
        if (SubStr(src, pos, 5) = "false") {
            pos += 5
            return false
        }
        throw ValueError("MiniJSON: invalid boolean at pos " pos)
    }

    static _ParseNull(src, &pos) {
        if (SubStr(src, pos, 4) = "null") {
            pos += 4
            return ""
        }
        throw ValueError("MiniJSON: expected 'null' at pos " pos)
    }

    static _ParseArray(src, &pos) {
        arr := []
        pos++  ; skip [
        this._SkipWS(src, &pos)
        if (SubStr(src, pos, 1) = "]") {
            pos++
            return arr
        }
        loop {
            arr.Push(this._ParseValue(src, &pos))
            this._SkipWS(src, &pos)
            ch := SubStr(src, pos, 1)
            if (ch = "]") {
                pos++
                return arr
            }
            if (ch != ",")
                throw ValueError("MiniJSON: expected ',' or ']' at pos " pos)
            pos++
        }
    }

    static _ParseObject(src, &pos) {
        obj := Map()
        pos++  ; skip {
        this._SkipWS(src, &pos)
        if (SubStr(src, pos, 1) = "}") {
            pos++
            return obj
        }
        loop {
            this._SkipWS(src, &pos)
            key := this._ParseString(src, &pos)
            this._SkipWS(src, &pos)
            if (SubStr(src, pos, 1) != ":")
                throw ValueError("MiniJSON: expected ':' at pos " pos)
            pos++
            obj[key] := this._ParseValue(src, &pos)
            this._SkipWS(src, &pos)
            ch := SubStr(src, pos, 1)
            if (ch = "}") {
                pos++
                return obj
            }
            if (ch != ",")
                throw ValueError("MiniJSON: expected ',' or '}' at pos " pos)
            pos++
        }
    }

    ; ── internal serializer ──────────────────────────────────────────────

    static _Serialize(val, indent, depth) {
        if (val is Map)
            return this._SerializeMap(val, indent, depth)
        if (val is Array)
            return this._SerializeArray(val, indent, depth)
        if (val is Integer || val is Float)
            return String(val)
        if (val = "true" || val === true)
            return "true"
        if (val = "false" || val === false)
            return "false"
        if (val = "" || val = "null")
            return "null"
        return this._SerializeString(val)
    }

    static _SerializeString(s) {
        s := StrReplace(s, "\", "\\")
        s := StrReplace(s, '"', '\"')
        s := StrReplace(s, "`n", "\n")
        s := StrReplace(s, "`r", "\r")
        s := StrReplace(s, "`t", "\t")
        return '"' s '"'
    }

    static _SerializeArray(arr, indent, depth) {
        if (arr.Length = 0)
            return "[]"
        parts := []
        for v in arr
            parts.Push(this._Serialize(v, indent, depth + 1))
        if (indent = "")
            return "[" this._Join(parts, ",") "]"
        pad := this._Pad(indent, depth + 1)
        outerPad := this._Pad(indent, depth)
        return "[`n" pad this._Join(parts, ",`n" pad) "`n" outerPad "]"
    }

    static _SerializeMap(m, indent, depth) {
        if (m.Count = 0)
            return "{}"
        parts := []
        for k, v in m
            parts.Push(this._SerializeString(k) ":" (indent != "" ? " " : "") this._Serialize(v, indent, depth + 1))
        if (indent = "")
            return "{" this._Join(parts, ",") "}"
        pad := this._Pad(indent, depth + 1)
        outerPad := this._Pad(indent, depth)
        return "{`n" pad this._Join(parts, ",`n" pad) "`n" outerPad "}"
    }

    static _Join(arr, sep) {
        result := ""
        for i, v in arr
            result .= (i > 1 ? sep : "") v
        return result
    }

    static _Pad(indent, depth) {
        result := ""
        loop depth
            result .= indent
        return result
    }
}

; Helper
IsDigit(c) => RegExMatch(c, "\d")
