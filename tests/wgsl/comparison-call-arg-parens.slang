//TEST:SIMPLE(filecheck=WGSL): -target wgsl -entry computeMain -stage compute

// WGSL uses '<' and '>' both as relational operators and as template list delimiters. Its parser
// tells them apart with "template list discovery": an identifier followed by '<' starts a
// template list when a '>' follows at the same parenthesis nesting depth, and a ',' does not end
// the search. So two comparisons written bare in one argument list, such as
// "vec2<bool>(a_0 < b_0, a_0 > b_0)", parse as the template list "a_0<b_0, a_0>" followed by
// "b_0", and the shader fails to parse. Each comparison must be emitted inside its own
// parentheses so its '<' or '>' cannot pair with one in another argument.

RWStructuredBuffer<float> buf;

//WGSL: fn compare_{{[0-9]+}}(
//WGSL: return vec2<bool>((a_{{[0-9]+}} < b_{{[0-9]+}}), (a_{{[0-9]+}} > b_{{[0-9]+}}));
bool2 compare(float a, float b)
{
    return bool2(a < b, a > b);
}

// The '>' of a '>=' also ends a template list. A '<=' cannot start one, but is parenthesized by
// the same rule.
//WGSL: fn compareOrEqual_{{[0-9]+}}(
//WGSL: return vec3<bool>((a_{{[0-9]+}} < b_{{[0-9]+}}), (a_{{[0-9]+}} >= b_{{[0-9]+}}), (a_{{[0-9]+}} <= b_{{[0-9]+}}));
bool3 compareOrEqual(float a, float b)
{
    return bool3(a < b, a >= b, a <= b);
}

// A member access operand is emitted in parentheses, but the repeated 'p.y' and 'w.y' are
// hoisted into locals, so the '<' follows a plain identifier.
//WGSL: fn windingCondition_{{[0-9]+}}(
//WGSL: return vec3<bool>(({{.+}} >= {{.+}}), ({{.+}} < {{.+}}), ({{.+}} > {{.+}}));
bool3 windingCondition(float2 p, float2 v, float2 w, float2 e)
{
    return bool3(p.y >= v.y, p.y < w.y, e.x * w.y > e.y * w.x);
}

[noinline]
float pick(bool x, bool y)
{
    return x && !y ? 1.0 : 0.0;
}

//WGSL: fn callPick_{{[0-9]+}}(
//WGSL: return pick_{{[0-9]+}}((a_{{[0-9]+}} < b_{{[0-9]+}}), (a_{{[0-9]+}} > b_{{[0-9]+}}));
float callPick(float a, float b)
{
    return pick(a < b, a > b);
}

// WGSL's select() takes the false value first, so these arguments are emitted as "a < b, a > b".
//WGSL: fn selectCompare_{{[0-9]+}}(
//WGSL: return select((a_{{[0-9]+}} < b_{{[0-9]+}}), (a_{{[0-9]+}} > b_{{[0-9]+}}), c_{{[0-9]+}});
bool2 selectCompare(bool2 c, float2 a, float2 b)
{
    return select(c, a > b, a < b);
}

[shader("compute")]
[numthreads(1, 1, 1)]
void computeMain()
{
    float2 p = float2(buf[0], buf[1]);
    buf[2] = all(compare(buf[0], buf[1])) ? 1.0 : 0.0;
    buf[3] = all(compareOrEqual(buf[0], buf[1])) ? 1.0 : 0.0;
    buf[4] = any(windingCondition(p, p.yx, p * 2.0, p * 3.0)) ? 1.0 : 0.0;
    buf[5] = callPick(buf[0], buf[1]);
    buf[6] = all(selectCompare(p > 0.0, p, p.yx)) ? 1.0 : 0.0;
}
