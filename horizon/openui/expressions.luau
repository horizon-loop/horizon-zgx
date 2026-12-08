--!nonstrict
-- The Pratt expression parser (lang-core `parser/expressions.ts`,
-- horizon-gpui lang/expressions.rs).

local A = require("./ast")
local B = require("./builtins")
local V = require("./value")

local X = {}

-- hz-literal: binding powers, lang-core's PREC_* table.
local PREC_TERNARY, PREC_OR, PREC_AND, PREC_EQ, PREC_CMP, PREC_ADD, PREC_MUL, PREC_UNARY, PREC_MEMBER =
	1, 2, 3, 4, 5, 6, 7, 8, 9

local INFIX = {
	Question = PREC_TERNARY,
	Or = PREC_OR,
	And = PREC_AND,
	EqEq = PREC_EQ,
	NotEq = PREC_EQ,
	Greater = PREC_CMP,
	Less = PREC_CMP,
	GreaterEq = PREC_CMP,
	LessEq = PREC_CMP,
	Plus = PREC_ADD,
	Minus = PREC_ADD,
	Star = PREC_MUL,
	Slash = PREC_MUL,
	Percent = PREC_MUL,
	Dot = PREC_MEMBER,
	LBrack = PREC_MEMBER,
}

local BINARY = {
	Plus = { "+", PREC_ADD },
	Minus = { "-", PREC_ADD },
	Star = { "*", PREC_MUL },
	Slash = { "/", PREC_MUL },
	Percent = { "%", PREC_MUL },
	EqEq = { "==", PREC_EQ },
	NotEq = { "!=", PREC_EQ },
	Greater = { ">", PREC_CMP },
	Less = { "<", PREC_CMP },
	GreaterEq = { ">=", PREC_CMP },
	LessEq = { "<=", PREC_CMP },
	And = { "&&", PREC_AND },
	Or = { "||", PREC_OR },
}

local EOF = table.freeze({ t = "Eof" })

-- One statement's tokens as an expression.
function X.parse(tokens: { any }): any
	local pos = 1

	local function cur(): any
		return tokens[pos] or EOF
	end

	local function adv(): any
		local t = tokens[pos] or EOF
		pos += 1
		return t
	end

	local function eat(kind: string)
		if (tokens[pos] or EOF).t == kind then
			pos += 1
		end
	end

	-- A member's or key's name.
	local function name_of(tok: any): string
		local t = tok.t
		if t == "Ident" or t == "Type" or t == "Str" then
			return tok.v
		elseif t == "Num" then
			return V.js_number_string(tok.v)
		elseif t == "StateVar" then
			return (string.gsub(tok.v, "^%$+", ""))
		end
		return "?"
	end

	local expr

	local function comp(): any
		local name = adv()
		local nm = if name.t == "Type" or name.t == "BuiltinCall" then name.v else ""
		eat("LParen")
		local args = {}
		while true do
			local t = cur().t
			if t == "RParen" or t == "Eof" then
				break
			end
			table.insert(args, expr(0))
			if cur().t == "Comma" then
				pos += 1
			end
		end
		eat("RParen")
		return A.comp(nm, args)
	end

	local function arr(): any
		pos += 1
		local els = {}
		while true do
			local t = cur().t
			if t == "RBrack" or t == "Eof" then
				break
			end
			table.insert(els, expr(0))
			if cur().t == "Comma" then
				pos += 1
			end
		end
		eat("RBrack")
		return A.arr(els)
	end

	local function obj(): any
		pos += 1
		local entries = {}
		while true do
			local t = cur().t
			if t == "RBrace" or t == "Eof" then
				break
			end
			local key = name_of(adv())
			eat("Colon")
			table.insert(entries, { key, expr(0) })
			if cur().t == "Comma" then
				pos += 1
			end
		end
		eat("RBrace")
		return A.obj(entries)
	end

	local function prefix(): any
		local tok = cur()
		local t = tok.t
		if t == "Str" then
			pos += 1
			return A.str(tok.v)
		elseif t == "Num" then
			pos += 1
			return A.num(tok.v)
		elseif t == "True" then
			pos += 1
			return A.bool(true)
		elseif t == "False" then
			pos += 1
			return A.bool(false)
		elseif t == "Null" then
			pos += 1
			return A.NULL
		elseif t == "LBrack" then
			return arr()
		elseif t == "LBrace" then
			return obj()
		elseif t == "StateVar" then
			pos += 1
			if cur().t == "Equals" then
				pos += 1
				local value = expr(0)
				return { k = "ast", t = "Assign", target = tok.v, value = value }
			end
			return A.state_ref(tok.v)
		elseif t == "Type" then
			-- Built-ins need their `@`; only `Action` is written without one.
			local nxt = tokens[pos + 1]
			if nxt and nxt.t == "LParen" and (not B.is_builtin(tok.v) or tok.v == "Action") then
				return comp()
			end
			pos += 1
			return A.ref(tok.v)
		elseif t == "BuiltinCall" then
			local nxt = tokens[pos + 1]
			if nxt and nxt.t == "LParen" then
				local call = comp()
				if not B.is_builtin(call.name) then
					call.func = true
				end
				return call
			end
			pos += 1
			return A.ref(tok.v)
		elseif t == "Ident" then
			pos += 1
			return A.ref(tok.v)
		elseif t == "Not" then
			pos += 1
			return { k = "ast", t = "Unary", op = "!", operand = expr(PREC_UNARY) }
		elseif t == "Minus" then
			pos += 1
			return { k = "ast", t = "Unary", op = "-", operand = expr(PREC_UNARY) }
		elseif t == "LParen" then
			pos += 1
			local inner = expr(0)
			eat("RParen")
			return inner
		end
		pos += 1
		return A.NULL
	end

	local function infix(left: any): any
		local t = cur().t
		local bin = BINARY[t]
		if bin then
			pos += 1
			local right = expr(bin[2])
			return { k = "ast", t = "BinOp", op = bin[1], left = left, right = right }
		elseif t == "Question" then
			pos += 1
			local yes = expr(0)
			eat("Colon")
			local no = expr(0)
			return { k = "ast", t = "Ternary", cond = left, ["then"] = yes, ["else"] = no }
		elseif t == "Dot" then
			pos += 1
			local field = name_of(adv())
			return { k = "ast", t = "Member", obj = left, field = field }
		elseif t == "LBrack" then
			pos += 1
			local index = expr(0)
			eat("RBrack")
			return { k = "ast", t = "Index", obj = left, index = index }
		end
		return left
	end

	function expr(min: number): any
		local left = prefix()
		while (INFIX[cur().t] or 0) > min do
			left = infix(left)
		end
		return left
	end

	return expr(0)
end

return table.freeze(X)
